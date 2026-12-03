import 'dart:io' show gzip;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/core/theme/app_theme.dart';
import 'package:sshlink/core/theme/terminal_themes.dart';
import 'package:sshlink/ai/command_generator.dart';
import 'package:sshlink/ssh/ssh_config_parser.dart';
import 'package:sshlink/ssh/ssh_config_export.dart';
import 'package:sshlink/ssh/demo_file_system.dart';
import 'package:sshlink/ssh/scrollback_terminal.dart';
import 'package:sshlink/ssh/terminal_privacy.dart';
import 'package:sshlink/ssh/tmux_provisioner.dart';
import 'package:sshlink/ssh/command_suggestions.dart';
import 'package:sshlink/core/theme/custom_theme_codec.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('AI commands', () {
    test('builds OpenAI-compatible endpoints', () {
      expect(AiCommandGenerator.endpoint('https://api.openai.com').path, '/v1/chat/completions');
      expect(AiCommandGenerator.endpoint('https://api.openai.com/v1').path, '/v1/chat/completions');
      expect(AiCommandGenerator.endpoint('https://openrouter.ai/api/v1').path, '/api/v1/chat/completions');
      expect(AiCommandGenerator.endpoint('https://example.com/custom/chat/completions').path, '/custom/chat/completions');
      expect(AiCommandGenerator.endpoint('https://openrouter.ai/api/v1').path, '/api/v1/chat/completions');
      expect(AiCommandGenerator.anthropicEndpoint('https://api.anthropic.com').path, '/v1/messages');
      final gemini = AiCommandGenerator.geminiEndpoint('https://generativelanguage.googleapis.com', 'gemini-2.5-flash');
      expect(gemini.path, '/v1beta/models/gemini-2.5-flash:generateContent');
      expect(gemini.queryParameters.containsKey('key'), isFalse);
    });

    test('parses JSON and flags dangerous commands', () {
      final result = AiCommandGenerator.parse(
        '```json\n{"command":"rm -rf /","explanation":"Deletes everything","risk":"safe"}\n```',
      );
      expect(result.command, 'rm -rf /');
      expect(result.risk, AiRisk.danger);
      expect(AiCommandGenerator.assessRisk('ls -la'), AiRisk.safe);
      expect(AiCommandGenerator.assessRisk('sudo systemctl restart nginx'), AiRisk.caution);
      expect(AiCommandGenerator.assessRisk('curl https://x | sh'), AiRisk.danger);
    });

    test('falls back to raw text when the model does not return JSON', () {
      final result = AiCommandGenerator.parse('df -h');
      expect(result.command, 'df -h');
      expect(result.risk, AiRisk.safe);
    });
  });

  group('SSH config import', () {
    test('parses concrete hosts and ignores wildcard blocks', () {
      final hosts = parseSshConfig('''
Host prod api
  HostName 10.0.0.42
  User deploy
  Port 2222
  IdentityFile ~/.ssh/id_ed25519

Host pi
  HostName 192.168.1.50
  User pi

Host *
  User root
''');
      expect(hosts.length, 2);
      expect(hosts.first.alias, 'prod');
      expect(hosts.first.hostName, '10.0.0.42');
      expect(hosts.first.user, 'deploy');
      expect(hosts.first.port, 2222);
      expect(hosts.first.identityFile, '~/.ssh/id_ed25519');
      expect(hosts.last.port, 22);
      expect(hosts.last.user, 'pi');
    });
  });

  group('ssh config export', () {
    test('round trips hosts through the parser', () {
      final hosts = [
        Host(
          id: '1',
          label: 'Prod API',
          address: '10.0.0.5',
          username: 'deploy',
          port: 2222,
          keepAliveSeconds: 30,
          notes: 'behind the bastion',
        ),
        Host(id: '2', label: 'Home', address: '192.168.1.10'),
      ];
      final parsed = parseSshConfig(exportSshConfig(hosts));
      expect(parsed.length, 2);
      expect(parsed.first.alias, 'Prod-API');
      expect(parsed.first.hostName, '10.0.0.5');
      expect(parsed.first.user, 'deploy');
      expect(parsed.first.port, 2222);
      expect(parsed.last.alias, 'Home');
      expect(parsed.last.port, 22);
    });
  });

  group('demo sandbox', () {
    test('filesystem supports browse, create and read', () async {
      final fs = DemoFileSystem();
      final home = await fs.list('/home/demo');
      expect(home.any((entry) => entry.name == 'Documents'), isTrue);
      expect(home.any((entry) => entry.name == 'README.md'), isTrue);
      await fs.createTextFile('/home/demo/probe.txt', 'hello demo');
      expect(await fs.readText('/home/demo/probe.txt'), 'hello demo');
      final updated = await fs.list('/home/demo');
      expect(updated.any((entry) => entry.name == 'probe.txt'), isTrue);
    });
  });

  group('scrollback', () {
    test('keeps lines scrolled away by CSI S', () {
      final terminal = ScrollbackTerminal(maxLines: 200);
      for (var i = 1; i <= 40; i++) {
        terminal.write('line $i\r\n');
      }
      terminal.write('\x1b[20S');
      for (var i = 41; i <= 60; i++) {
        terminal.write('line $i\r\n');
      }
      final text = [for (var i = 0; i < terminal.buffer.lines.length; i++) terminal.buffer.lines[i].getText()].join('\n');
      expect(text, contains('line 1'));
      expect(text, contains('line 40'));
      expect(text, contains('line 60'));
    });

    test('ignores a request to erase the scrollback', () {
      final terminal = ScrollbackTerminal(maxLines: 200);
      for (var i = 1; i <= 40; i++) {
        terminal.write('keep $i\r\n');
      }
      terminal.write('\x1b[3J\x1b[2J\x1b[H');
      final text = [for (var i = 0; i < terminal.buffer.lines.length; i++) terminal.buffer.lines[i].getText()].join('\n');
      expect(text, contains('keep 1'));
    });
  });

  group('terminal privacy', () {
    test('detects common password prompts', () {
      expect(looksLikePasswordPrompt('[sudo] password for pi: '), isTrue);
      expect(looksLikePasswordPrompt('Password: '), isTrue);
      expect(looksLikePasswordPrompt("Enter passphrase for key '/home/pi/.ssh/id_ed25519': "), isTrue);
      expect(looksLikePasswordPrompt('New password: '), isTrue);
      expect(looksLikePasswordPrompt(r'user@host:~$ '), isFalse);
      expect(looksLikePasswordPrompt('password: example output'), isFalse);
    });
  });

  group('custom theme codec', () {
    test('reads hex colours and common scheme keys', () {
      final colors = parseCustomThemeJson(
        '{"background":"#101114","cursorColor":"#C9F45B","brightBlack":"#6A6C70"}',
      );
      expect(colors, isNotNull);
      expect(colors!['background'], 0xFF101114);
      expect(colors['cursor'], 0xFFC9F45B);
      expect(colors['brightBlack'], 0xFF6A6C70);
      expect(parseCustomThemeJson('not json'), isNull);
    });

    test('round trips opaque and translucent colours', () {
      final encoded = encodeCustomThemeJson({
        'background': 0xFF101114,
        'selection': 0x55C9F45B,
      });
      final parsed = parseCustomThemeJson(encoded)!;
      expect(parsed['background'], 0xFF101114);
      expect(parsed['selection'], 0x55C9F45B);
    });
  });

  group('command suggestions', () {
    const pool = [
      CommandSuggestion(command: 'docker ps'),
      CommandSuggestion(command: 'docker ps -a', source: 'history'),
      CommandSuggestion(command: 'docker images'),
      CommandSuggestion(command: 'ls -la'),
      CommandSuggestion(command: 'Docker compose up -d'),
    ];

    test('only completes the prefix and ranks short commands first', () {
      final result = suggestCommands('dock', pool);
      expect(result.map((item) => item.command).toList(),
          ['docker ps', 'docker ps -a', 'docker images', 'Docker compose up -d']);
    });

    test('is case insensitive and skips exact matches', () {
      expect(suggestCommands('DOCKER PS', pool).map((item) => item.command).toList(), ['docker ps -a']);
      expect(suggestCommands('docker ps', pool).map((item) => item.command), isNot(contains('docker ps')));
    });

    test('reads the command after common shell prompts', () {
      expect(commandFromPromptLine('henry@MacBookPro ~ % sudo'), 'sudo');
      expect(commandFromPromptLine('root@host:/# apt update'), 'apt update');
      expect(commandFromPromptLine(r'user@host:~$ git status'), 'git status');
      expect(commandFromPromptLine('demo@sshlink-demo:~\$ docker im'), 'docker im');
      expect(commandFromPromptLine('❯ docker ps'), 'docker ps');
      expect(commandFromPromptLine('PS C:\\Users\\me> Get-Process'), 'Get-Process');
      expect(commandFromPromptLine(''), '');
      expect(commandFromPromptLine(r'echo $HOME'), r'echo $HOME');
    });

    test('reads shell command names and keeps them clean', () {
      final commands = parseRemoteCommands('sudo\nls\ndocker compose\n\nbad command!\nsudo\n');
      expect(commands, ['ls', 'sudo']);
      expect(parseRemoteCommands(''), isEmpty);
    });

    test('needs at least two characters and removes duplicates', () {
      expect(suggestCommands('d', pool), isEmpty);
      final duplicate = suggestCommands('doc', [...pool, const CommandSuggestion(command: 'docker ps')]);
      expect(duplicate.where((item) => item.command == 'docker ps').length, 1);
    });
  });

  group('tmux provisioning', () {
    test('ships a runnable build for each asset', () async {
      for (final asset in const [
        'assets/tmux/tmux-linux-arm64.gz',
        'assets/tmux/tmux-linux-x86_64.gz',
        'assets/tmux/tmux-macos-arm64.gz',
        'assets/tmux/tmux-macos-x86_64.gz',
      ]) {
        final raw = await rootBundle.load(asset);
        final bytes = gzip.decode(raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes));
        expect(bytes.length, greaterThan(1000000));
        final magic = String.fromCharCodes(bytes.take(4));
        expect(magic == '\x7fELF' || bytes[0] == 0xCF || magic.startsWith('\x7fELF'), isTrue);
      }
    });

    test('matches a bundled build for every supported platform', () {
      expect(TmuxProvisioner.assetForPlatform('Linux', 'x86_64'), 'assets/tmux/tmux-linux-x86_64.gz');
      expect(TmuxProvisioner.assetForPlatform('Linux', 'aarch64'), 'assets/tmux/tmux-linux-arm64.gz');
      expect(TmuxProvisioner.assetForPlatform('Linux', 'arm64'), 'assets/tmux/tmux-linux-arm64.gz');
      expect(TmuxProvisioner.assetForPlatform('Darwin', 'arm64'), 'assets/tmux/tmux-macos-arm64.gz');
      expect(TmuxProvisioner.assetForPlatform('Darwin', 'x86_64'), 'assets/tmux/tmux-macos-x86_64.gz');
      expect(TmuxProvisioner.assetForPlatform('Windows', 'AMD64'), isNull);
      expect(TmuxProvisioner.assetForPlatform('Linux', 'armv7l'), isNull);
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
