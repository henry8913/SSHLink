import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/ssh/session_recorder.dart';

/// Returns the transcript body that follows the header separator.
String bodyOf(SessionRecorder recorder) {
  final transcript = recorder.transcript();
  final separator = transcript.indexOf('---\n');
  expect(separator, isNot(-1), reason: 'transcript should have a header');
  return transcript.substring(separator + 4);
}

void main() {
  group('SessionRecorder', () {
    test('records only between start and stop', () {
      final recorder = SessionRecorder(hostLabel: 'example.test');

      expect(recorder.isRecording, isFalse);
      expect(recorder.startedAt, isNull);
      expect(recorder.elapsed, Duration.zero);
      expect(recorder.bytes, 0);

      recorder.record('ignored while idle');
      expect(recorder.bytes, 0);
      expect(bodyOf(recorder), isEmpty);

      recorder.start();
      expect(recorder.isRecording, isTrue);
      expect(recorder.startedAt, isNotNull);
      expect(recorder.bytes, 0);
      expect(recorder.lineCount, 0);

      recorder.record('hello\nworld');
      expect(recorder.bytes, utf8.encode('hello\nworld').length);
      expect(recorder.retainedBytes, utf8.encode('hello\nworld').length);
      expect(recorder.lineCount, 2);
      expect(bodyOf(recorder), 'hello\nworld\n');

      recorder.stop();
      expect(recorder.isRecording, isFalse);
      expect(recorder.elapsed, greaterThanOrEqualTo(Duration.zero));

      recorder.record('ignored after stop');
      expect(recorder.bytes, utf8.encode('hello\nworld').length);
      expect(recorder.transcript(), isNot(contains('ignored after stop')));
    });

    test('start clears a previous capture', () {
      final recorder = SessionRecorder(hostLabel: 'host');
      recorder.start();
      recorder.record('old output\n');
      recorder.stop();
      expect(bodyOf(recorder), 'old output\n');

      recorder.start();
      expect(recorder.bytes, 0);
      expect(recorder.retainedBytes, 0);
      expect(recorder.lineCount, 0);
      expect(recorder.warning, isNull);
      expect(bodyOf(recorder), isEmpty);
      expect(recorder.transcript(), isNot(contains('old output')));
    });

    test('strips escape sequences split across chunks', () {
      final recorder = SessionRecorder(hostLabel: 'host');
      recorder.start();

      // CSI colour sequence split between chunks.
      recorder.record('hello \x1b[3');
      recorder.record('1mred\x1b[0m world ');

      // OSC window-title, split before its BEL terminator.
      recorder.record('\x1b]0;my title');
      recorder.record('\x07!');

      // OSC-8 hyperlink using the ST terminator.
      recorder.record('\x1b]8;;https://example.com\x1b');
      recorder.record('\\link\x1b]8;;\x1b\\ done');

      // DCS sequence split across chunks.
      recorder.record('\x1bPq#0;1;2');
      recorder.record(' payload\x1b\\end');

      final body = bodyOf(recorder);
      expect(body, 'hello red world !link doneend\n');
      expect(body.contains('\x1b'), isFalse);
      expect(body.contains('31m'), isFalse);
      expect(body.contains('my title'), isFalse);
      expect(body.contains('example.com'), isFalse);
      expect(body.contains('#0;1;2'), isFalse);

      // The parser should be back in the ground state afterwards.
      recorder.record(' clean');
      expect(bodyOf(recorder), 'hello red world !link doneend clean\n');
    });

    test('normalizes CRLF and split carriage returns', () {
      final recorder = SessionRecorder(hostLabel: 'host');
      recorder.start();

      recorder.record('one\r');
      expect(bodyOf(recorder), 'one\n');

      recorder.record('\ntwo\r\nthree\r');
      expect(bodyOf(recorder), 'one\ntwo\nthree\n');

      recorder.record('\nfour\r\nfive');
      final body = bodyOf(recorder);
      expect(body, 'one\ntwo\nthree\nfour\nfive\n');
      expect(body.contains('\r'), isFalse);
      expect(recorder.lineCount, 5);
    });

    test('flush on stop resolves a trailing carriage return', () {
      final recorder = SessionRecorder(hostLabel: 'host');
      recorder.start();
      recorder.record('last line\r');
      recorder.stop();

      expect(bodyOf(recorder), 'last line\n');
      expect(recorder.lineCount, 1);
    });

    test('elapsed freezes after stop', () async {
      final recorder = SessionRecorder(hostLabel: 'host');
      recorder.start();
      await Future<void>.delayed(const Duration(milliseconds: 15));

      final running = recorder.elapsed;
      expect(running, greaterThan(Duration.zero));

      recorder.stop();
      final stopped = recorder.elapsed;
      expect(stopped, greaterThanOrEqualTo(running));

      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(recorder.elapsed, stopped);
    });

    test('caps the capture and reports a truncation warning', () {
      final recorder = SessionRecorder(hostLabel: 'host');
      recorder.start();

      final chunk = List.filled(256 * 1024, 'x').join();
      for (var index = 0; index < 12; index++) {
        recorder.record(chunk);
      }

      expect(recorder.bytes, 12 * chunk.length);
      expect(recorder.bytes, greaterThan(SessionRecorder.maxCaptureBytes));
      expect(
        recorder.retainedBytes,
        lessThanOrEqualTo(SessionRecorder.maxCaptureBytes),
      );
      expect(recorder.isTruncated, isTrue);
      expect(recorder.warning, isNotNull);
      expect(recorder.warning, contains('limit'));
      expect(recorder.warning, contains('discarded'));

      final transcript = recorder.transcript();
      expect(transcript, contains('recording truncated'));
      expect(
        bodyOf(recorder).length,
        lessThanOrEqualTo(SessionRecorder.maxCaptureBytes),
      );
      expect(transcript.length, lessThan(recorder.bytes));
    });

    test('transcript has a readable header and normalized content', () {
      final recorder = SessionRecorder(hostLabel: '  alice@example.com \n');
      recorder.start();
      recorder.record('\$ ls\r\nfile.txt\n');

      final transcript = recorder.transcript();
      expect(transcript, startsWith('SSHLink session recording\n'));
      expect(transcript, contains('Started: '));
      expect(transcript, contains('Host: alice@example.com\n'));
      expect(transcript, contains('---\n'));
      expect(bodyOf(recorder), '\$ ls\nfile.txt\n');
      expect(transcript.contains('\r'), isFalse);
      expect(recorder.hostLabel, 'alice@example.com');
    });
  });
}
