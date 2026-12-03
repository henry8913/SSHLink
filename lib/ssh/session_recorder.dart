import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Records the plain-text output of a terminal session and exports it.
///
/// The recorder keeps a stripped, newline-normalized copy of the output so the
/// transcript stays readable in any text editor. Escape sequences split across
/// chunks are handled by carrying the parser state between [record] calls.
///
/// Captures are capped at [maxCaptureBytes]: once the limit is reached the
/// oldest output is dropped and [warning] reports the truncation.
class SessionRecorder extends ChangeNotifier {
  SessionRecorder({String hostLabel = 'SSHLink'})
    : _hostLabel = _normalizeLabel(hostLabel);

  /// Maximum number of plain-text bytes kept in memory (~2 MB).
  static const int maxCaptureBytes = 2 * 1024 * 1024;

  /// When trimming, drop down to this size so trimming is not done on every
  /// chunk once the limit has been reached.
  static const int _trimTargetBytes = maxCaptureBytes * 9 ~/ 10;

  final String _hostLabel;

  final StringBuffer _buffer = StringBuffer();
  final _AnsiCleaner _cleaner = _AnsiCleaner();

  bool _isRecording = false;
  DateTime? _startedAt;
  DateTime? _stoppedAt;

  int _bytes = 0;
  int _retainedBytes = 0;
  int _newlineCount = 0;
  bool _endsWithNewline = false;
  bool _truncated = false;

  /// Label shown in the transcript header, usually `user@host` or a host name.
  String get hostLabel => _hostLabel;

  /// Whether output is currently being captured.
  bool get isRecording => _isRecording;

  /// When the current (or most recent) capture started, or `null` if never.
  DateTime? get startedAt => _startedAt;

  /// How long the current (or most recent) capture has been running. Freezes
  /// at [stop].
  Duration get elapsed {
    final start = _startedAt;
    if (start == null) return Duration.zero;
    return (_stoppedAt ?? DateTime.now()).difference(start);
  }

  /// Total number of raw bytes received while recording, including output
  /// that was later discarded by the size cap.
  int get bytes => _bytes;

  /// Number of plain-text bytes currently retained in the capture.
  int get retainedBytes => _retainedBytes;

  /// Number of lines in the retained capture. A trailing newline does not
  /// count as an extra empty line.
  int get lineCount {
    if (_buffer.isEmpty) return 0;
    return _newlineCount + (_endsWithNewline ? 0 : 1);
  }

  /// True when output was dropped because the capture reached its size cap.
  bool get isTruncated => _truncated;

  /// Human-readable note about a truncated capture, or `null` otherwise.
  String? get warning {
    if (!_truncated) return null;
    return 'Recording limit reached (${_formatBytes(maxCaptureBytes)}); '
        'oldest output was discarded.';
  }

  /// Clears any previous capture and starts a new one.
  void start() {
    _buffer.clear();
    _cleaner.reset();
    _bytes = 0;
    _retainedBytes = 0;
    _newlineCount = 0;
    _endsWithNewline = false;
    _truncated = false;
    _stoppedAt = null;
    _startedAt = DateTime.now();
    _isRecording = true;
    notifyListeners();
  }

  /// Appends remote terminal output. Ignored when not recording.
  void record(String text) {
    if (!_isRecording || text.isEmpty) return;

    _bytes += utf8.encode(text).length;
    _append(_cleaner.feed(text));
    notifyListeners();
  }

  /// Stops recording. Pending escape/carriage-return state is flushed so the
  /// transcript ends cleanly.
  void stop() {
    if (!_isRecording) return;

    _append(_cleaner.flush());
    _cleaner.reset();
    _isRecording = false;
    _stoppedAt = DateTime.now();
    notifyListeners();
  }

  /// Returns the exportable transcript: a short header followed by the
  /// captured output with ANSI/OSC sequences removed and CRLF normalized.
  String transcript() {
    final start = _startedAt;
    final builder = StringBuffer()
      ..writeln('SSHLink session recording')
      ..writeln(
        'Started: ${start == null ? '(not started)' : _formatTimestamp(start)}',
      )
      ..writeln('Host: $_hostLabel');
    if (_truncated) {
      builder.writeln('Note: recording truncated, oldest output was dropped.');
    }
    builder.writeln('---');

    final body = _snapshotBody();
    builder.write(body);
    if (body.isNotEmpty && !body.endsWith('\n')) {
      builder.write('\n');
    }
    return builder.toString();
  }

