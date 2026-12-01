import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/core/theme/app_theme.dart';
import 'package:sshlink/core/theme/terminal_themes.dart';
import 'package:sshlink/core/theme/app_colors.dart';
import 'package:sshlink/core/widgets/ui.dart';
import 'package:sshlink/data/models/app_settings.dart';
import 'package:sshlink/data/models/forward_rule.dart';
import 'package:sshlink/data/models/host.dart';
import 'package:sshlink/data/models/snippet.dart';
import 'package:sshlink/data/models/ssh_key.dart';
import 'package:sshlink/ssh/key_tools.dart';
import 'package:xterm/xterm.dart';

void main() {
  group('terminal themes', () {
    test('system palette follows brightness and answers OSC colour queries', () {
      expect(
        TerminalPalette.resolve('system', Brightness.dark).theme.background,
        TerminalPalette.byId('graphite').theme.background,
      );
      expect(
        TerminalPalette.resolve('system', Brightness.light).theme.background,
        TerminalPalette.byId('paper').theme.background,
      );
      expect(TerminalPalette.resolve('nordic', Brightness.light).id, 'nordic');

      final light = TerminalPalette.resolve('system', Brightness.light);
      expect(light.isLight, isTrue);
      expect(TerminalPalette.choices(Brightness.light).first.id, 'system');

      final reply = TerminalPalette.oscColorReply('11', light.theme);
      expect(reply, isNotNull);
      expect(reply, startsWith('\x1b]11;rgb:'));
      expect(reply!.endsWith('\x1b\\'), isTrue);
      expect(TerminalPalette.oscColorReply('99', light.theme), isNull);
    });

    test('xterm forwards OSC colour queries to the session', () {
      final terminal = Terminal();
      String? code;
      List<String>? args;
      terminal.onPrivateOSC = (value, arguments) {
        code = value;
        args = arguments;
      };
      terminal.write('\x1b]11;?\x07');
      expect(code, '11');
      expect(args, ['?']);
    });
  });

  group('models', () {
    test('host JSON round trip preserves every field', () {
      final host = Host(
        id: 'h1',
        label: 'Production',
        address: '10.0.0.42',
        port: 2222,
        username: 'deploy',
        groupId: 'g1',
        tags: const ['api', 'eu'],
        colorIndex: 3,
        iconKey: 'database',
        favorite: true,
        authType: HostAuthType.key,
        keyId: 'k1',
        startupCommand: 'tmux attach',
        environment: const {'APP_DIR': '/srv/app'},
        keepAliveSeconds: 20,
        detectedUsername: 'pi',
        detectedHostname: 'raspberrypi',
        detectedLocalIp: '192.168.1.50',
        detectedPublicIp: '93.45.23.9',
      );
      final restored = Host.fromJson(host.toJson());
      expect(restored.id, 'h1');
      expect(restored.port, 2222);
      expect(restored.tags, ['api', 'eu']);
      expect(restored.authType, HostAuthType.key);
      expect(restored.environment['APP_DIR'], '/srv/app');
      expect(restored.favorite, true);
      expect(restored.connectionLine, 'deploy@10.0.0.42:2222');
      expect(restored.detectedUsername, 'pi');
      expect(restored.detectedPublicIp, '93.45.23.9');
      expect(restored.bestConnectionLine, 'pi@93.45.23.9:2222');
    });

    test('settings clamp-safe defaults', () {
      final settings = AppSettings.fromJson({'themeMode': 'dark', 'terminalFontSize': 15.5});
      expect(settings.themeMode, AppThemeMode.dark);
      expect(settings.terminalFontSize, 15.5);
      expect(settings.keyBarKeys, isNotEmpty);
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.cursorStyle, settings.cursorStyle);
      expect(restored.historyLimit, settings.historyLimit);
    });

    test('forward rule summary matches type', () {
      const rule = ForwardRule(
        id: 'f1',
        name: 'db',
        hostId: 'h1',
        type: ForwardType.local,
        bindHost: '127.0.0.1',
        bindPort: 5433,
        targetHost: '10.0.0.9',
        targetPort: 5432,
      );
      expect(rule.summary, contains('5433'));
      expect(rule.summary, contains('5432'));
      expect(ForwardRule.fromJson(rule.toJson()).type, ForwardType.local);
    });

    test('snippet variables are rendered for a host', () {
      final snippet = Snippet(
        id: 's1',
        name: 'deploy',
        command: 'ssh {{username}}@{{hostname}} -p {{port}} # {{host}} {{env:APP_DIR}}',
        createdAt: DateTime(2026),
      );
      final rendered = snippet.render(
        hostLabel: 'prod-api',
        hostname: '10.0.0.42',
        username: 'deploy',
        port: 2222,
        environment: const {'APP_DIR': '/srv/app'},
      );
      expect(rendered, contains('deploy@10.0.0.42'));
      expect(rendered, contains('-p 2222'));
      expect(rendered, contains('# prod-api'));
      expect(rendered, contains('/srv/app'));
    });

    test('known host and key serialization', () {
      final key = SshKey(
        id: 'k1',
        name: 'Work',
        type: SshKeyType.ed25519,
        publicKey: 'ssh-ed25519 AAAA test',
        fingerprint: 'SHA256:abc',
        createdAt: DateTime(2026, 1, 2),
      );
      expect(SshKey.fromJson(key.toJson()).fingerprint, 'SHA256:abc');
      final known = KnownHost(
        id: 'kh1',
        host: '10.0.0.42',
        port: 22,
        keyType: 'ssh-ed25519',
        fingerprint: 'SHA256:abc',
        addedAt: DateTime(2026),
      );
      expect(KnownHost.fromJson(known.toJson()).endpoint, '10.0.0.42:22');
    });
  });

  group('keys', () {
    test('generated Ed25519 key parses back and fingerprints match', () async {
      final generated = await KeyTools.generateEd25519(comment: 'unit-test');
      expect(generated.privateKeyPem, startsWith('-----BEGIN OPENSSH PRIVATE KEY-----'));
      expect(generated.privateKeyPem, endsWith('-----END OPENSSH PRIVATE KEY-----'));
      expect(generated.publicKeyOpenSsh, startsWith('ssh-ed25519 '));
      expect(generated.fingerprint, startsWith('SHA256:'));

      final inspected = KeyTools.inspect(generated.privateKeyPem);
      expect(inspected.type, SshKeyType.ed25519);
      expect(inspected.fingerprint, generated.fingerprint);
      expect(inspected.publicKeyOpenSsh.split(' ').take(2).join(' '),
          generated.publicKeyOpenSsh.split(' ').take(2).join(' '));
    });

    test('importing a public key is rejected with a clear message', () {
      expect(
        () => KeyTools.inspect('ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI test'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('theme', () {
    test('light and dark themes expose the SSHLink colours', () {
      final light = AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white);
      expect(light.extension<AppColors>()!.background, const Color(0xFFF5F4F2));
      expect(light.textTheme.bodyMedium!.fontFamily, 'Manrope');
      final dark = AppTheme.build(brightness: Brightness.dark, accent: const Color(0xFFC9F45B), onAccent: const Color(0xFF14160D));
      expect(dark.extension<AppColors>()!.background, const Color(0xFF131416));
    });

    testWidgets('primary button renders label and responds to taps', (tester) async {
      var tapped = false;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light, accent: const Color(0xFF1A1A1A), onAccent: Colors.white),
        home: Scaffold(
          body: Center(
            child: PrimaryButton(label: 'Connect', expand: false, onPressed: () => tapped = true),
          ),
        ),
      ));
      expect(find.text('Connect'), findsOneWidget);
      await tester.tap(find.text('Connect'));
      expect(tapped, true);
    });
  });
}
