import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart' show TerminalView;
import 'package:sshlink/core/theme/app_theme.dart';
import 'package:sshlink/data/app_state.dart';
import 'package:sshlink/data/store.dart';
import 'package:sshlink/data/vault.dart';
import 'package:sshlink/screens/shell/app_shell.dart';
import 'package:sshlink/screens/terminal/terminal_screen.dart';
import 'package:sshlink/ssh/terminal_session.dart';
import 'package:xterm/xterm.dart' show SelectionMode;
import 'package:sshlink/screens/keychain/keychain_screen.dart';
import 'package:sshlink/screens/keychain/key_editor_screen.dart';
import 'package:sshlink/screens/forwards/forwards_screen.dart';
import 'package:sshlink/screens/forwards/forward_editor_screen.dart';
import 'package:sshlink/screens/settings/data_settings_screen.dart';
import 'package:sshlink/screens/settings/about_screen.dart';
import 'package:sshlink/screens/settings/appearance_screen.dart';
import 'package:sshlink/screens/settings/settings_screen.dart';
import 'package:sshlink/screens/settings/terminal_settings_screen.dart';
import 'package:sshlink/screens/settings/ai_settings_screen.dart';
import 'package:sshlink/screens/lock/app_lock_gate.dart';
import 'package:sshlink/screens/pro/pro_paywall_screen.dart';
import 'package:sshlink/screens/hosts/host_editor_screen.dart';
import 'package:sshlink/screens/hosts/connection_info_sheet.dart';
import 'package:sshlink/screens/snippets/snippet_editor_screen.dart';
import 'package:sshlink/data/models/forward_rule.dart';
import 'package:sshlink/data/models/ssh_key.dart';
import 'package:sshlink/data/models/host.dart';
import 'package:sshlink/data/models/snippet.dart';
import 'package:sshlink/ssh/session_manager.dart';

class _Harness {
  _Harness(this.state, this.sessions, this.directory);

  final AppState state;
  final SessionManager sessions;
  final Directory directory;

  Widget app() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        ChangeNotifierProvider<SessionManager>.value(value: sessions),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: const AppShell(),
      ),
    );
  }

  Future<void> dispose() async {
    await sessions.closeAll();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}