  /// Writes [transcript] to a temporary `.txt` file and returns it.
  Future<File> exportText() async {
    final directory = await getTemporaryDirectory();
    final stamp = _fileTimestamp(_startedAt ?? DateTime.now());
    final file = File(
      '${directory.path}/sshlink_recording_${stamp}_${_hostSlug()}.txt',
    );
    return file.writeAsString(transcript(), flush: true);
  }

  void _append(String text) {
    if (text.isEmpty) return;

    _buffer.write(text);
    _retainedBytes += utf8.encode(text).length;
    var newlines = 0;
    for (var index = 0; index < text.length; index++) {
      if (text.codeUnitAt(index) == 0x0a) newlines++;
    }
    _newlineCount += newlines;
    _endsWithNewline = text.endsWith('\n');

    if (_retainedBytes > maxCaptureBytes) _trim();
  }

  String _snapshotBody() {
    final body = _buffer.toString();
    if (_cleaner.hasPendingCarriageReturn &&
        body.isNotEmpty &&
        !body.endsWith('\n')) {
      return '$body\n';
    }
    return body;
  }

  /// Drops the oldest output, preferring to start on a line boundary and never
  /// splitting a multi-byte UTF-8 character.
  void _trim() {
    final encoded = utf8.encode(_buffer.toString());
    var start = encoded.length - _trimTargetBytes;
    if (start < 0) start = 0;

    final searchEnd = start + 8192 < encoded.length
        ? start + 8192
        : encoded.length;
    for (var index = start; index < searchEnd; index++) {
      if (encoded[index] == 0x0a) {
        start = index + 1;
        break;
      }
    }
    while (start < encoded.length && (encoded[start] & 0xc0) == 0x80) {
      start++;
    }

    final kept = utf8.decode(encoded.sublist(start), allowMalformed: true);
    _buffer
      ..clear()
      ..write(kept);
    _retainedBytes = utf8.encode(kept).length;
    _newlineCount = 0;
    for (var index = 0; index < kept.length; index++) {
      if (kept.codeUnitAt(index) == 0x0a) _newlineCount++;
    }
    _endsWithNewline = kept.endsWith('\n');
    _truncated = true;
  }

  static String _normalizeLabel(String label) {
    final clean = label.replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean.isEmpty ? 'SSHLink' : clean;
  }

  static String _formatTimestamp(DateTime time) {
    final local = time.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';
  }

  static String _fileTimestamp(DateTime time) {
    final local = time.toLocal();
    return '${local.year.toString().padLeft(4, '0')}'
        '${local.month.toString().padLeft(2, '0')}'
        '${local.day.toString().padLeft(2, '0')}_'
        '${local.hour.toString().padLeft(2, '0')}'
        '${local.minute.toString().padLeft(2, '0')}'
        '${local.second.toString().padLeft(2, '0')}';
  }

  String _hostSlug() {
    final slug = _hostLabel
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.isEmpty) return 'session';
    return slug.length > 32 ? slug.substring(0, 32) : slug;
  }

  static String _formatBytes(int bytes) {
    final megabytes = bytes / (1024 * 1024);
    return '${megabytes.toStringAsFixed(1)} MB';
  }
}

enum _AnsiState {
  ground,
  escape,
  csi,
  osc,
  oscEscape,
  controlString,
  controlStringEscape,
  charset,
}

/// Streaming sanitizer for terminal output.
///
/// Removes CSI, OSC, DCS and other escape sequences, drops control characters
/// other than tab and newline, and normalizes CR/CRLF to LF. Parser state is
/// kept between [feed] calls so sequences may be split across chunks.
class _AnsiCleaner {
  _AnsiState _state = _AnsiState.ground;
  bool _pendingCarriageReturn = false;

  bool get hasPendingCarriageReturn => _pendingCarriageReturn;

  void reset() {
    _state = _AnsiState.ground;
    _pendingCarriageReturn = false;
  }

