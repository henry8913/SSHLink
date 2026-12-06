import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import 'tmux_control_encoder.dart';
import 'tmux_control_parser.dart';

/// Bridges a `tmux -CC` control client to a local xterm buffer.
///
/// The interactive SSH shell keeps sending keystrokes to a normal tmux client
/// (so IME, key bar and terminal replies keep working); this second control
/// channel carries the raw pane stream. That gives the local terminal every
/// byte tmux writes, so scrollback is complete even though the session stays
/// persistent.
class TmuxControlClient {
  TmuxControlClient({
    required this.shellName,
    required this.onOutput,
    required this.onCapture,
    this.onExit,
    this.onError,
    this.captureTimeout = const Duration(seconds: 4),
  }) {
    _parser = TmuxControlParser(
      onOutput: _handleOutput,
      onCommandBegin: _handleCommandBegin,
      onCommandEnd: _handleCommandEnd,
      onSessionChanged: _handleSessionChanged,
      onExit: (reason) => onExit?.call(reason),
      onError: (message) => onError?.call(message),
    );
    _encoder = TmuxControlEncoder(target: shellName);
  }

  final String shellName;
  final void Function(String text) onOutput;
  final void Function(String transcript) onCapture;
  final void Function(String reason)? onExit;
  final void Function(String message)? onError;
  final Duration captureTimeout;

  late final TmuxControlParser _parser;
  late final TmuxControlEncoder _encoder;
  SSHSession? _shell;
  Timer? _captureTimer;
  bool _capturing = true;
  bool _captureRequested = false;
  bool _sessionSeen = false;
  int? _captureId;
  int _width = 0;
  int _height = 0;
  final StringBuffer _capture = StringBuffer();
  final List<String> _pending = <String>[];
  bool _disposed = false;

  SSHSession? get shell => _shell;

  /// True after tmux confirmed the attach with `%session-changed`.
  bool get ready => _sessionSeen;

  void attach(SSHSession shell) {
    _shell = shell;
    _captureTimer?.cancel();
    _captureTimer = Timer(captureTimeout, _captureTimedOut);
  }

  void add(List<int> bytes) => _parser.add(bytes);

  void resize(int width, int height) {
    if (width <= 0 || height <= 0) return;
    _width = width;
    _height = height;
    // Do not interleave a command with the capture-pane block; tmux command
    // ids would be ambiguous. Apply it after the seed is complete.
    if (!_capturing) _write(_encoder.resize(width, height));
  }

  void _handleSessionChanged(String name) {
    if (_disposed) return;
    // Ask tmux for the pane history and current screen. Output that arrives
    // while this command is in flight is queued and replayed afterwards so no
    // line is duplicated or lost.
    _sessionSeen = true;
    _capturing = true;
    _captureRequested = true;
    _captureId = null;
    _capture.clear();
    _pending.clear();
    _write(_encoder.capturePane(historyLines: 20000));
    _captureTimer?.cancel();
    _captureTimer = Timer(captureTimeout, _captureTimedOut);
  }

  void _handleCommandBegin(int id) {
    if (_capturing && _captureRequested && _captureId == null) _captureId = id;
  }

  void _handleCommandEnd(int id, String output) {
    if (!_capturing || _captureId != id) return;
    _capture.write(output);
    _finishCapture();
  }

  void _captureTimedOut() {
    if (!_capturing) return;
    _finishCapture();
    onError?.call('tmux history seed timed out; continuing with live output.');
  }

  void _finishCapture() {
    if (!_capturing) return;
    _capturing = false;
    _captureRequested = false;
    _captureTimer?.cancel();
    final seed = _capture.toString();
    onCapture(seed);
    for (final text in List<String>.from(_pending)) {
      onOutput(text);
    }
    _pending.clear();
    if (_width > 0 && _height > 0) {
      _write(_encoder.resize(_width, _height));
    }
  }

  void _handleOutput(String text) {
    if (text.isEmpty) return;
    if (_capturing) {
      _pending.add(text);
    } else {
      onOutput(text);
    }
  }

  void _write(String command) {
    if (command.isEmpty) return;
    _shell?.write(Uint8List.fromList(utf8.encode(command)));
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _captureTimer?.cancel();
    try {
      _shell?.close();
    } catch (_) {}
    _shell = null;
  }
}
