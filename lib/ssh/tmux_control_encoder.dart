import 'dart:convert';

/// Builds command lines for a tmux *control mode* client (`tmux -CC`).
///
/// In control mode the client does not drive a terminal directly: it writes
/// complete tmux commands to the process' standard input (one command per
/// line, terminated by `\n`) and reads `%begin`/`%end`/`%error` guarded replies
/// from standard output. This class only produces those command lines; opening
/// the `tmux -CC` process and framing the replies is the caller's job.
///
/// All arguments are quoted for tmux's own command parser, not for a POSIX
/// shell. Values are wrapped in single quotes when needed; an embedded single
/// quote is emitted as `'\''` (close quote, escaped quote, reopen quote), which
/// tmux parses as a literal quote without any shell involvement.
///
/// ```dart
/// final tmux = TmuxControlEncoder(target: 'work');
/// tmux.sendText('ls -la');
/// tmux.sendEnter();
/// tmux.capturePane();
/// ```
class TmuxControlEncoder {
  /// Creates an encoder for the tmux session named [target].
  ///
  /// [target] must not contain a newline: tmux commands are line based.
  TmuxControlEncoder({required this.target});

  /// Session used by every command that needs a target.
  final String target;

  /// Maximum number of payload bytes encoded in one `send-keys` command.
  ///
  /// Keeping commands bounded avoids very long control-mode lines when a paste
  /// or a large keystroke burst is forwarded to the pane.
  static const int maxBytesPerCommand = 512;

  /// Characters that can be passed to tmux's parser without quotes.
  ///
  /// A leading `-` is deliberately unsafe: it could be mistaken for a command
  /// flag. Everything else that is not in this set is quoted.
  static final RegExp _safeArgument = RegExp(
    r'^[A-Za-z0-9_@%+=:,./][A-Za-z0-9_@%+=:,./-]*$',
  );

  /// tmux 3.x accepts these special key names in `send-keys` and key bindings.
  static const Map<String, String> _keyNames = <String, String>{
    'enter': 'Enter',
    'return': 'Enter',
    'cr': 'Enter',
    'newline': 'Enter',
    'esc': 'Escape',
    'escape': 'Escape',
    'tab': 'Tab',
    'backtab': 'BTab',
    'shift-tab': 'BTab',
    'backspace': 'BSpace',
    'bspace': 'BSpace',
    'bs': 'BSpace',
    'space': 'Space',
    'spacebar': 'Space',
    'up': 'Up',
    'down': 'Down',
    'left': 'Left',
    'right': 'Right',
    'home': 'Home',
    'end': 'End',
    'pgup': 'PageUp',
    'pageup': 'PageUp',
    'page-up': 'PageUp',
    'ppage': 'PageUp',
    'pgdn': 'PageDown',
    'pagedown': 'PageDown',
    'page-down': 'PageDown',
    'npage': 'PageDown',
    'delete': 'DC',
    'del': 'DC',
    'dc': 'DC',
    'insert': 'IC',
    'ins': 'IC',
    'ic': 'IC',
  };

  static final RegExp _functionKey = RegExp(r'^f([1-9]|1[0-2])$');
  static final RegExp _controlKey = RegExp(r'^(?:ctrl|c)[-+](.+)$');
  static final RegExp _metaKey = RegExp(r'^(?:alt|meta|m)[-+](.+)$');

  /// Quotes [value] for tmux's command parser.
  ///
  /// Safe tokens are returned unchanged for readability (`history-limit`,
  /// `50000`, `off`); anything containing whitespace, quotes, `#`, `;`, `$`,
  /// `~`, braces or a leading `-` is single-quoted. Embedded single quotes are
  /// escaped as `'\''`.
  ///
  /// Throws [ArgumentError] when [value] contains a newline, because tmux
  /// quoted arguments cannot span lines. Use [sendText] or [runCommand] for
  /// arbitrary text; they transmit payload bytes as hex instead.
  static String quote(String value) {
    if (value.contains('\n') || value.contains('\r')) {
      throw ArgumentError.value(
        value,
        'value',
        'tmux command arguments cannot contain newlines',
      );
    }
    if (_safeArgument.hasMatch(value)) return value;
    return "'${value.replaceAll("'", "'\\''")}'";
  }

  /// Encodes [bytes] as one or more `send-keys -H` commands.
  ///
  /// Up to [maxBytesPerCommand] bytes are sent per command, so a long paste
  /// becomes several commands. Returns an empty string when [bytes] is empty.
  /// Byte values are masked to 8 bits.
  String sendRaw(List<int> bytes) {
    if (bytes.isEmpty) return '';
    final buffer = StringBuffer();
    for (var start = 0; start < bytes.length; start += maxBytesPerCommand) {
      final remaining = bytes.length - start;
      final end = remaining > maxBytesPerCommand
          ? start + maxBytesPerCommand
          : bytes.length;
      buffer.write('send-keys -H -t ${quote(target)}');
      for (var index = start; index < end; index++) {
        buffer
          ..write(' ')
          ..write(_hexByte(bytes[index]));
      }
      buffer.write('\n');
    }
    return buffer.toString();
  }

