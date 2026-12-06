import 'dart:convert';

/// Incremental parser for the tmux control mode protocol (`tmux -CC`).
///
/// Feed raw SSH bytes to [add]; the parser assembles CRLF/LF separated lines,
/// decodes `%output` / `%extended-output` payloads (tmux escapes bytes as
/// `\ooo` octal sequences) and reports protocol events through the callbacks
/// supplied to the constructor.
///
/// UTF-8 in terminal output is decoded incrementally: bytes of an incomplete
/// multi-byte character are kept in a small bounded carry (at most three
/// bytes) and prepended to the next output chunk or line, so characters split
/// across SSH chunks or across separate `%output` lines are not replaced with
/// U+FFFD. The carry is discarded by [reset].
///
/// Protocol lines are parsed leniently. Unknown `%` messages and stray text
/// outside a command block are ignored, and malformed input is reported via
/// [onError] instead of throwing.
class TmuxControlParser {
  TmuxControlParser({
    this.onOutput,
    this.onCommandBegin,
    this.onCommandEnd,
    this.onSessionChanged,
    this.onExit,
    this.onError,
  });

  /// Decoded terminal output from `%output` / `%extended-output`.
  final void Function(String output)? onOutput;

  /// A `%begin <time> <num> <flags>` block opened.
  final void Function(int commandId)? onCommandBegin;

  /// A `%begin` block was closed by `%end` (or `%error`). [output] is the
  /// command output collected in between, with a trailing newline for every
  /// output line, or an empty string when the command printed nothing.
  final void Function(int commandId, String output)? onCommandEnd;

  /// `%session-changed <id> <name>` was received.
  final void Function(String sessionName)? onSessionChanged;

  /// `%exit [reason]` was received. [reason] is the text after `%exit`, or
  /// `'exit'` when tmux did not provide one.
  final void Function(String reason)? onExit;

  /// Malformed protocol input or a failed `%error` command block.
  final void Function(String message)? onError;

  static const int _lf = 0x0A;
  static const int _cr = 0x0D;
  static const int _tab = 0x09;
  static const int _space = 0x20;
  static const int _percent = 0x25;
  static const int _colon = 0x3A;
  static const int _backslash = 0x5C;

  static const String _outputToken = '%output';
  static const String _extendedOutputToken = '%extended-output';
  static const String _sessionChangedToken = '%session-changed';

  static final RegExp _beginPattern = RegExp(
    r'^%begin\s+\d+\s+(\d+)(?:\s+\d+)?\s*$',
  );
  static final RegExp _endPattern = RegExp(
    r'^%(end|error)\s+\d+\s+(\d+)(?:\s+\d+)?\s*$',
  );

  /// Bytes of an unterminated line, kept across [add] calls.
  final List<int> _lineBuffer = <int>[];

  /// Prefix of a UTF-8 character split across output chunks/lines.
  final List<int> _outputCarry = <int>[];

  final StringBuffer _commandOutput = StringBuffer();
  int? _commandId;

  bool get hasOpenCommand => _commandId != null;

