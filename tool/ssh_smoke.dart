import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

/// Manual connectivity smoke test against a public SSH test server.
/// Usage: dart run tool/ssh_smoke.dart [host] [port] [user] [password]
Future<void> main(List<String> args) async {
  final host = args.isNotEmpty ? args[0] : 'test.rebex.net';
  final port = args.length > 1 ? int.parse(args[1]) : 22;
  final user = args.length > 2 ? args[2] : 'demo';
  final password = args.length > 3 ? args[3] : 'password';

  stdout.writeln('Connecting to $user@$host:$port …');
  final socket = await SSHSocket.connect(host, port, timeout: const Duration(seconds: 15));
  final client = SSHClient(
    socket,
    username: user,
    onPasswordRequest: () => password,
    onVerifyHostKey: (type, fingerprint) {
      stdout.writeln('Host key: $type ${utf8.decode(fingerprint)}');
      return true;
    },
    keepAliveInterval: const Duration(seconds: 15),
  );
  await client.authenticated.timeout(const Duration(seconds: 30));
  stdout.writeln('Authenticated. Server: ${client.remoteVersion}');

  final session = await client.shell(pty: const SSHPtyConfig(width: 100, height: 30));
  final output = StringBuffer();
  final done = Completer<void>();
  session.stdout.listen((data) => output.write(utf8.decode(data, allowMalformed: true)));
  session.stderr.listen((data) => output.write(utf8.decode(data, allowMalformed: true)));
  session.done.then((_) {
    if (!done.isCompleted) done.complete();
  });
  session.write(Uint8List.fromList(utf8.encode('echo SSHLink-SMOKE-OK; uname -a; pwd; exit\n')));
  await done.future.timeout(const Duration(seconds: 25), onTimeout: () {});
  final text = output.toString();
  stdout.writeln('--- shell output ---');
  stdout.writeln(text);
  session.close();

  final sftp = await client.sftp();
  final entries = await sftp.listdir('.');
  stdout.writeln('--- sftp (${entries.length} entries) ---');
  for (final entry in entries.take(10)) {
    stdout.writeln('${entry.attr.mode?.type} ${entry.attr.size} ${entry.filename}');
  }
  await sftp.close();
  await client.close();
  final ok = text.contains('SSHLink-SMOKE-OK') && entries.isNotEmpty;
  stdout.writeln(ok ? 'SMOKE TEST PASSED' : 'SMOKE TEST FAILED');
  if (!ok) exitCode = 1;
}