  /// Flushes a trailing carriage return at the end of a capture.
  String flush() {
    if (!_pendingCarriageReturn) return '';
    _pendingCarriageReturn = false;
    return '\n';
  }

  String feed(String input) {
    final output = StringBuffer();
    var index = 0;

    if (_pendingCarriageReturn) {
      _pendingCarriageReturn = false;
      if (input.isNotEmpty && input.codeUnitAt(0) == 0x0a) index = 1;
      output.write('\n');
    }

    while (index < input.length) {
      final code = input.codeUnitAt(index);

      switch (_state) {
        case _AnsiState.ground:
          if (code == 0x1b) {
            _state = _AnsiState.escape;
            index++;
          } else if (code == 0x9b) {
            _state = _AnsiState.csi;
            index++;
          } else if (code == 0x9d) {
            _state = _AnsiState.osc;
            index++;
          } else if (code == 0x90 ||
              code == 0x98 ||
              code == 0x9e ||
              code == 0x9f) {
            _state = _AnsiState.controlString;
            index++;
          } else if (code == 0x0d) {
            if (index + 1 < input.length) {
              output.write('\n');
              index += input.codeUnitAt(index + 1) == 0x0a ? 2 : 1;
            } else {
              _pendingCarriageReturn = true;
              index++;
            }
          } else if (code == 0x0a) {
            output.write('\n');
            index++;
          } else if (code == 0x09) {
            output.write('\t');
            index++;
          } else if (code < 0x20 || code == 0x7f) {
            index++;
          } else if (code >= 0x80 && code <= 0x9f) {
            index++;
          } else {
            output.writeCharCode(code);
            index++;
          }
          continue;

        case _AnsiState.escape:
          if (code == 0x1b) {
            index++;
          } else if (code < 0x20) {
            // Malformed escape: reprocess the control character in ground
            // state so newlines and tabs are not swallowed.
            _state = _AnsiState.ground;
          } else if (code == 0x5b) {
            // [
            _state = _AnsiState.csi;
            index++;
          } else if (code == 0x5d) {
            // ]
            _state = _AnsiState.osc;
            index++;
          } else if (code == 0x50 ||
              code == 0x58 ||
              code == 0x5e ||
              code == 0x5f) {
            // P, X, ^, _
            _state = _AnsiState.controlString;
            index++;
          } else if (code == 0x28 ||
              code == 0x29 ||
              code == 0x2a ||
              code == 0x2b ||
              code == 0x2d ||
              code == 0x2e ||
              code == 0x2f) {
            // Character set designation: consume one following byte.
            _state = _AnsiState.charset;
            index++;
          } else {
            _state = _AnsiState.ground;
            index++;
          }
          continue;

        case _AnsiState.csi:
          if (code == 0x1b) {
            _state = _AnsiState.escape;
            index++;
          } else if (code == 0x18 || code == 0x1a) {
            _state = _AnsiState.ground;
            index++;
          } else if (code >= 0x40 && code <= 0x7e) {
            _state = _AnsiState.ground;
            index++;
          } else {
            index++;
          }
          continue;

        case _AnsiState.osc:
          if (code == 0x07) {
            _state = _AnsiState.ground;
            index++;
          } else if (code == 0x1b) {
            _state = _AnsiState.oscEscape;
            index++;
          } else {
            index++;
          }
          continue;

        case _AnsiState.oscEscape:
          if (code == 0x5c || code == 0x07) {
            // String terminator (ESC \) or BEL.
            _state = _AnsiState.ground;
            index++;
          } else if (code == 0x1b) {
            index++;
          } else {
            _state = _AnsiState.osc;
            index++;
          }
          continue;

        case _AnsiState.controlString:
          if (code == 0x1b) {
            _state = _AnsiState.controlStringEscape;
          }
          index++;
          continue;

        case _AnsiState.controlStringEscape:
          if (code == 0x5c) {
            _state = _AnsiState.ground;
            index++;
          } else if (code == 0x1b) {
            index++;
          } else {
            _state = _AnsiState.controlString;
            index++;
          }
          continue;

        case _AnsiState.charset:
          _state = _AnsiState.ground;
          index++;
          continue;
      }
    }

    return output.toString();
  }
}