  /// Feeds a chunk of raw protocol bytes. Chunks may split lines and UTF-8
  /// sequences anywhere.
  void add(List<int> bytes) {
    if (bytes.isEmpty) return;
    var start = 0;
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != _lf) continue;
      _lineBuffer.addAll(bytes.sublist(start, i));
      start = i + 1;
      if (_lineBuffer.isNotEmpty && _lineBuffer.last == _cr) {
        _lineBuffer.removeLast();
      }
      final line = List<int>.of(_lineBuffer);
      _lineBuffer.clear();
      _processLine(line);
    }
    if (start < bytes.length) {
      _lineBuffer.addAll(bytes.sublist(start));
    }
  }

  /// Drops all buffered state (partial line, UTF-8 carry, open command).
  ///
  /// Does not emit callbacks.
  void reset() {
    _lineBuffer.clear();
    _outputCarry.clear();
    _commandOutput.clear();
    _commandId = null;
  }

  void _processLine(List<int> line) {
    if (line.isEmpty) return;

    if (_hasToken(line, _outputToken)) {
      if (_commandId != null) {
        _appendCommandLine(_decodeLine(line));
      } else {
        _handleOutput(line);
      }
      return;
    }

    if (_hasToken(line, _extendedOutputToken)) {
      if (_commandId != null) {
        _appendCommandLine(_decodeLine(line));
      } else {
        _handleExtendedOutput(line);
      }
      return;
    }

    _processTextLine(_decodeLine(line));
  }

  void _processTextLine(String line) {
    if (line.isEmpty) return;

    if (!line.startsWith('%')) {
      if (_commandId != null) _appendCommandLine(line);
      return;
    }

    final end = _endPattern.firstMatch(line);
    if (end != null) {
      final openId = _commandId;
      if (openId != null) {
        // Pair the callback with the id announced by `%begin`; a mismatched
        // `%end` is treated as closing the open block rather than lost state.
        _closeCommand(openId, failed: end.group(1) == 'error');
      }
      return;
    }

    final begin = _beginPattern.firstMatch(line);
    if (begin != null) {
      final id = int.tryParse(begin.group(1)!);
      if (id == null) return;
      final previous = _commandId;
      if (previous != null) {
        // tmux never nests command blocks; close the stale one defensively.
        _closeCommand(previous);
      }
      _commandId = id;
      _commandOutput.clear();
      onCommandBegin?.call(id);
      return;
    }

    if (_commandId != null) {
      // Command output may itself contain lines starting with `%`.
      _appendCommandLine(line);
      return;
    }

    if (_hasTokenString(line, '%begin')) {
      onError?.call('Malformed tmux %begin line: ${_preview(line)}');
      return;
    }

    if (_hasTokenString(line, _sessionChangedToken)) {
      _handleSessionChanged(line);
      return;
    }

    if (_hasTokenString(line, '%exit')) {
      final reason = line.substring('%exit'.length).trim();
      onExit?.call(reason.isEmpty ? 'exit' : reason);
      return;
    }

    // `%pause` / `%continue` are recognised and intentionally ignored: the
    // client never asks tmux to pause output, so flow control is not needed.
    if (_hasTokenString(line, '%pause') || _hasTokenString(line, '%continue')) {
      return;
    }

    // Unknown `%` messages are ignored so newer tmux versions stay usable.
  }

  void _handleSessionChanged(String line) {
    final rest = line.substring(_sessionChangedToken.length).trimLeft();
    if (rest.isEmpty) {
      onError?.call('Malformed tmux %session-changed line: ${_preview(line)}');
      return;
    }
    var i = 0;
    while (i < rest.length && !_isSpaceCode(rest.codeUnitAt(i))) {
      i++;
    }
    final name = rest.substring(i).trim();
    onSessionChanged?.call(name);
  }

  void _handleOutput(List<int> line) {
    final rest = line.sublist(_outputToken.length);
    var i = _skipSpaces(rest, 0);
    if (i >= rest.length || rest[i] != _percent) {
      _reportMalformedOutput(line);
      return;
    }
    final paneStart = i;
    i++;
    while (i < rest.length && !_isSpaceByte(rest[i])) {
      i++;
    }
    if (i - paneStart < 2) {
      _reportMalformedOutput(line);
      return;
    }
    if (i >= rest.length) {
      _reportMalformedOutput(line);
      return;
    }
    _emitOutputBytes(_unescape(rest, i + 1));
  }

  void _handleExtendedOutput(List<int> line) {
    final rest = line.sublist(_extendedOutputToken.length);
    var i = _skipSpaces(rest, 0);
    if (i >= rest.length || rest[i] != _percent) {
      _reportMalformedOutput(line);
      return;
    }
    final paneStart = i;
    i++;
    while (i < rest.length && !_isSpaceByte(rest[i])) {
      i++;
    }
    if (i - paneStart < 2) {
      _reportMalformedOutput(line);
      return;
    }

    i = _skipSpaces(rest, i);
    final ageStart = i;
    while (i < rest.length && !_isSpaceByte(rest[i]) && rest[i] != _colon) {
      i++;
    }
    if (i == ageStart) {
      _reportMalformedOutput(line);
      return;
    }

    i = _skipSpaces(rest, i);
    if (i >= rest.length || rest[i] != _colon) {
      _reportMalformedOutput(line);
      return;
    }
    i++;
    if (i < rest.length && rest[i] == _space) i++;
    _emitOutputBytes(_unescape(rest, i));
  }

  /// Decodes whatever part of [bytes] forms complete UTF-8 characters and
  /// keeps an incomplete trailing sequence for the next call.
  void _emitOutputBytes(List<int> bytes) {
    if (bytes.isEmpty) return;
    final combined = <int>[..._outputCarry, ...bytes];
    final cut = _completePrefixLength(combined);
    if (cut < combined.length) {
      _outputCarry
        ..clear()
        ..addAll(combined.sublist(cut));
    } else {
      _outputCarry.clear();
    }
    if (cut == 0) return;
    final text = utf8.decode(combined.sublist(0, cut), allowMalformed: true);
    if (text.isNotEmpty) onOutput?.call(text);
  }

  /// Index just past the last complete UTF-8 sequence in [bytes].
  ///
  /// Invalid bytes are treated as complete so `allowMalformed` can replace
  /// them instead of stalling the stream.
  static int _completePrefixLength(List<int> bytes) {
    final length = bytes.length;
    var i = length - 1;
    var continuations = 0;
    while (i >= 0 && (bytes[i] & 0xC0) == 0x80 && continuations < 3) {
      i--;
      continuations++;
    }
    if (i < 0) return length;
    final expected = _utf8Length(bytes[i]);
    if (expected > 1 && length - i < expected) return i;
    return length;
  }

  static int _utf8Length(int byte) {
    if (byte < 0x80) return 1;
    if (byte >= 0xC2 && byte <= 0xDF) return 2;
    if (byte >= 0xE0 && byte <= 0xEF) return 3;
    if (byte >= 0xF0 && byte <= 0xF4) return 4;
    return 1;
  }

  /// Expands tmux/C-style escapes in [bytes] starting at [start].
  ///
  /// Supports `\ooo` (one to three octal digits), `\xHH`, `\\`, `\n`, `\r`,
  /// `\t`, `\a`, `\b`, `\f`, `\v` and `\e`. Unknown escapes keep the
  /// backslash so no data is silently lost.
  static List<int> _unescape(List<int> bytes, int start) {
    final out = <int>[];
    var i = start;
    while (i < bytes.length) {
      final byte = bytes[i];
      if (byte != _backslash) {
        out.add(byte);
        i++;
        continue;
      }
      if (i + 1 >= bytes.length) {
        out.add(byte);
        break;
      }
      final next = bytes[i + 1];
      switch (next) {
        case _backslash:
          out.add(_backslash);
          i += 2;
        case 0x72: // r
          out.add(_cr);
          i += 2;
        case 0x6E: // n
          out.add(_lf);
          i += 2;
        case 0x74: // t
          out.add(0x09);
          i += 2;
        case 0x61: // a
          out.add(0x07);
          i += 2;
        case 0x62: // b
          out.add(0x08);
          i += 2;
        case 0x66: // f
          out.add(0x0C);
          i += 2;
        case 0x76: // v
          out.add(0x0B);
          i += 2;
        case 0x65: // e
          out.add(0x1B);
          i += 2;
        case 0x78: // xHH
          var value = 0;
          var digits = 0;
          var j = i + 2;
          while (j < bytes.length && digits < 2) {
            final digit = _hexValue(bytes[j]);
            if (digit < 0) break;
            value = value * 16 + digit;
            digits++;
            j++;
          }
          if (digits == 0) {
            out.add(_backslash);
            i++;
          } else {
            out.add(value & 0xFF);
            i = j;
          }
        default:
          if (next >= 0x30 && next <= 0x37) {
            var value = 0;
            var digits = 0;
            var j = i + 1;
            while (j < bytes.length && digits < 3) {
              final digit = bytes[j];
              if (digit < 0x30 || digit > 0x37) break;
              value = value * 8 + (digit - 0x30);
              digits++;
              j++;
            }
            out.add(value & 0xFF);
            i = j;
          } else {
            out.add(_backslash);
            i++;
          }
      }
    }
    return out;
  }

  static int _hexValue(int byte) {
    if (byte >= 0x30 && byte <= 0x39) return byte - 0x30;
    if (byte >= 0x41 && byte <= 0x46) return byte - 0x41 + 10;
    if (byte >= 0x61 && byte <= 0x66) return byte - 0x61 + 10;
    return -1;
  }

  static String _decodeLine(List<int> line) =>
      utf8.decode(line, allowMalformed: true);

  static int _skipSpaces(List<int> bytes, int start) {
    var i = start;
    while (i < bytes.length && _isSpaceByte(bytes[i])) {
      i++;
    }
    return i;
  }

  static bool _isSpaceByte(int byte) => byte == _space || byte == _tab;

  static bool _isSpaceCode(int code) => code == _space || code == _tab;

  static bool _hasToken(List<int> line, String token) {
    if (line.length < token.length) return false;
    for (var i = 0; i < token.length; i++) {
      if (line[i] != token.codeUnitAt(i)) return false;
    }
    if (line.length == token.length) return true;
    return _isSpaceByte(line[token.length]);
  }

  static bool _hasTokenString(String line, String token) {
    if (!line.startsWith(token)) return false;
    if (line.length == token.length) return true;
    return line.codeUnitAt(token.length) == _space ||
        line.codeUnitAt(token.length) == _tab;
  }

  static String _preview(String line) =>
      line.length > 120 ? '${line.substring(0, 120)}...' : line;

  void _reportMalformedOutput(List<int> line) {
    onError?.call('Malformed tmux output line: ${_preview(_decodeLine(line))}');
  }

  void _appendCommandLine(String line) {
    _commandOutput
      ..write(line)
      ..write('\n');
  }

  void _closeCommand(int id, {bool failed = false}) {
    final output = _commandOutput.toString();
    _commandOutput.clear();
    _commandId = null;
    onCommandEnd?.call(id, output);
    if (failed) {
      final firstLine = output.split('\n').first.trim();
      final detail = firstLine.isEmpty ? '' : ': ${_preview(firstLine)}';
      onError?.call('tmux command $id failed$detail');
    }
  }
}
