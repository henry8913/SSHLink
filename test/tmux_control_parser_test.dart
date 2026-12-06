import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/ssh/tmux_control_parser.dart';

class _Recorder {
  final List<String> outputs = <String>[];
  final List<int> begins = <int>[];
  final List<(int, String)> ends = <(int, String)>[];
  final List<String> sessions = <String>[];
  final List<String> exits = <String>[];
  final List<String> errors = <String>[];

  late final TmuxControlParser parser = TmuxControlParser(
    onOutput: outputs.add,
    onCommandBegin: begins.add,
    onCommandEnd: (id, output) => ends.add((id, output)),
    onSessionChanged: sessions.add,
    onExit: exits.add,
    onError: errors.add,
  );

  void feed(String text) => parser.add(utf8.encode(text));
}

void main() {
  group('output', () {
    test('decodes %output lines with LF and CRLF', () {
      final r = _Recorder();
      r.parser.add(utf8.encode('%output %0 hello\r\n'));
      r.parser.add(utf8.encode('%output %1 world\n'));
      expect(r.outputs, ['hello', 'world']);
      expect(r.errors, isEmpty);
    });

    test('keeps spaces that are part of the payload', () {
      final r = _Recorder();
      r.feed('%output %0   leading and trailing  \n');
      expect(r.outputs, ['  leading and trailing  ']);
    });

    test('decodes %extended-output', () {
      final r = _Recorder();
      r.feed('%extended-output %2 42 : hello\n');
      r.feed('%extended-output %3 120 :  x\r\n');
      expect(r.outputs, ['hello', ' x']);
      expect(r.errors, isEmpty);
    });

    test('unescapes octal, control and backslash escapes', () {
      final r = _Recorder();
      r.feed('%output %0 A\\101\\012\\015\\033\\134B\n');
      expect(r.outputs.join(), 'AA\n\r\x1b\\B');
    });

    test('decodes raw and octal-escaped UTF-8', () {
      final r = _Recorder();
      r.feed('%output %0 café\n');
      r.feed('%output %1 caf\\303\\251\n');
      expect(r.outputs, ['café', 'café']);
    });

    test('handles split lines across chunks', () {
      final r = _Recorder();
      r.parser.add(utf8.encode('%outp'));
      r.parser.add(utf8.encode('ut %0 hel'));
      r.parser.add(utf8.encode('lo\r'));
      r.parser.add(utf8.encode('\n%output %1 ok\n'));
      expect(r.outputs, ['hello', 'ok']);
    });

    test('handles UTF-8 split across chunks and across lines', () {
      final r = _Recorder();
      final prefix = utf8.encode('%output %0 ');
      r.parser.add(<int>[...prefix, 0xC3]);
      r.parser.add(<int>[0xA9, 0x0A]);
      r.feed('%output %0 \\303\n');
      r.feed('%output %0 \\251\n');
      expect(r.outputs, ['é', 'é']);
    });

    test('handles escape sequences split across chunks', () {
      final r = _Recorder();
      r.parser.add(utf8.encode('%output %0 caf\\30'));
      r.parser.add(utf8.encode('3\\251\n'));
      expect(r.outputs, ['café']);
    });

    test('reports malformed %output lines without throwing', () {
      final r = _Recorder();
      r.feed('%output\n');
      r.feed('%output no-pane-here data\n');
      r.feed('%output %0\n');
      expect(r.outputs, isEmpty);
      expect(r.errors, hasLength(3));
      expect(r.errors.first, contains('Malformed'));
    });

    test('ignores unknown % messages and stray text', () {
      final r = _Recorder();
      r.feed('%window-add @1\n');
      r.feed('%pane-mode-changed %0\n');
      r.feed('stray text outside a command\n');
      expect(r.outputs, isEmpty);
      expect(r.errors, isEmpty);
    });

    test('ignores %pause and %continue', () {
      final r = _Recorder();
      r.feed('%pause %3\n');
      r.feed('%continue %3\n');
      expect(r.outputs, isEmpty);
      expect(r.errors, isEmpty);
    });
  });

  group('commands', () {
    test('captures a command block including % lines', () {
      final r = _Recorder();
      r.feed('%begin 1700000000 77 1\n');
      r.feed('%odd line\n');
      r.feed('plain output\n');
      r.feed('%end 1700000000 77 1\n');
      expect(r.begins, [77]);
      expect(r.ends, [(77, '%odd line\nplain output\n')]);
      expect(r.errors, isEmpty);
    });

    test('closes a previous block when a new %begin arrives', () {
      final r = _Recorder();
      r.feed('%begin 1 5 0\nfirst\n');
      r.feed('%begin 1 6 0\nsecond\n');
      r.feed('%end 1 6 0\n');
      expect(r.begins, [5, 6]);
      expect(r.ends, [(5, 'first\n'), (6, 'second\n')]);
    });

    test('reports %error blocks as failed commands', () {
      final r = _Recorder();
      r.feed('%begin 1 8 0\nboom\n%error 1 8 0\n');
      expect(r.ends, [(8, 'boom\n')]);
      expect(r.errors.single, contains('tmux command 8 failed'));
    });

    test('command output can be empty', () {
      final r = _Recorder();
      r.feed('%begin 1 9 0\n%end 1 9 0\n');
      expect(r.begins, [9]);
      expect(r.ends, [(9, '')]);
    });

    test('stray %end is ignored', () {
      final r = _Recorder();
      r.feed('%end 1 10 0\n');
      expect(r.ends, isEmpty);
      expect(r.errors, isEmpty);
    });
  });

  group('session and lifecycle', () {
    test('parses %session-changed names with spaces', () {
      final r = _Recorder();
      r.feed('%session-changed \$3 build box\n');
      expect(r.sessions, ['build box']);
    });

    test('parses %exit with and without a reason', () {
      final r = _Recorder();
      r.feed('%exit server exited\n');
      r.feed('%exit\n');
      expect(r.exits, ['server exited', 'exit']);
    });

    test('reset drops partial lines, carry and open commands', () {
      final r = _Recorder();
      r.feed('%outp');
      r.parser.reset();
      r.feed('ut %0 dropped\n');
      expect(r.outputs, isEmpty);

      r.feed('%begin 1 11 0\npartial');
      r.parser.reset();
      r.feed('\n%end 1 11 0\n');
      expect(r.begins, [11]);
      expect(r.ends, isEmpty);
    });
  });
}
