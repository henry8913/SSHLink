import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/data/app_state.dart';
import 'package:sshlink/data/models/host.dart';
import 'package:sshlink/data/store.dart';
import 'package:sshlink/data/vault.dart';
import 'package:sshlink/ssh/session_manager.dart';
import 'package:sshlink/ssh/ssh_config_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('jump host survives JSON round-trip', () {
    final host = Host(
      id: 'web',
      label: 'Web',
      address: '10.0.0.20',
      username: 'deploy',
      jumpHostId: 'bastion',
      createdAt: DateTime(2026),
    );
    final decoded = Host.fromJson(host.toJson());
    expect(decoded.jumpHostId, 'bastion');
    expect(decoded.toJson()['jumpHostId'], 'bastion');
    expect(host.copyWith(clearJumpHost: true).jumpHostId, isNull);
  });

  test('ssh config export includes ProxyJump for a jump host', () {
    final hosts = [
      Host(
        id: 'bastion',
        label: 'Bastion',
        address: 'bastion.example.com',
        username: 'jump',
      ),
      Host(
        id: 'web',
        label: 'Web',
        address: '10.0.0.20',
        username: 'deploy',
        jumpHostId: 'bastion',
      ),
    ];
    final config = exportSshConfig(hosts);
    expect(config, contains('ProxyJump Bastion'));
    expect(config, contains('HostName 10.0.0.20'));
  });

  test('each window is persisted separately and restored', () async {
    final dir = Directory(
      '${Directory.systemTemp.path}/sshlink_pro_test_${DateTime.now().microsecondsSinceEpoch}',
    );
    final vault = SecretVault(supportDirectory: dir);
    final store = LocalStore(dir, vault)..persistenceEnabled = false;
    final state = AppState(store: store);
    await state.seedStarterContent();
    final sessions = SessionManager(state);

    final first = sessions.openDemo();
    final second = sessions.openDemo(forceNew: true);
    expect(second.id, isNot(first.id));
    expect(second.shellName, isNot(first.shellName));
    expect(
      sessions.sessions.where((session) => session.isDemoSession).length,
      2,
    );

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(state.openWindows.length, 2);
    expect(state.openWindows.map((window) => window.shell).toSet().length, 2);

    final restored = SessionManager(state);
    await restored.restoreOpenSessions();
    expect(
      restored.sessions.where((session) => session.isDemoSession).length,
      2,
    );
    expect(
      restored.sessions.map((session) => session.shellName).toSet().length,
      2,
    );

    await restored.closeAll();
    await sessions.closeAll();
    if (await dir.exists()) await dir.delete(recursive: true);
  });
}
