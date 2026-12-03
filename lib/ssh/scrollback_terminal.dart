import 'package:xterm/xterm.dart';

/// A terminal that keeps the lines scrolled out by `CSI S`.
///
/// tmux (started without the alternate screen so the phone can use local
/// scrollback) redraws by sending `ESC [ n S`. The stock xterm implementation
/// shifts the screen and throws the top lines away, so a long `fastfetch` or
/// `seq 1 1000` could only be read back for one screen. Here those lines are
/// pushed into the scrollback buffer instead, which is what a physical terminal
/// does when content scrolls off the top.
class ScrollbackTerminal extends Terminal {
  ScrollbackTerminal({super.maxLines});

  @override
  void scrollUp(int amount) {
    final b = buffer;
    if (!isUsingAltBuffer &&
        b.marginTop == 0 &&
        b.marginBottom == b.viewHeight - 1) {
      for (var i = 0; i < amount; i++) {
        b.lines.push(BufferLine(b.viewWidth));
      }
      return;
    }
    super.scrollUp(amount);
  }

  /// Keep the transcript when a program asks to erase the scrollback (CSI 3J,
  /// used by some `clear` implementations). The viewport is still cleared, so
  /// `clear` behaves as expected, but the previous output remains readable.
  @override
  void eraseScrollbackOnly() {}
}