Future<_Harness> _createHarness() async {
  final dir = Directory('${Directory.systemTemp.path}/sshlink_ui_test_${DateTime.now().microsecondsSinceEpoch}');
  final vault = SecretVault(supportDirectory: dir);
  final store = LocalStore(dir, vault)..persistenceEnabled = false;
  final state = AppState(store: store);
  await state.seedStarterContent();
  final sessions = SessionManager(state);
  return _Harness(state, sessions, dir);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void _setSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('mobile: hosts, snippets, sessions and demo terminal', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = (await tester.runAsync(_createHarness))!;
    addTearDown(harness.dispose);

    await tester.pumpWidget(harness.app());
    await _settle(tester);

    expect(find.text('Hosts'), findsWidgets);
    expect(find.text('Add your first server'), findsOneWidget);

    await tester.tap(find.text('Snippets').last);
    await _settle(tester);
    expect(find.text('Docker status'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Follow application');
    await _settle(tester);
    expect(find.text('Follow application log'), findsOneWidget);

    await tester.tap(find.text('Sessions').last);
    await _settle(tester);
    expect(find.text('No open sessions'), findsOneWidget);

    await tester.tap(find.text('Open demo session'));
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(TerminalScreen), findsOneWidget);
    expect(find.text('Demo sandbox'), findsWidgets);
    expect(find.text('esc'), findsOneWidget);
    expect(find.text('sandbox'), findsOneWidget);

    // Back returns to the sessions list, the demo stays alive.
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await _settle(tester);
    expect(find.text('Sessions'), findsWidgets);
    expect(find.textContaining('Demo sandbox'), findsWidgets);
  });

  testWidgets('mobile: first host can be created from the empty state', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = (await tester.runAsync(_createHarness))!;
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.app());
    await _settle(tester);

    await tester.tap(find.byTooltip('New host'));
    await _settle(tester);
    expect(find.text('Label'), findsOneWidget);
    expect(find.text('Hostname or IP'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Production API'), 'Staging box');
    await tester.enterText(find.widgetWithText(TextFormField, '10.0.0.42'), 'staging.example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'deploy'), 'ubuntu');
    await tester.tap(find.text('Save'));
    await _settle(tester);

    expect(find.text('Staging box'), findsOneWidget);
    expect(find.text('ubuntu@staging.example.com:22'), findsOneWidget);
    expect(harness.state.hosts.length, 1);
  });

  testWidgets('mobile: settings opens security and terminal preferences', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = (await tester.runAsync(_createHarness))!;
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.app());
    await _settle(tester);

    await tester.tap(find.byTooltip('Settings'));
    await _settle(tester);
    expect(find.text('Local vault'), findsWidgets);
    expect(find.text('SECURITY'), findsOneWidget);
    expect(find.text('App lock'), findsOneWidget);
    expect(find.text('Session notifications'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Terminal theme'), 220, scrollable: find.byType(Scrollable).first);
    await _settle(tester);
    await tester.tap(find.text('Terminal theme'));
    await _settle(tester);
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Graphite'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Text size'), 260, scrollable: find.byType(Scrollable).last);
    await _settle(tester);
    expect(find.text('Text size'), findsOneWidget);
    expect(find.text('KEY BAR'), findsOneWidget);
  });

  testWidgets('secondary screens render on a small phone', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await harness.state.addKey(
      SshKey(
        id: '',
        name: 'Laptop',
        type: SshKeyType.ed25519,
        publicKey: 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample laptop',
        fingerprint: 'SHA256:abc123',
        createdAt: DateTime(2026),
      ),
      privateKey: '-----BEGIN OPENSSH PRIVATE KEY-----\nAAAA\n-----END OPENSSH PRIVATE KEY-----',
    );
    await harness.state.trustHost(host: '10.0.0.42', port: 22, keyType: 'ssh-ed25519', fingerprint: 'SHA256:abc123');
    await harness.state.addForward(const ForwardRule(
      id: '',
      name: 'Postgres',
      hostId: 'demo',
      type: ForwardType.local,
      bindHost: '127.0.0.1',
      bindPort: 5433,
      targetHost: '127.0.0.1',
      targetPort: 5432,
    ));
    final demo = harness.sessions.openDemo();

    Future<void> pumpScreen(Widget screen) async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: harness.state),
          ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
        ],
        child: MaterialApp(
          theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
          home: screen,
        ),
      ));
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: screen.runtimeType.toString());
    }

    await pumpScreen(const KeychainScreen());
    await pumpScreen(const KeyEditorScreen());
    await pumpScreen(ForwardsScreen(session: demo));
    await pumpScreen(ForwardEditorScreen(session: demo));
    await pumpScreen(const DataSettingsScreen());
    await pumpScreen(const AboutScreen());
    await pumpScreen(const AppearanceScreen());
    await pumpScreen(const TerminalSettingsScreen());
    await pumpScreen(const HostEditorScreen(draft: null));
    await pumpScreen(const SnippetEditorScreen());
  });

  testWidgets('quick commands open from the key bar and run a snippet', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await harness.state.addSnippet(Snippet(
      id: '',
      name: 'Quick echo',
      command: 'echo QUICK-OK',
      createdAt: DateTime(2026),
    ));
    final demo = harness.sessions.openDemo();
    demo.terminal.write('\x1b]0;OC | test\x07');
    expect(demo.usesTuiLineScroll, isTrue);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);

    await tester.tap(find.byTooltip('Quick commands'));
    await _settle(tester);
    expect(find.text('Quick commands'), findsOneWidget);
    expect(find.text('Snippets'), findsWidgets);
    expect(find.text('History'), findsWidgets);
    expect(find.text('Docker status'), findsOneWidget);

    await tester.tap(find.text('History').last);
    await _settle(tester);
    expect(find.text('No commands yet'), findsOneWidget);

    await tester.tap(find.text('Snippets').last);
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('Quick echo'), 220, scrollable: find.byType(Scrollable).last);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Quick echo'));
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(demo.terminal.buffer.getText(), contains('QUICK-OK'));
  });

  testWidgets('quick commands filters and inline add', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);

    await tester.tap(find.byTooltip('Quick commands'));
    await _settle(tester);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.byTooltip('New command'), findsOneWidget);

    await tester.tap(find.byTooltip('New command'));
    await _settle(tester);
    expect(find.text('New snippet'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Inline test');
    await tester.enterText(find.byType(TextFormField).at(2), 'echo INLINE');
    await tester.tap(find.text('Save').first);
    await _settle(tester);

    expect(harness.state.snippets.any((snippet) => snippet.name == 'Inline test'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('extended keys panel opens from Fn', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);
    await tester.tap(find.byTooltip('Function keys'));
    await _settle(tester);
    expect(find.text('Extended keys'), findsOneWidget);
    expect(find.text('F1'), findsOneWidget);
    expect(find.text('F12'), findsOneWidget);
    await tester.tap(find.text('F1'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('terminal scrollback responds to a vertical drag', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);

    demo.terminal.write(List.generate(200, (index) => 'line $index').join('\r\n'));
    await tester.pump(const Duration(milliseconds: 300));

    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: find.byType(TerminalView), matching: find.byType(Scrollable)),
    );
    final before = scrollable.position.pixels;
    await tester.drag(find.byType(TerminalView), const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 300));
    final after = scrollable.position.pixels;
    expect(after, lessThan(before));
  });

  testWidgets('terminal scrollback responds to a mouse wheel', (tester) async {
    _setSurface(tester, const Size(1280, 900));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);
    demo.terminal.write(List.generate(200, (index) => 'line $index').join('\r\n'));
    await tester.pump(const Duration(milliseconds: 300));

    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: find.byType(TerminalView), matching: find.byType(Scrollable)),
    );
    final before = scrollable.position.pixels;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    final center = tester.getCenter(find.byType(TerminalView));
    await tester.sendEventToBinding(pointer.hover(center));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scrollable.position.pixels, lessThan(before));
  });

  testWidgets('keyboard can be hidden and shown from the key bar', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    addTearDown(tester.view.resetViewInsets);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);

    final terminalView = tester.widget<TerminalView>(find.byType(TerminalView));
    final focusNode = terminalView.focusNode!;
    focusNode.requestFocus();
    await tester.pump();

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(find.byIcon(Icons.keyboard_hide_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.keyboard_hide_rounded));
    await tester.pump();
    expect(focusNode.hasFocus, isFalse);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.tap(find.byIcon(Icons.keyboard_rounded));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('key deletion is available from the keychain', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await harness.state.addKey(
      SshKey(
        id: '',
        name: 'Delete me',
        type: SshKeyType.ed25519,
        publicKey: 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample delete',
        fingerprint: 'SHA256:delete',
        createdAt: DateTime(2026),
      ),
      privateKey: '-----BEGIN OPENSSH PRIVATE KEY-----\nAAAA\n-----END OPENSSH PRIVATE KEY-----',
    );
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: const KeychainScreen(),
      ),
    ));
    await _settle(tester);
    expect(find.text('Delete me'), findsOneWidget);

    await tester.tap(find.text('Delete me'));
    await _settle(tester);
    expect(find.text('Delete key'), findsOneWidget);
    await tester.tap(find.text('Delete key'));
    await _settle(tester);
    expect(find.text('Delete key?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await _settle(tester);
    expect(harness.state.keys, isEmpty);
  });

  testWidgets('connection info shows user, host, port and public key', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final key = await harness.state.addKey(
      SshKey(
        id: '',
        name: 'Laptop',
        type: SshKeyType.ed25519,
        publicKey: 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample laptop',
        fingerprint: 'SHA256:laptop',
        createdAt: DateTime(2026),
      ),
      privateKey: '-----BEGIN OPENSSH PRIVATE KEY-----\nAAAA\n-----END OPENSSH PRIVATE KEY-----',
    );
    final host = await harness.state.addHost(Host(
      id: '',
      label: 'Prod',
      address: '10.0.0.42',
      port: 2222,
      username: 'deploy',
      authType: HostAuthType.key,
      keyId: key.id,
    ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showConnectionInfo(context, host),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await _settle(tester);
    expect(find.text('Connection info'), findsOneWidget);
    expect(find.text('ssh -p 2222 deploy@10.0.0.42'), findsOneWidget);
    expect(find.textContaining('SSH key'), findsOneWidget);
    expect(find.textContaining('ssh-ed25519'), findsWidgets);
  });

  testWidgets('AI sheet asks for configuration when disabled', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);
    await tester.tap(find.byTooltip('Quick commands'));
    await _settle(tester);
    await tester.tap(find.byTooltip('Ask AI'));
    await _settle(tester);
    expect(find.text('Open AI settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI settings explain the optional provider configuration', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: const AiSettingsScreen(),
      ),
    ));
    await _settle(tester);
    expect(find.text('AI commands'), findsWidgets);
    expect(find.text('Base URL'), findsOneWidget);
    expect(find.text('API key'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app lock requires the PIN before showing content', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await harness.state.setAppLockPin('1234');
    await harness.state.updateSettings(harness.state.settings.copyWith(appLockEnabled: true));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: const AppLockGate(child: Text('vault-content')),
      ),
    ));
    await _settle(tester);
    expect(find.text('SSHLink is locked'), findsOneWidget);
    expect(find.text('vault-content'), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, '1234');
    await tester.tap(find.text('Unlock with PIN'));
    await _settle(tester);
    expect(find.text('vault-content'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester);
    expect(find.text('vault-content'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI draft opens the snippet editor prefilled', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: SnippetEditorScreen(
          draft: Snippet(
            id: '',
            name: 'AI test',
            command: 'echo AI',
            description: 'Generated command',
            tags: ['ai', 'linux'],
            createdAt: DateTime(2026),
          ),
        ),
      ),
    ));
    await _settle(tester);
    expect(find.text('AI test'), findsOneWidget);
    expect(find.text('echo AI'), findsWidgets);
    await tester.tap(find.text('Save').first);
    await _settle(tester);
    expect(harness.state.snippets.any((snippet) => snippet.name == 'AI test'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop: sidebar navigation and no layout overflow', (tester) async {
    _setSurface(tester, const Size(1280, 900));
    final harness = (await tester.runAsync(_createHarness))!;
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.app());
    await _settle(tester);

    expect(find.text('Private SSH workspace'), findsOneWidget);
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Local vault'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Snippets').first);
    await _settle(tester);
    expect(find.text('Docker status'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Settings').first);
    await _settle(tester);
    expect(find.text('Accent colour'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('key details show the effective device username and IP', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final key = await harness.state.addKey(
      SshKey(
        id: '',
        name: 'Pi key',
        type: SshKeyType.ed25519,
        publicKey: 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPi pi',
        fingerprint: 'SHA256:pi',
        createdAt: DateTime(2026),
      ),
      privateKey: '-----BEGIN OPENSSH PRIVATE KEY-----\nAAAA\n-----END OPENSSH PRIVATE KEY-----',
    );
    await harness.state.addHost(Host(
      id: '',
      label: 'Raspberry Pi',
      address: '192.168.1.50',
      port: 22,
      username: 'pi',
      authType: HostAuthType.key,
      keyId: key.id,
      detectedUsername: 'pi',
      detectedHostname: 'raspberrypi',
      detectedLocalIp: '192.168.1.50',
      detectedPublicIp: '93.45.23.9',
      detectedAt: DateTime(2026),
    ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: const KeychainScreen(),
      ),
    ));
    await _settle(tester);
    await tester.tap(find.text('Pi key').first);
    await _settle(tester);
    expect(find.text('DEVICE'), findsOneWidget);
    expect(find.text('raspberrypi'), findsOneWidget);
    expect(find.text('93.45.23.9'), findsOneWidget);
    expect(find.text('192.168.1.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pro page always shows plans, prices and Free vs Pro', (tester) async {
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: const ProPaywallScreen(),
      ),
    ));
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('FREE E PRO A CONFRONTO'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('FREE E PRO A CONFRONTO'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Mensile'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('Mensile'), findsOneWidget);
    expect(find.text('Annuale'), findsOneWidget);
    expect(find.textContaining('4,99'), findsWidgets);
    expect(find.textContaining('44,99'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings help sheets close back to settings', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen(showBack: true)),
                ),
                child: const Text('open settings'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open settings'));
    await _settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Terminal tips'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Terminal tips'));
    await _settle(tester);
    expect(find.byTooltip('Close'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await _settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.scrollUntilVisible(find.text('About SSHLink'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('About SSHLink'));
    await _settle(tester);
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('host menu stays under settings and closes one level at a time', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.app());
    await _settle(tester);
    await tester.tap(find.text('Demo sandbox'));
    await _settle(tester);
    await tester.tap(find.byTooltip('Menu'));
    await _settle(tester);
    await tester.tap(find.text('Settings'));
    await _settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await _settle(tester);
    expect(find.text('Settings'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo session is unique and restores as a tab', (tester) async {
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final first = harness.sessions.openDemo();
    final second = harness.sessions.openDemo();
    expect(second.id, first.id);
    expect(harness.sessions.sessions.where((session) => session.isDemoSession).length, 1);
    harness.sessions.persistTabs();
    await tester.pump(const Duration(milliseconds: 100));
    expect(harness.state.openHostIds, contains('demo'));
  });

  testWidgets('real sessions track the typed line for suggestions', (tester) async {
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final session = TerminalSession(
      host: Host(
        id: 'typing',
        label: 'typing',
        address: '127.0.0.1',
        username: 'root',
        authType: HostAuthType.password,
        createdAt: DateTime(2026),
      ),
      state: harness.state,
      settings: harness.state.settings,
    );
    session.terminal.textInput('dock');
    expect(session.typedLine, 'dock');
    session.terminal.textInput('er');
    expect(session.typedLine, 'docker');
  });

  testWidgets('typing shows command suggestions and completes them', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);

    demo.terminal.textInput('docker im');
    await tester.pump(const Duration(milliseconds: 200));
    expect(demo.typedLine, 'docker im');
    expect(find.textContaining('docker images'), findsOneWidget);

    await tester.tap(find.textContaining('docker images').first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(demo.typedLine, 'docker images');
  });

  testWidgets('terminal selection shows the copy bar and copies', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final harness = await _createHarness();
    addTearDown(harness.dispose);
    final demo = harness.sessions.openDemo();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: harness.state),
        ChangeNotifierProvider<SessionManager>.value(value: harness.sessions),
      ],
      child: MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: TerminalScreen(session: demo),
      ),
    ));
    await _settle(tester);
    demo.terminal.write('hello selectable world\r\n');
    await tester.pump(const Duration(milliseconds: 300));

    final buffer = demo.terminal.buffer;
    final row = buffer.getText().split('\n').indexWhere((line) => line.contains('hello selectable'));
    expect(row, greaterThanOrEqualTo(0));
    demo.terminalController.setSelection(
      buffer.createAnchor(0, row),
      buffer.createAnchor(10, row),
      mode: SelectionMode.line,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Select All'), findsOneWidget);

    await tester.tap(find.text('Copy'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Copied'), findsOneWidget);
    expect(demo.terminalController.selection, isNull);
  });
}
