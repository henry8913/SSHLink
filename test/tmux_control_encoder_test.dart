import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/ssh/tmux_control_encoder.dart';

void main() {
  final encoder = TmuxControlEncoder(target: 'main');

  group('quote', () {
    test('leaves safe tokens unquoted', () {
      expect(TmuxControlEncoder.quote('main'), 'main');
      expect(TmuxControlEncoder.quote('history-limit'), 'history-limit');
      expect(TmuxControlEncoder.quote('50000'), '50000');
      expect(TmuxControlEncoder.quote('@user-option'), '@user-option');
      expect(TmuxControlEncoder.quote('off'), 'off');
    });

    test('quotes whitespace, shell and tmux metacharacters', () {
      expect(TmuxControlEncoder.quote('my session'), "'my session'");
      expect(TmuxControlEncoder.quote('a;b'), "'a;b'");
      expect(TmuxControlEncoder.quote('hash#tag'), "'hash#tag'");
      expect(TmuxControlEncoder.quote(r'$HOME'), r"'$HOME'");
      expect(TmuxControlEncoder.quote('-5'), "'-5'");
      expect(TmuxControlEncoder.quote(''), "''");
    });

    test('escapes embedded single quotes for the tmux parser', () {
      expect(TmuxControlEncoder.quote("it's"), r"'it'\''s'");
      expect(TmuxControlEncoder.quote("'"), r"''\'''");
    });

    test('rejects newlines instead of emitting a broken command', () {
      expect(() => TmuxControlEncoder.quote('a\nb'), throwsArgumentError);
      expect(() => TmuxControlEncoder.quote('a\rb'), throwsArgumentError);
    });
  });

  group('sendRaw', () {
    test('returns nothing for empty input', () {
      expect(encoder.sendRaw(const []), '');
    });

    test('encodes bytes as lowercase two-digit hex', () {
      expect(
        encoder.sendRaw([0x68, 0x00, 0x0a, 0xff]),
        'send-keys -H -t main 68 00 0a ff\n',
      );
    });

    test('quotes the target', () {
      final spaced = TmuxControlEncoder(target: 'my session');
      expect(
        spaced.sendRaw([0x68, 0x69]),
        "send-keys -H -t 'my session' 68 69\n",
      );

      final quoted = TmuxControlEncoder(target: "it's");
      expect(
        quoted.sendRaw([0x68]),
        r"send-keys -H -t 'it'\''s' 68"
        '\n',
      );
    });

    test('sends up to 512 bytes per command', () {
      final bytes = List<int>.generate(512, (index) => index);
      final output = encoder.sendRaw(bytes);
      expect(output.split('\n').where((line) => line.isNotEmpty), hasLength(1));

      final line = output.trimRight();
      expect(line.split(' ').first, 'send-keys');
      expect(line.split(' ').skip(4), hasLength(512));
      expect(line.endsWith(' ff'), isTrue);
    });

    test('chunks 513 bytes into 512 + 1', () {
      final bytes = List<int>.generate(513, (index) => index % 256);
      final output = encoder.sendRaw(bytes);
      final lines = output
          .split('\n')
          .where((line) => line.isNotEmpty)
          .toList();

      expect(lines, hasLength(2));
      expect(lines[0].split(' ').skip(4), hasLength(512));
      expect(lines[0].endsWith(' ff'), isTrue);
      expect(lines[1].split(' ').skip(4), hasLength(1));
      expect(lines[1].endsWith(' 00'), isTrue);
      expect(output.endsWith('\n'), isTrue);
    });

    test('chunks 1025 bytes into three commands', () {
      final output = encoder.sendRaw(List<int>.filled(1025, 0x41));
      final commands = output
          .split('\n')
          .where((line) => line.isNotEmpty)
          .toList();

      expect(commands, hasLength(3));
      expect(commands[0].split(' ').skip(4), hasLength(512));
      expect(commands[1].split(' ').skip(4), hasLength(512));
      expect(commands[2].split(' ').skip(4), hasLength(1));
    });
  });

  group('sendText', () {
    test('encodes UTF-8 text', () {
      expect(encoder.sendText('hi'), 'send-keys -H -t main 68 69\n');
      expect(
        encoder.sendText('héllo'),
        'send-keys -H -t main 68 c3 a9 6c 6c 6f\n',
      );
      expect(encoder.sendText('中'), 'send-keys -H -t main e4 b8 ad\n');
    });

    test('sends newlines and quotes byte-for-byte', () {
      expect(encoder.sendText('a\nb'), 'send-keys -H -t main 61 0a 62\n');
      expect(encoder.sendText("'"), 'send-keys -H -t main 27\n');
    });

    test('returns nothing for empty text', () {
      expect(encoder.sendText(''), '');
    });
  });

  group('sendKey', () {
    const cases = <String, String>{
      'enter': 'Enter',
      'Enter': 'Enter',
      'return': 'Enter',
      'esc': 'Escape',
      'escape': 'Escape',
      'tab': 'Tab',
      'backtab': 'BTab',
      'shift-tab': 'BTab',
      'backspace': 'BSpace',
      'up': 'Up',
      'down': 'Down',
      'left': 'Left',
      'right': 'Right',
      'home': 'Home',
      'end': 'End',
      'pgup': 'PageUp',
      'page-up': 'PageUp',
      'pgdn': 'PageDown',
      'page-down': 'PageDown',
      'delete': 'DC',
      'insert': 'IC',
      'space': 'Space',
      'f1': 'F1',
      'f12': 'F12',
      'ctrl-c': 'C-c',
      'C-c': 'C-c',
      '^c': 'C-c',
      'ctrl-space': 'C-Space',
      'ctrl-left': 'C-Left',
      'alt-x': 'M-x',
      'meta-left': 'M-Left',
      ' tab ': 'Tab',
    };

    for (final entry in cases.entries) {
      test('maps "${entry.key}" to ${entry.value}', () {
        expect(
          encoder.sendKey(entry.key),
          'send-keys -t main ${entry.value}\n',
        );
      });
    }

    test('sendEnter sends Enter', () {
      expect(encoder.sendEnter(), 'send-keys -t main Enter\n');
    });

    test('falls back to UTF-8 hex for unknown names', () {
      expect(encoder.sendKey('é'), 'send-keys -H -t main c3 a9\n');
      expect(encoder.sendKey('f13'), 'send-keys -H -t main 66 31 33\n');
    });
  });

  group('resize', () {
    test('reports the client size', () {
      expect(encoder.resize(120, 40), 'refresh-client -C 120x40\n');
    });

    test('rejects non-positive dimensions', () {
      expect(() => encoder.resize(0, 40), throwsArgumentError);
      expect(() => encoder.resize(120, 0), throwsArgumentError);
    });
  });

  group('capturePane', () {
    test('uses the default scrollback depth', () {
      expect(
        encoder.capturePane(),
        'capture-pane -p -e -J -S -50000 -t main\n',
      );
    });

    test('honours a custom scrollback depth', () {
      expect(
        encoder.capturePane(historyLines: 1234),
        'capture-pane -p -e -J -S -1234 -t main\n',
      );
      expect(
        encoder.capturePane(historyLines: -10),
        'capture-pane -p -e -J -S -0 -t main\n',
      );
    });

    test('quotes the target', () {
      final spaced = TmuxControlEncoder(target: 'my session');
      expect(
        spaced.capturePane(),
        "capture-pane -p -e -J -S -50000 -t 'my session'\n",
      );
    });
  });

  group('options', () {
    test('setOption matches tmux syntax', () {
      expect(
        encoder.setOption('history-limit', '50000'),
        'set -g history-limit 50000\n',
      );
      expect(encoder.setOption('status', 'off'), 'set -g status off\n');
    });

    test('setOption quotes values with spaces', () {
      expect(
        encoder.setOption('status-left', 'hello world'),
        "set -g status-left 'hello world'\n",
      );
    });

    test('history and status helpers match the documented examples', () {
      expect(encoder.setHistoryLimit(), 'set -g history-limit 50000\n');
      expect(encoder.setHistoryLimit(1000), 'set -g history-limit 1000\n');
      expect(encoder.hideStatusBar(), 'set -g status off\n');
    });
  });

  group('session helpers', () {
    test('startServer', () {
      expect(encoder.startServer(), 'start-server\n');
    });

    test('newSession creates the target session', () {
      expect(encoder.newSession(), 'new-session -d -s main\n');
      expect(encoder.newSession(detached: false), 'new-session -s main\n');

      final spaced = TmuxControlEncoder(target: 'my session');
      expect(spaced.newSession(), "new-session -d -s 'my session'\n");
    });
  });

  group('runCommand', () {
    test('types the command literally then presses Enter', () {
      expect(
        encoder.runCommand('ls -la'),
        'send-keys -H -t main 6c 73 20 2d 6c 61\n'
        'send-keys -t main Enter\n',
      );
    });

    test('does not interpret shell metacharacters', () {
      expect(
        encoder.runCommand("echo 'hi'; rm -rf /tmp/x"),
        'send-keys -H -t main 65 63 68 6f 20 27 68 69 27 3b 20 72 6d 20 2d 72 66 20 2f 74 6d 70 2f 78\n'
        'send-keys -t main Enter\n',
      );
    });

    test('sends embedded newlines as literal bytes', () {
      expect(
        encoder.runCommand('a\nb'),
        'send-keys -H -t main 61 0a 62\n'
        'send-keys -t main Enter\n',
      );
    });

    test('still presses Enter for an empty command', () {
      expect(encoder.runCommand(''), 'send-keys -t main Enter\n');
    });
  });
}
