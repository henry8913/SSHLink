import 'package:xterm/xterm.dart';

/// Terminal used by SSHLink sessions.
///
/// With tmux control mode the local terminal receives the raw pane stream, so
/// it keeps xterm's stock scrolling. Programs that explicitly erase the
/// scrollback (`CSI 3J`) are ignored so a `clear` still leaves the transcript
/// readable.
class ScrollbackTerminal extends Terminal {
  ScrollbackTerminal({super.maxLines});

  /// Keep the transcript when a program asks to erase the scrollback (CSI 3J,
  /// used by some `clear` implementations). The viewport is still cleared, so
  /// `clear` behaves as expected, but the previous output remains readable.
  @override
  void eraseScrollbackOnly() {}
}
