import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/data/app_state.dart';
import 'package:sshlink/data/models/host.dart';
import 'package:sshlink/data/store.dart';
import 'package:sshlink/data/vault.dart';
import 'package:sshlink/ssh/session_prompts.dart';
import 'package:sshlink/ssh/terminal_session.dart';
import 'package:sshlink/ssh/device_info_service.dart';

/// Opt-in end-to-end check against the public Rebex SSH test server.
///
///   SSHLINK_NETWORK_TESTS=1 flutter test test/network_smoke_test.dart
///
/// It validates the whole path used by the app: host key callback, password
/// auth, PTY shell, xterm stream decoding, command echo and SFTP listing.
void main() {
  final enabled = Platform.environment['SSHLINK_NETWORK_TESTS'] == '1';

  test('SSH session and SFTP against the public test server', () async {
    final dir = Directory('${Directory.systemTemp.path}/sshlink_net_${DateTime.now().microsecondsSinceEpoch}');
    final store = LocalStore(dir, SecretVault(supportDirectory: dir))..persistenceEnabled = false;
    final state = AppState(store: store);

    SessionPrompts.hostKeyHandler = (data) async {
      expect(data.fingerprint, startsWith('SHA256:'));
      return const HostKeyDecision(accept: true, remember: false);
    };
    SessionPrompts.passwordHandler = (data) async => 'password';

    final host = Host(
      id: 'smoke',
      label: 'Rebex smoke',
      address: 'test.rebex.net',
      port: 22,
      username: 'demo',
      authType: HostAuthType.password,
      savePassword: false,
    );
    final session = TerminalSession(host: host, state: state, settings: state.settings);
    await session.connect();
    expect(session.status, SessionStatus.connected, reason: session.errorMessage);

    session.sendCommand('echo SSHLink-E2E-OK');
    await Future<void>.delayed(const Duration(seconds: 4));
    final transcript = session.terminal.buffer.getText();
    expect(transcript.contains('SSHLink-E2E-OK'), isTrue, reason: transcript);

    final info = await DeviceInfoService.detect(session.client!, includePublicIp: false);
    expect(info.username.isNotEmpty || info.hostname.isNotEmpty, isTrue);

    final sftp = await session.openSftp();
    final entries = await sftp.list('/');
    expect(entries, isNotEmpty);
    final sftp2 = await session.openSftp();
    final pub = await sftp2.list('/pub');
    expect(pub, isNotEmpty);

    await session.disconnect();
    expect(session.status, SessionStatus.disconnected);
  }, skip: enabled ? false : 'Set SSHLINK_NETWORK_TESTS=1 to run the live server check.');
}