  /// Sends [text] as UTF-8 bytes.
  ///
  /// Hex encoding is used rather than `send-keys -l`: bytes reach the pane
  /// exactly as supplied, including newlines, tabs, control characters, quotes
  /// and non-ASCII text, with no quoting or escape processing. The trade-off is
  /// a less readable command line and a slightly longer payload, so this method
  /// is meant for input (keystrokes, paste) rather than for tmux config.
  String sendText(String text) => sendRaw(utf8.encode(text));

  /// Sends the Enter key.
  String sendEnter() => sendKey('enter');

  /// Sends a key by friendly name, falling back to literal text bytes.
  ///
  /// Recognised names include `enter`, `esc`, `tab`, `backspace`, `up`, `down`,
  /// `left`, `right`, `home`, `end`, `pgup`, `pgdn`, `delete`, `insert`,
  /// `space`, `f1`…`f12`, and modifier combinations such as `ctrl-c`,
  /// `c-c`, `^c`, `alt-x` or `meta-left`. Matching is case-insensitive.
  ///
  /// Unknown names are treated as literal text and sent as UTF-8 hex (the same
  /// path as [sendText]), so `sendKey('é')` types that character. This keeps
  /// the method total instead of silently dropping input.
  String sendKey(String name) {
    final key = _resolveKey(name);
    if (key == null) return sendText(name);
    return 'send-keys -t ${quote(target)} $key\n';
  }

  /// Tells the tmux control client that its terminal is [width]x[height].
  String resize(int width, int height) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError(
        'resize needs positive dimensions, got ${width}x$height',
      );
    }
    return 'refresh-client -C ${width}x$height\n';
  }

  /// Captures the pane's contents with escape sequences preserved.
  ///
  /// `-e` keeps colours/attributes, `-J` joins wrapped lines and `-S` reaches
  /// [historyLines] lines into the scrollback (tmux's default history limit is
  /// 2000, hence the 50000 default here for full-session capture).
  String capturePane({int historyLines = 50000}) {
    final start = historyLines < 0 ? 0 : historyLines;
    return 'capture-pane -p -e -J -S -$start -t ${quote(target)}\n';
  }

  /// Sets a global tmux option, e.g. `set -g status off`.
  String setOption(String name, String value) =>
      'set -g ${quote(name)} ${quote(value)}\n';

  /// Raises the global scrollback limit; existing panes keep their old limit.
  String setHistoryLimit([int lines = 50000]) =>
      setOption('history-limit', '$lines');

  /// Hides tmux's status line, which the app renders itself.
  String hideStatusBar() => setOption('status', 'off');

  /// Starts the tmux server if it is not already running.
  ///
  /// Normally the server is started by the `tmux -CC` invocation itself; this
  /// helper is useful when commands must be queued before a session exists.
  String startServer() => 'start-server\n';

  /// Creates the target session detached, so a control client can attach to it.
  String newSession({bool detached = true}) =>
      'new-session${detached ? ' -d' : ''} -s ${quote(target)}\n';

  /// Types [command] literally into the pane and presses Enter.
  ///
  /// This is two tmux commands: one hex `send-keys` for the exact bytes and one
  /// `send-keys` for the Enter key. Nothing is interpreted by tmux's parser or
  /// by the shell until the remote shell receives the text.
  String runCommand(String command) => sendText(command) + sendEnter();

  static String? _resolveKey(String name) {
    final normalized = name.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    final direct = _keyNames[normalized];
    if (direct != null) return direct;

    final function = _functionKey.firstMatch(normalized);
    if (function != null) return 'F${function.group(1)}';

    final control = _controlKey.firstMatch(normalized);
    if (control != null) {
      return 'C-${_modifierBase(control.group(1)!, control: true)}';
    }

    final meta = _metaKey.firstMatch(normalized);
    if (meta != null) {
      return 'M-${_modifierBase(meta.group(1)!, control: false)}';
    }

    // `^c` shorthand for Ctrl-C.
    if (normalized.length == 2 && normalized.startsWith('^')) {
      return 'C-${_modifierBase(normalized.substring(1), control: true)}';
    }

    return null;
  }

  static String _modifierBase(String value, {required bool control}) {
    final direct = _keyNames[value];
    if (direct != null) return direct;
    final function = _functionKey.firstMatch(value);
    if (function != null) return 'F${function.group(1)}';
    if (value.length == 1) {
      // tmux spells control keys in lower case (`C-c`) and accepts `C-Space`.
      return control ? value.toLowerCase() : value;
    }
    return value;
  }

  static String _hexByte(int byte) =>
      (byte & 0xff).toRadixString(16).padLeft(2, '0');
}
