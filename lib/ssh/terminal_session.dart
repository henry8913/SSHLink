import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:xterm/xterm.dart';

import '../core/notifications/notification_service.dart';
import '../data/app_state.dart';
import '../data/models/app_settings.dart';
import '../data/models/host.dart';
import '../data/store.dart';
import 'forward_manager.dart';
import 'device_info_service.dart';
import 'demo_file_system.dart';
import 'demo_machine.dart';
import 'sftp_service.dart';
import 'command_suggestions.dart';
import 'terminal_privacy.dart';
import 'tmux_control_client.dart';
import 'tmux_provisioner.dart';
import 'tmux_session_info.dart';

export 'tmux_session_info.dart';
import 'session_prompts.dart';
import 'scrollback_terminal.dart';
import 'session_recorder.dart';

enum SessionStatus {
  idle,
  connecting,
  verifyingHost,
  authenticating,
  connected,
  disconnected,
  failed,
}

class TerminalSession extends ChangeNotifier {
  static bool _tmuxNoteShown = false;
  static bool _notificationsAsked = false;

  TerminalSession({
    required this.host,
    required this.state,
    required this.settings,
    this.isDemo = false,
    this.shellName = 'sshlink',
    this.persistentSession = false,
    String? windowId,
    this.onChanged,
  }) : windowId = windowId ?? const Uuid().v4() {
    recorder = SessionRecorder(hostLabel: host.displayName);
    terminal = ScrollbackTerminal(maxLines: 20000);
    terminal.onOutput = _handleOutput;
    terminal.onResize = _handleResize;
    terminal.onTitleChange = (title) => terminalTitle = title;
    paletteId = host.terminalPaletteId ?? settings.terminalPaletteId;
    fontSize = (host.fontSize ?? settings.terminalFontSize).toDouble();
    if (isDemo) {
      status = SessionStatus.connected;
      connectedAt = DateTime.now();
      if (persistentSession) enableDemoPersistence();
      _startDemo();
    }
  }

  final Host host;
  final AppState state;
  final AppSettings settings;
  final bool isDemo;
  final VoidCallback? onChanged;

  /// Stable identity of this tab, persisted so the right window can be
  /// restored and reactivated after a restart.
  final String windowId;

  /// tmux session attached to this window. Every window on the same host uses
  /// its own name, so "New window" is an independent persistent shell.
  final String shellName;

  /// Demo windows can opt into the simulated persistent session.
  bool persistentSession;

  final String id = const Uuid().v4();

  String get tabTitle {
    final suffix = shellName == 'sshlink' ? '' : shellName.replaceFirst('sshlink-', '');
    return suffix.isEmpty ? host.displayName : '${host.displayName} · $suffix';
  }

  late final Terminal terminal;
  final TerminalController terminalController = TerminalController();
  late final SessionRecorder recorder;

  String paletteId = 'graphite';
  double fontSize = 13;
  String terminalTitle = '';

  /// Some full-screen TUIs set an "OC | ..." title; use their line-scroll
  /// keys for a smoother touch/trackpad scroll than full-page jumps.
  bool get usesTuiLineScroll => terminalTitle.startsWith('OC |') || _remoteTuiLineScroll;

  SessionStatus status = SessionStatus.idle;
  String? errorMessage;
  DateTime? connectedAt;
  DateTime? disconnectedAt;
  int bytesIn = 0;
  int bytesOut = 0;
  int reconnectAttempts = 0;

  SSHClient? _client;
  final List<SSHClient> _jumpClients = <SSHClient>[];
  final Map<String, String> _jumpPasswords = <String, String>{};
  SSHSession? _shell;
  SSHSession? _controlShell;
  TmuxControlClient? _tmuxControl;
  bool _seedAlternateScreen = false;
  bool _remoteTuiLineScroll = false;
  StreamSubscription<Uint8List>? _controlStdoutSub;
  StreamSubscription<Uint8List>? _controlStderrSub;
  RemoteFileSystem? _sftp;
  ForwardManager? _forwards;
  StreamSubscription<Uint8List>? _stdoutSub;
  StreamSubscription<Uint8List>? _stderrSub;
  bool _closingIntentionally = false;
  String? _cachedPassword;
  final StringBuffer _inputTracker = StringBuffer();
  String _recentOutput = '';
  bool _sensitiveInput = false;
  bool _escaping = false;
  bool _disposed = false;
  final List<String> remoteCommands = [];
  String? _tmuxCommand;
  bool get demoPersistenceEnabled => persistentSession;
  bool ctrlActive = false;
  bool altActive = false;
  bool shiftActive = false;
  bool metaActive = false;

  /// Handles ⌘-chords that belong to the app (copy, paste, select all, clear,
  /// close tab, new tab) instead of sending them to the remote shell. Return
  /// true when the chord was consumed.
  bool Function(String key)? onMetaChord;

  bool get isDemoSession => isDemo;
  bool get isConnected => status == SessionStatus.connected;

  /// The line the user is typing in the current prompt. Empty while a hidden
  /// input (password, passphrase) is being entered.
  String get typedLine => _sensitiveInput ? '' : _inputTracker.toString();
  bool get isSensitiveInput => _sensitiveInput;

  /// The command visible on the current prompt line, read from the buffer.
  /// More reliable than the keystroke tracker when a TUI redraws the line.
  String get currentInputLine {
    if (_sensitiveInput) return '';
    final buffer = terminal.buffer;
    var end = buffer.absoluteCursorY.clamp(0, buffer.height - 1);
    var start = end;
    while (start > 0 && buffer.lines[start].isWrapped) {
      start--;
    }
    final text = [
      for (var row = start; row <= end; row++) buffer.lines[row].getText(),
    ].join();
    return commandFromPromptLine(text);
  }
  bool get isBusy => status == SessionStatus.connecting || status == SessionStatus.authenticating || status == SessionStatus.verifyingHost;
  bool get canReconnect => !isDemo && (status == SessionStatus.disconnected || status == SessionStatus.failed);
  SSHClient? get client => _client;

  String get statusLabel => switch (status) {
        SessionStatus.idle => 'Ready',
        SessionStatus.connecting => 'Connecting',
        SessionStatus.verifyingHost => 'Verifying host',
        SessionStatus.authenticating => 'Authenticating',
        SessionStatus.connected => isDemo ? 'Demo session' : 'Connected',
        SessionStatus.disconnected => 'Disconnected',
        SessionStatus.failed => 'Connection failed',
      };

  String get durationLabel {
    final start = connectedAt;
    if (start == null) return '';
    final diff = (disconnectedAt ?? DateTime.now()).difference(start);
    if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes % 60}m';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ${diff.inSeconds % 60}s';
    return '${diff.inSeconds}s';
  }

  Future<void> connect({bool promptForPassword = false}) async {
    if (isDemo) {
      if (isBusy || isConnected) return;
      status = SessionStatus.connecting;
      errorMessage = null;
      _notify();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      terminal.write('\x1b[2J\x1b[H');
      status = SessionStatus.connected;
      connectedAt = DateTime.now();
      disconnectedAt = null;
      _startDemo();
      _notify();
      return;
    }
    if (isBusy || isConnected) return;
    _closingIntentionally = false;
    _sensitiveInput = false;
    _recentOutput = '';
    _inputTracker.clear();
    status = SessionStatus.connecting;
    errorMessage = null;
    disconnectedAt = null;
    _notify();
    if (promptForPassword) _cachedPassword = null;

    try {
      final socket = await _openTransport(host, visited: <String>{host.id});
      if (status == SessionStatus.disconnected) {
        // The user cancelled while the socket was being established.
        socket.close();
        return;
      }

      if (host.authType == HostAuthType.key) {
        status = SessionStatus.authenticating;
        _notify();
      }

      final client = await _createClient(host, socket);
      _client = client;

      await client.authenticated.timeout(const Duration(seconds: 60));
      status = SessionStatus.authenticating;
      _notify();

      var tmux = const TmuxSetup();
      if (settings.persistWithTmux) {
        tmux = await TmuxProvisioner.prepare(
          client,
          log: (message) => terminal.write('\r\n\x1b[38;5;244m[SSHLink] $message\x1b[0m\r\n'),
        ).timeout(const Duration(seconds: 120), onTimeout: () => const TmuxSetup(note: 'Persistent sessions timed out.'));
        _tmuxCommand = tmux.command;
      }

      final shell = await client.shell(
        pty: SSHPtyConfig(
          type: 'xterm-256color',
          width: terminal.viewWidth <= 0 ? 80 : terminal.viewWidth,
          height: terminal.viewHeight <= 0 ? 24 : terminal.viewHeight,
        ),
      );
      _shell = shell;
      StreamTransformer<Uint8List, Uint8List> counter() => StreamTransformer<Uint8List, Uint8List>.fromHandlers(
            handleData: (data, sink) {
              bytesIn += data.length;
              sink.add(data);
            },
          );
      _stdoutSub = shell.stdout.transform(counter()).listen((data) {
        // While the control channel is attached it owns the visible stream.
        // The normal tmux client is only used for keyboard input.
        if (_tmuxControl != null) return;
        _handleRemoteText(utf8.decode(data, allowMalformed: true));
      });
      _stderrSub = shell.stderr.transform(counter()).listen((data) {
        if (_tmuxControl != null) return;
        _handleRemoteText(utf8.decode(data, allowMalformed: true));
      });
      unawaited(shell.done.then((_) => _handleRemoteClosed('The remote shell exited.')));
      unawaited(client.done.then((_) => _handleRemoteClosed('Connection closed by the server.')));

      status = SessionStatus.connected;
      connectedAt = DateTime.now();
      reconnectAttempts = 0;
      _notify();
      await state.markConnected(host.id);
      if (!_notificationsAsked && settings.sessionNotifications) {
        _notificationsAsked = true;
        unawaited(NotificationService.requestPermissions());
      }

      _writeEnvironmentAndStartup(tmux: tmux);
      if (tmux.command != null && settings.persistWithTmux) {
        // Give the normal client time to create/attach the tmux session before
        // opening the second, raw control channel.
        Future<void>.delayed(const Duration(milliseconds: 1100), () {
          if (isConnected && !_disposed && _tmuxControl == null) {
            unawaited(_openTmuxControl(client, tmux.command!));
          }
        });
      }
      unawaited(_loadRemoteCommands(client));
      if (tmux.note != null && !_tmuxNoteShown) {
        _tmuxNoteShown = true;
        terminal.write('\r\n\x1b[38;5;244m[SSHLink] ${tmux.note}\x1b[0m\r\n');
      }
      _startAutoForwards();
      unawaited(_detectDeviceInfo(client));
    } catch (error) {
      _teardown();
      status = SessionStatus.failed;
      errorMessage = _friendlyError(error);
      _notify();
      if (settings.autoReconnect && reconnectAttempts < 2 && !_closingIntentionally) {
        reconnectAttempts++;
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (status == SessionStatus.failed || status == SessionStatus.disconnected) {
            connect();
          }
        });
      }
    }
  }

  List<TmuxSessionInfo> parseTmuxSessions(String output) {
    final sessions = <TmuxSessionInfo>[];
    for (final line in const LineSplitter().convert(output)) {
      final parts = line.split('\t');
      if (parts.length < 2) continue;
      final name = parts[0].trim();
      if (name.isEmpty) continue;
      sessions.add(TmuxSessionInfo(
        name: name,
        windows: int.tryParse(parts[1].trim()) ?? 0,
        attached: parts.length > 2 && parts[2].trim() == '1',
        created: parts.length > 3 ? int.tryParse(parts[3].trim()) : null,
      ));
    }
    return sessions;
  }

  void enableDemoPersistence() {
    persistentSession = true;
    DemoMachine.instance.persistentWindows.add(shellName);
    DemoMachine.instance.ensureTmux(shellName);
    _demoPrint('\x1b[38;5;113m[SSHLink] Persistent sessions enabled (simulated tmux).\x1b[0m');
    _demoPrint('\x1b[38;5;245mReopen the app and this demo tab will be restored.\x1b[0m');
    _notify();
  }

  Future<List<TmuxSessionInfo>> tmuxSessions() async {
    if (isDemo) return List<TmuxSessionInfo>.from(DemoMachine.instance.tmuxSessions);
    final client = _client;
    final tmux = _tmuxCommand;
    if (client == null || tmux == null) return const [];
    final output = await client.run(
      "$tmux list-sessions -F '#{session_name}\\t#{session_windows}\\t#{session_attached}\\t#{session_created}' 2>/dev/null || true",
    ).timeout(const Duration(seconds: 8));
    return parseTmuxSessions(utf8.decode(output, allowMalformed: true));
  }

  Future<void> attachTmuxSession(String name) async {
    if (isDemo) {
      _demoPrint('\x1b[38;5;245m[tmux] switched to $name\x1b[0m');
      return;
    }
    final tmux = _tmuxCommand;
    if (tmux == null) return;
    final quoted = _quoteShell(name);
    sendCommand('if [ -n "\$TMUX" ]; then $tmux switch-client -t $quoted; else exec $tmux attach -t $quoted; fi');
  }

  Future<void> newTmuxSession(String name) async {
    if (isDemo) {
      DemoMachine.instance.tmuxSessions.add(TmuxSessionInfo(name: name, windows: 1, attached: false));
      _demoPrint('\x1b[38;5;245m[tmux] created session $name\x1b[0m');
      return;
    }
    final tmux = _tmuxCommand;
    if (tmux == null) return;
    final quoted = _quoteShell(name);
    sendCommand('if [ -n "\$TMUX" ]; then $tmux new-session -d -s $quoted && $tmux switch-client -t $quoted; else exec $tmux new -s $quoted; fi');
  }

  Future<void> killTmuxSession(String name) async {
    if (isDemo) {
      DemoMachine.instance.tmuxSessions.removeWhere((session) => session.name == name);
      _demoPrint('\x1b[38;5;245m[tmux] killed session $name\x1b[0m');
      return;
    }
    final client = _client;
    final tmux = _tmuxCommand;
    if (client == null || tmux == null) return;
    await client.run('$tmux kill-session -t ${_quoteShell(name)} 2>/dev/null || true');
  }

  static String _quoteShell(String value) => "'${value.replaceAll("'", "'\\''")}'";

  Future<void> _loadRemoteCommands(SSHClient client) async {
    if (isDemo) return;
    try {
      final output = await client.run(
        "if command -v bash >/dev/null 2>&1; then bash -lc 'compgen -c' 2>/dev/null; "
        "else (IFS=:; for d in \$PATH; do ls \"\$d\" 2>/dev/null; done); fi",
      ).timeout(const Duration(seconds: 15));
      final commands = parseRemoteCommands(utf8.decode(output, allowMalformed: true));
      if (commands.isEmpty || _disposed) return;
      remoteCommands
        ..clear()
        ..addAll(commands);
      _notify();
    } catch (_) {
      // Shell completion data is optional.
    }
  }

  Future<void> _detectDeviceInfo(SSHClient client) async {
    // Give the shell a moment to settle, then discover the remote identity.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!isConnected) return;
    try {
      final info = await DeviceInfoService.detect(
        client,
        includePublicIp: settings.detectPublicIp,
      );
      if (info.isEmpty) return;
      await state.patchHost(host.id, (current) => current.copyWith(
            detectedUsername: info.username,
            detectedHostname: info.hostname,
            detectedLocalIp: info.localIp,
            detectedPublicIp: info.publicIp,
            detectedAt: DateTime.now(),
          ));
    } catch (_) {
      // Discovery is optional and must never break a session.
    }
  }

  void _startAutoForwards() {
    final rules = state.forwardsForHost(host.id).where((rule) => rule.autoStart).toList();
    if (rules.isEmpty) return;
    final manager = requireForwardManager();
    for (final rule in rules) {
      Future<void>.delayed(const Duration(milliseconds: 800), () async {
        if (!isConnected) return;
        try {
          await manager.start(rule);
        } catch (_) {
          // Individual tunnel failures are visible in Port forwarding.
        }
      });
    }
  }

  void _writeEnvironmentAndStartup({TmuxSetup tmux = const TmuxSetup()}) {
    final env = host.environment;
    final commands = <String>[];
    for (final entry in env.entries) {
      final key = entry.key.trim();
      if (key.isEmpty) continue;
      final escaped = entry.value.replaceAll("'", "'\\''");
      commands.add("export $key='$escaped'");
    }
    final startup = host.startupCommand.trim();
    if (startup.isNotEmpty) {
      commands.addAll(startup.split('\n').where((line) => line.trim().isNotEmpty));
    }
    if (settings.persistWithTmux && tmux.command != null) {
      final t = tmux.command;
      // Keep tmux off the alternate screen so the local terminal keeps the
      // scrollback. Without this, a phone cannot scroll the tmux session and
      // has to rely on copy-mode, which captures typing and feels broken.
      commands.add(
        "if $t start-server 2>/dev/null; then "
        "if ! $t show -gv terminal-overrides 2>/dev/null | grep -q 'smcup@'; then "
        "$t set -ga terminal-overrides ',*:smcup@:rmcup@' 2>/dev/null; fi; "
        "$t set -g history-limit 50000 2>/dev/null; fi; "
        "clear; exec $t new -A -s $shellName",
      );
    }
    if (commands.isEmpty) return;
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!isConnected) return;
      for (final command in commands) {
        _writeRaw('$command\n');
      }
    });
  }

  /// Opens the second tmux client in control mode. The normal shell keeps
  /// handling keyboard input; this channel only receives `%output`, which is
  /// the full pane byte stream, so local scrollback is complete.
  Future<void> _openTmuxControl(SSHClient client, String tmux) async {
    if (_tmuxControl != null || _disposed || !isConnected) return;
    try {
      final info = await client.run(
        "$tmux display-message -p -t ${_quoteShell(shellName)} '#{alternate_on}|#{pane_title}' 2>/dev/null || true",
      ).timeout(const Duration(seconds: 5));
      final parts = utf8.decode(info, allowMalformed: true).trim().split('|');
      _seedAlternateScreen = parts.isNotEmpty && parts.first.trim() == '1';
      _remoteTuiLineScroll = parts.length > 1 && parts.sublist(1).join('|').startsWith('OC |');
    } catch (_) {
      _seedAlternateScreen = false;
    }
    final command = "TERM=xterm-256color exec $tmux -CC new -A -s ${_quoteShell(shellName)}";
    try {
      final shell = await client.execute(
        command,
        pty: SSHPtyConfig(
          type: 'xterm-256color',
          width: terminal.viewWidth <= 0 ? 80 : terminal.viewWidth,
          height: terminal.viewHeight <= 0 ? 24 : terminal.viewHeight,
        ),
      );
      if (_disposed || !isConnected) {
        shell.close();
        return;
      }
      _controlShell = shell;
      final control = TmuxControlClient(
        shellName: shellName,
        onOutput: _handleRemoteText,
        onCapture: _seedFromTmuxCapture,
        onExit: (reason) {
          _tmuxControl = null;
          _controlShell = null;
          if (!_closingIntentionally && isConnected) {
            _handleRemoteClosed(reason);
          }
        },
        onError: (message) {
          if (_disposed) return;
          terminal.write('\r\n\x1b[38;5;244m[SSHLink] $message\x1b[0m\r\n');
        },
      );
      _tmuxControl = control;
      control.attach(shell);
      _controlStdoutSub = shell.stdout.listen((data) {
        bytesIn += data.length;
        control.add(data);
      });
      _controlStderrSub = shell.stderr.listen((data) {
        final text = utf8.decode(data, allowMalformed: true).trim();
        if (text.isNotEmpty) {
          terminal.write('\r\n\x1b[38;5;244m[SSHLink] $text\x1b[0m\r\n');
        }
      });
      unawaited(shell.done.then((_) {
        if (_tmuxControl == control) {
          _tmuxControl = null;
          _controlShell = null;
          if (!_closingIntentionally && isConnected) {
            _handleRemoteClosed('The raw tmux stream closed; reconnecting.');
          }
        }
      }));
      control.resize(terminal.viewWidth, terminal.viewHeight);
      Future<void>.delayed(const Duration(seconds: 6), () {
        if (_disposed || !isConnected) return;
        if (_tmuxControl == control && !control.ready) {
          _tmuxControl = null;
          _controlShell = null;
          unawaited(control.dispose());
          terminal.write(
            '\r\n\x1b[38;5;244m[SSHLink] tmux control mode did not start; using the normal client.\x1b[0m\r\n',
          );
        }
      });
    } catch (error) {
      _tmuxControl = null;
      _controlShell = null;
      terminal.write(
        '\r\n\x1b[38;5;244m[SSHLink] Raw tmux stream unavailable: $error\x1b[0m\r\n',
      );
    }
  }

  void _seedFromTmuxCapture(String text) {
    terminal.buffer.clear();
    // capture-pane carries the pane contents, not its alternate-screen mode.
    // Restore that bit explicitly so TUIs keep receiving scroll keys instead
    // of being treated as a normal shell buffer.
    terminal.write(_seedAlternateScreen ? '\x1b[?1049h' : '\x1b[?1049l');
    terminal.write('\x1b[2J\x1b[H');
    if (text.isNotEmpty) {
      final normalized = text
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .replaceAll('\n', '\r\n');
      _handleRemoteText(normalized.endsWith('\r\n') ? normalized : '$normalized\r\n');
    }
    _notify();
  }

  /// Opens the TCP transport for [target]. When the host has a jump box the
  /// connection is tunnelled through it with an SSH direct-tcpip channel,
  /// supporting chains (jump host of a jump host).
  Future<SSHSocket> _openTransport(Host target, {required Set<String> visited}) async {
    final jumpId = target.jumpHostId;
    if (jumpId == null || jumpId.isEmpty) {
      return SSHSocket.connect(
        target.address,
        target.port,
        timeout: const Duration(seconds: 15),
      );
    }
    if (!state.settings.proActive) {
      throw StateError('Jump hosts are part of SSHLink Pro. Edit the host or upgrade to use this route.');
    }
    final jump = state.hostById(jumpId);
    if (jump == null) {
      throw StateError('The jump host for ${target.displayName} no longer exists. Edit the host and choose another one.');
    }
    if (visited.contains(jump.id)) {
      throw StateError('Jump host loop detected: ${target.displayName} → ${jump.displayName}.');
    }
    terminal.write('\r\n\x1b[38;5;244m[SSHLink] Jumping through ${jump.displayName}…\x1b[0m\r\n');
    final jumpClient = await _connectJumpHost(jump, visited: {...visited, jump.id});
    final channel = await jumpClient.forwardLocal(
      target.address,
      target.port,
      localHost: '127.0.0.1',
      localPort: 0,
    );
    return channel;
  }

  Future<SSHClient> _connectJumpHost(Host jump, {required Set<String> visited}) async {
    final socket = await _openTransport(jump, visited: visited);
    final client = await _createClient(jump, socket);
    try {
      await client.authenticated.timeout(const Duration(seconds: 60));
      _jumpClients.add(client);
      terminal.write('\r\n\x1b[38;5;244m[SSHLink] Jump host ${jump.displayName} ready.\x1b[0m\r\n');
      return client;
    } catch (error) {
      try {
        await client.close();
      } catch (_) {}
      rethrow;
    }
  }

  Future<SSHClient> _createClient(Host target, SSHSocket socket) async {
    final identities = await _loadIdentities(target);
    return SSHClient(
      socket,
      username: target.username.isEmpty ? 'root' : target.username,
      identities: identities,
      onVerifyHostKey: (type, fingerprint) => _verifyHostKeyFor(target, type, fingerprint),
      onPasswordRequest: () => _requestPasswordFor(target),
      onUserInfoRequest: (request) => _requestUserInfoFor(target, request),
      onUserauthBanner: (banner) {
        terminal.write('\r\n\x1b[38;5;244m${target.displayName}: $banner\x1b[0m\r\n');
      },
      keepAliveInterval: Duration(seconds: target.keepAliveSeconds <= 0 ? 10 : target.keepAliveSeconds),
      handshakeTimeout: const Duration(seconds: 20),
      authTimeout: const Duration(seconds: 60),
    );
  }

  Future<List<SSHKeyPair>?> _loadIdentities(Host target) async {
    if (target.authType != HostAuthType.key) return null;
    final key = state.keyById(target.keyId);
    if (key == null) {
      throw StateError('No SSH key selected for ${target.displayName}. Edit the host and choose a key.');
    }
    final pem = state.keyPrivate(key.id);
    if (pem == null || pem.isEmpty) {
      throw StateError('The private key "${key.name}" is missing from the keychain.');
    }
    var passphrase = state.keyPassphrase(key.id);
    List<SSHKeyPair> pairs;
    try {
      pairs = SSHKeyPair.fromPem(pem, passphrase);
    } catch (_) {
      passphrase = await SessionPrompts.requestKeyPassphrase(key);
      if (passphrase == null || passphrase.isEmpty) {
        throw StateError('The key "${key.name}" could not be unlocked.');
      }
      try {
        pairs = SSHKeyPair.fromPem(pem, passphrase);
      } catch (_) {
        throw StateError('Incorrect passphrase for "${key.name}".');
      }
      await state.vault.put(SecretKeys.keyPassphrase(key.id), passphrase);
    }
    if (pairs.isEmpty) throw StateError('The key "${key.name}" contains no usable identity.');
    return pairs;
  }

  FutureOr<bool> _verifyHostKeyFor(Host target, String type, Uint8List fingerprint) async {
    final fp = utf8.decode(fingerprint, allowMalformed: true);
    final known = state.knownHostFor(target.address, target.port);
    if (known != null) {
      if (known.fingerprint == fp && (known.keyType == type || known.keyType.isEmpty)) {
        return true;
      }
      status = SessionStatus.verifyingHost;
      _notify();
      final decision = await SessionPrompts.verifyHostKey(HostKeyPromptData(
        host: target.address,
        port: target.port,
        keyType: type,
        fingerprint: fp,
        previousFingerprint: known.fingerprint,
        changed: true,
      ));
      status = SessionStatus.authenticating;
      _notify();
      if (decision.accept && decision.remember) {
        await state.trustHost(host: target.address, port: target.port, keyType: type, fingerprint: fp);
      }
      return decision.accept;
    }

    status = SessionStatus.verifyingHost;
    _notify();
    final decision = await SessionPrompts.verifyHostKey(HostKeyPromptData(
      host: target.address,
      port: target.port,
      keyType: type,
      fingerprint: fp,
    ));
    status = SessionStatus.authenticating;
    _notify();
    if (decision.accept && decision.remember) {
      await state.trustHost(host: target.address, port: target.port, keyType: type, fingerprint: fp);
    }
    return decision.accept;
  }

  FutureOr<String?> _requestPasswordFor(Host target) async {
    final isTarget = target.id == host.id;
    final cached = isTarget ? _cachedPassword : _jumpPasswords[target.id];
    if (cached != null) return cached;
    final saved = target.savePassword ? state.hostPassword(target.id) : null;
    if (saved != null && saved.isNotEmpty) {
      if (isTarget) {
        _cachedPassword = saved;
      } else {
        _jumpPasswords[target.id] = saved;
      }
      return saved;
    }
    final entered = await SessionPrompts.requestPassword(PasswordPromptData(
      host: target.address,
      username: target.username.isEmpty ? 'root' : target.username,
      purpose: PasswordPurpose.password,
    ));
    if (entered == null) return null;
    if (isTarget) {
      _cachedPassword = entered;
    } else {
      _jumpPasswords[target.id] = entered;
    }
    if (target.savePassword) {
      await state.setHostPassword(target.id, entered);
      await state.patchHost(target.id, (h) => h.copyWith(savePassword: true));
    }
    return entered;
  }

  FutureOr<List<String>?> _requestUserInfoFor(Host target, SSHUserInfoRequest request) async {
    final answers = <String>[];
    final saved = state.hostPassword(target.id);
    for (final prompt in request.prompts) {
      final text = prompt.promptText.toLowerCase();
      if (!prompt.echo && text.contains('password') && saved != null && saved.isNotEmpty) {
        answers.add(saved);
        continue;
      }
      final entered = await SessionPrompts.requestPassword(PasswordPromptData(
        host: target.address,
        username: target.username.isEmpty ? 'root' : target.username,
        purpose: PasswordPurpose.keyboardInteractive,
      ));
      if (entered == null) return null;
      answers.add(entered);
    }
    return answers;
  }

  void _handleResize(int width, int height, int pixelWidth, int pixelHeight) {
    _shell?.resizeTerminal(width, height, pixelWidth, pixelHeight);
    _controlShell?.resizeTerminal(width, height, pixelWidth, pixelHeight);
    _tmuxControl?.resize(width, height);
  }

  void _handleRemoteText(String text) {
    recorder.record(text);
    terminal.write(text);
    _recentOutput = (_recentOutput + text).length > 400
        ? (_recentOutput + text).substring((_recentOutput + text).length - 400)
        : _recentOutput + text;
    if (looksLikePasswordPrompt(_recentOutput)) {
      _sensitiveInput = true;
      _inputTracker.clear();
      _recentOutput = '';
    }
  }

  void _handleRemoteClosed(String reason) {
    if (_closingIntentionally || isDemo) return;
    if (status == SessionStatus.disconnected || status == SessionStatus.failed) return;
    status = SessionStatus.disconnected;
    disconnectedAt = DateTime.now();
    errorMessage = reason;
    terminal.write('\r\n\x1b[38;5;244m[SSHLink] $reason\x1b[0m\r\n');
    _notify();
  }

  void _handleOutput(String data) {
    var payload = data;
    // iOS software keyboards often send LF for Return. A terminal expects CR.
    if (payload == '\n' || payload == '\r\n' || payload == '\r') {
      if (shiftActive) {
        payload = '\n';
        shiftActive = false;
        _notify();
      } else if (payload != '\r') {
        payload = '\r';
      }
    }
    if (metaActive && payload.length == 1 && !ctrlActive && !altActive) {
      final consumed = onMetaChord?.call(payload.toLowerCase()) ?? false;
      if (consumed) {
        metaActive = false;
        _notify();
        return;
      }
    }
    if ((ctrlActive || altActive || shiftActive || metaActive) && payload.isNotEmpty) {
      var first = data.substring(0, 1);
      final rest = data.substring(1);
      if (shiftActive) {
        first = _applyShift(first);
        shiftActive = false;
      }
      if (ctrlActive) {
        final code = first.toUpperCase().codeUnitAt(0);
        first = (code >= 64 && code <= 95) ? String.fromCharCode(code - 64) : first;
        ctrlActive = false;
      }
      if (altActive) {
        first = '\x1b$first';
        altActive = false;
      }
      if (metaActive) {
        first = '\x1b$first';
        metaActive = false;
      }
      payload = first + rest;
      _notify();
    }
    if (isDemo) {
      _demoInput(payload);
      _trackInput(payload);
      return;
    }
    _writeRaw(payload);
    _trackInput(payload);
  }

  void _writeRaw(String data) {
    final bytes = utf8.encode(data);
    bytesOut += bytes.length;
    _shell?.write(Uint8List.fromList(bytes));
  }

  void _trackInput(String data) {
    if (_sensitiveInput) {
      for (final rune in data.runes) {
        if (rune == 13 || rune == 10 || rune == 3) {
          _sensitiveInput = false;
          _inputTracker.clear();
          _notify();
        }
      }
      return;
    }
    var changed = false;
    for (final rune in data.runes) {
      if (_escaping) {
        if (rune >= 0x40 && rune <= 0x7e) _escaping = false;
        continue;
      }
      if (rune == 27) {
        _escaping = true;
        continue;
      }
      if (rune == 13) {
        final command = _inputTracker.toString().trim();
        if (settings.historyEnabled && !isDemo && command.isNotEmpty && command.length < 400) {
          unawaited(state.addHistory(command, hostId: host.id, hostLabel: host.displayName, source: 'terminal'));
        }
        _inputTracker.clear();
        changed = true;
      } else if (rune == 127 || rune == 8) {
        if (_inputTracker.isNotEmpty) {
          final text = _inputTracker.toString();
          _inputTracker.clear();
          _inputTracker.write(text.substring(0, text.length - 1));
          changed = true;
        }
      } else if (rune == 3) {
        _inputTracker.clear();
        changed = true;
      } else if (rune == 27) {
        // Ignore escape sequences (arrows, function keys).
        _inputTracker.clear();
        changed = true;
      } else if (rune >= 32 && rune != 127) {
        if (_inputTracker.length < 500) _inputTracker.writeCharCode(rune);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  /// Appends the rest of [command] to the current prompt without running it,
  /// so suggestions behave like editor autocomplete.
  void completeTypedLine(String command) {
    final typed = typedLine;
    if (!command.toLowerCase().startsWith(typed.toLowerCase()) || command.length <= typed.length) {
      return;
    }
    final suffix = command.substring(typed.length);
    sendText(suffix);
    _inputTracker.write(suffix);
    _notify();
  }

  void sendCommand(String command, {bool recordHistory = true, bool execute = true}) {
    final text = execute ? '$command\n' : command;
    if (isDemo) {
      _demoExecute(command);
      return;
    }
    _writeRaw(text);
    if (recordHistory) {
      unawaited(state.addHistory(command, hostId: host.id, hostLabel: host.displayName, source: 'snippet'));
    }
  }

  void sendText(String text) {
    if (isDemo) {
      _demoInput(text);
      return;
    }
    _writeRaw(text);
  }

  void sendKeyBarKey(String key) {
    const sequences = <String, String>{
      'esc': '\x1b',
      'tab': '\t',
      'up': '\x1b[A',
      'down': '\x1b[B',
      'right': '\x1b[C',
      'left': '\x1b[D',
      'home': '\x1b[H',
      'end': '\x1b[F',
      'pgup': '\x1b[5~',
      'pgdn': '\x1b[6~',
      'delete': '\x1b[3~',
      'insert': '\x1b[2~',
      'enter': '\r',
      'enter-newline': '\n',
      'q': 'q',
      'slash': '/',
      'dash': '-',
      'pipe': '|',
      'tilde': '~',
      'colon': ':',
      'ctrl-c': '\x03',
      'ctrl-d': '\x04',
      'ctrl-z': '\x1a',
      'ctrl-l': '\x0c',
      'f1': '\x1bOP',
      'f2': '\x1bOQ',
      'f3': '\x1bOR',
      'f4': '\x1bOS',
      'f5': '\x1b[15~',
      'f6': '\x1b[17~',
      'f7': '\x1b[18~',
      'f8': '\x1b[19~',
      'f9': '\x1b[20~',
      'f10': '\x1b[21~',
      'f11': '\x1b[23~',
      'f12': '\x1b[24~',
    };
    var seq = sequences[key];
    if (seq == null) return;

    // Sticky modifiers behave like a Mac keyboard: they apply to the next key.
    if (key == 'tab' && shiftActive) {
      seq = '\x1b[Z'; // back-tab
    } else if (key == 'enter' && shiftActive) {
      seq = '\n'; // Shift+Return inserts a newline instead of submitting
    } else if (const {'up', 'down', 'left', 'right', 'home', 'end', 'pgup', 'pgdn'}.contains(key) &&
        (ctrlActive || altActive || shiftActive)) {
      seq = _modifiedNavigationSequence(key, ctrl: ctrlActive, alt: altActive, shift: shiftActive);
    }

    final usedModifiers = ctrlActive || altActive || shiftActive || metaActive;
    ctrlActive = false;
    altActive = false;
    shiftActive = false;
    metaActive = false;

    if (isDemo) {
      _demoInput(seq);
    } else {
      _shell?.write(Uint8List.fromList(utf8.encode(seq)));
      bytesOut += seq.length;
    }
    if (key == 'ctrl-c') {
      _trackInput('\x03');
    } else if (seq == '\r' || RegExp(r'^[\x20-\x7e]+$').hasMatch(seq)) {
      _trackInput(seq);
    }
    if (usedModifiers) _notify();
  }

  /// Encodes Ctrl/Alt/Shift into the xterm modifier parameter, e.g. Shift+Up
  /// becomes ESC[1;2A and Ctrl+Left becomes ESC[1;5D.
  static String _modifiedNavigationSequence(
    String key, {
    required bool ctrl,
    required bool alt,
    required bool shift,
  }) {
    final mod = 1 + (shift ? 1 : 0) + (alt ? 2 : 0) + (ctrl ? 4 : 0);
    if (mod == 1) {
      return switch (key) {
        'up' => '\x1b[A',
        'down' => '\x1b[B',
        'right' => '\x1b[C',
        'left' => '\x1b[D',
        'home' => '\x1b[H',
        'end' => '\x1b[F',
        'pgup' => '\x1b[5~',
        'pgdn' => '\x1b[6~',
        _ => '',
      };
    }
    return switch (key) {
      'up' => '\x1b[1;${mod}A',
      'down' => '\x1b[1;${mod}B',
      'right' => '\x1b[1;${mod}C',
      'left' => '\x1b[1;${mod}D',
      'home' => '\x1b[1;${mod}H',
      'end' => '\x1b[1;${mod}F',
      'pgup' => '\x1b[5;$mod~',
      'pgdn' => '\x1b[6;$mod~',
      _ => '',
    };
  }

  /// Sends a Ctrl-modified character (for the on-screen Ctrl key).
  static String _applyShift(String value) {
    if (value.length != 1) return value;
    final code = value.codeUnitAt(0);
    if (code >= 97 && code <= 122) return value.toUpperCase();
    const shifted = <String, String>{
      '1': '!', '2': '@', '3': '#', '4': r'$', '5': '%', '6': '^', '7': '&',
      '8': '*', '9': '(', '0': ')', '`': '~', '-': '_', '=': '+', '[': '{',
      ']': '}', r'\': '|', ';': ':', "'": '"', ',': '<', '.': '>', '/': '?',
    };
    return shifted[value] ?? value;
  }

  void toggleModifier(String key) {
    switch (key) {
      case 'ctrl':
        ctrlActive = !ctrlActive;
      case 'alt':
        altActive = !altActive;
      case 'shift':
        shiftActive = !shiftActive;
      case 'meta':
        metaActive = !metaActive;
    }
    _notify();
  }

  /// Writes a terminal reply (for example an OSC colour response) straight to
  /// the remote shell without going through the modifier or history pipeline.
  void sendTerminalReply(String data) {
    if (isDemo) return;
    _writeRaw(data);
  }

  /// Line scroll keys used by some full-screen TUIs: Ctrl+Alt+Y / Ctrl+Alt+E.
  void sendTuiLineScroll({required bool down}) {
    _writeRaw(down ? '\x1b\x05' : '\x1b\x19');
  }

  void sendCtrl(String char) {
    if (char.isEmpty) return;
    final code = char.toUpperCase().codeUnitAt(0);
    if (code < 64 || code > 95) return;
    final ctrl = String.fromCharCode(code - 64);
    if (isDemo) {
      _demoInput(ctrl);
    } else {
      _writeRaw(ctrl);
    }
  }

  Future<RemoteFileSystem> openSftp() async {
    if (_sftp != null) return _sftp!;
    if (isDemo) {
      final demo = DemoFileSystem();
      _sftp = demo;
      return demo;
    }
    final client = _client;
    if (client == null) throw StateError('Connect to the host before opening SFTP.');
    final service = SftpService(client);
    _sftp = service;
    return service;
  }

  /// Reads the full tmux pane history (up to the configured limit). Falls back
  /// to the local buffer when the host has no tmux.
  Future<String> captureHistory({int lines = 20000}) async {
    if (isDemo) return terminal.buffer.getText();
    final client = _client;
    final tmux = _tmuxCommand;
    if (client == null || tmux == null) return terminal.buffer.getText();
    try {
      final output = await client
          .run("$tmux capture-pane -p -J -S -$lines 2>/dev/null || true")
          .timeout(const Duration(seconds: 15));
      final text = utf8.decode(output, allowMalformed: true);
      return text.trim().isEmpty ? terminal.buffer.getText() : text;
    } catch (_) {
      return terminal.buffer.getText();
    }
  }

  /// Runs a one-off command over the existing SSH transport without touching
  /// the interactive shell. Used by the dashboard and multi-exec.
  Future<String> runCommand(String command, {Duration timeout = const Duration(seconds: 30)}) async {
    if (isDemo) {
      throw StateError('The demo has no real command channel.');
    }
    final client = _client;
    if (client == null || !isConnected) {
      throw StateError('Connect to ${host.displayName} first.');
    }
    final output = await client.run(command).timeout(timeout);
    return utf8.decode(output, allowMalformed: true);
  }

  ForwardManager requireForwardManager() {
    final existing = _forwards;
    if (existing != null) return existing;
    final client = _client;
    if (client == null) throw StateError('Connect to the host before starting a tunnel.');
    final manager = ForwardManager(client: client);
    _forwards = manager;
    return manager;
  }

  Future<ForwardManager?> ensureForwardManager() async {
    if (_client == null) return null;
    return requireForwardManager();
  }

  void updateAppearance({String? palette, double? size}) {
    if (palette != null) paletteId = palette;
    if (size != null) fontSize = size;
    _notify();
  }

  /// Closes the current transport and opens a new one, keeping the terminal
  /// buffer and the tab. Used after the app returns from the background.
  Future<void> forceReconnect() async {
    if (isDemo || isBusy) return;
    if (isConnected) {
      await disconnect();
    }
    await connect();
  }

  Future<void> disconnect() async {
    _closingIntentionally = true;
    recorder.stop();
    try {
      await _stdoutSub?.cancel().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      await _stderrSub?.cancel().timeout(const Duration(seconds: 2));
    } catch (_) {}
    _stdoutSub = null;
    _stderrSub = null;
    try {
      await Future<void>.sync(() => _shell?.close()).timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      await _client?.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    _teardown();
    if (status != SessionStatus.failed) {
      status = SessionStatus.disconnected;
    }
    disconnectedAt = DateTime.now();
    _notify();
  }

  void _teardown() {
    _controlStdoutSub?.cancel();
    _controlStderrSub?.cancel();
    _controlStdoutSub = null;
    _controlStderrSub = null;
    unawaited(_tmuxControl?.dispose());
    _tmuxControl = null;
    _controlShell = null;
    _shell = null;
    _client = null;
    for (final jump in _jumpClients) {
      unawaited(jump.close());
    }
    _jumpClients.clear();
    _jumpPasswords.clear();
    unawaited(_sftp?.close());
    _sftp = null;
    unawaited(_forwards?.stopAll());
    _forwards = null;
  }

  void _notify() {
    notifyListeners();
    onChanged?.call();
  }

  @override
  void dispose() {
    _disposed = true;
    _closingIntentionally = true;
    recorder.stop();
    _stdoutSub?.cancel();
    _stderrSub?.cancel();
    _controlStdoutSub?.cancel();
    _controlStderrSub?.cancel();
    unawaited(_tmuxControl?.dispose());
    _tmuxControl = null;
    try {
      _shell?.close();
      _controlShell?.close();
      _client?.close();
      for (final jump in _jumpClients) {
        jump.close();
      }
    } catch (_) {}
    _jumpClients.clear();
    _forwards?.dispose();
    terminalController.dispose();
    super.dispose();
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    final lower = text.toLowerCase();
    if (lower.contains('socketexception') || lower.contains('connection refused')) {
      return 'Could not reach ${host.address}:${host.port}. Check the address, port and network.';
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return 'The connection to ${host.address}:${host.port} timed out.';
    }
    if (lower.contains('all authentication methods failed') || lower.contains('authentication failed')) {
      return 'Authentication failed. Check the username, password or SSH key.';
    }
    if (lower.contains('no matching') && lower.contains('host key')) {
      return 'The server and this device do not share a compatible key exchange algorithm.';
    }
    if (lower.contains('host key') || lower.contains('rejected')) {
      return 'The host key was rejected. The connection was closed to protect you.';
    }
    if (text.length > 240) return '${text.substring(0, 240)}…';
    return text;
  }

  // ---------------------------------------------------------------------------
  // Demo shell
  // ---------------------------------------------------------------------------

  final List<String> _demoHistory = <String>[];
  int _demoHistoryIndex = 0;
  String _demoBuffer = '';
  final bool _demoUnlocked = true;

  Map<String, List<String>> get _demoTree => DemoMachine.instance.dirs;

  String _demoCwd = '/home/demo';

  void _startDemo() {
    terminal.write('\x1b[2J\x1b[H');
    DemoMachine.instance.ensureTmux(shellName);
    terminal.write('\x1b[38;5;191m   .-"""-.\x1b[0m  \x1b[1mdemo@sshlink-demo\x1b[0m\r\n');
    terminal.write('\x1b[38;5;191m  /  _ _  \\\x1b[0m  ----------------\r\n');
    terminal.write('\x1b[38;5;191m |  (o|o)  |\x1b[0m  OS: SSHLink Demo Linux 1.0\r\n');
    terminal.write('\x1b[38;5;191m |   \\___/  |\x1b[0m  Host: Raspberry Pi 4 (demo)\r\n');
    terminal.write('\x1b[38;5;191m  \\_______/ \x1b[0m  Kernel: 6.8.0-sshlink\r\n');
    terminal.write('                 Uptime: 1 minute\r\n');
    terminal.write('                 Packages: 1767 (dpkg)\r\n');
    terminal.write('                 Shell: bash 5.2\r\n');
    terminal.write('                 Terminal: tmux 3.5a\r\n');
    terminal.write('                 CPU: BCM2711 (4) @ 1.50 GHz\r\n');
    terminal.write('                 Memory: 886 MiB / 3.71 GiB\r\n');
    terminal.write('                 Disk: 13 GiB / 57 GiB (23%)\r\n');
    terminal.write('                 Local IP: 192.168.1.42\r\n');
    terminal.write('                 Locale: en_GB.UTF-8\r\n\r\n');
    terminal.write('\x1b[40m  \x1b[41m  \x1b[42m  \x1b[43m  \x1b[44m  \x1b[45m  \x1b[46m  \x1b[47m  \x1b[0m\r\n\r\n');
    terminal.write('\x1b[38;5;245mThis is a local sandbox. No server required.\x1b[0m\r\n');
    terminal.write('\x1b[38;5;245mType \x1b[38;5;191mhelp\x1b[38;5;245m or try neofetch.\x1b[0m\r\n\r\n');
    _demoPrompt();
  }

  void _demoInput(String data) {
    if (!_demoUnlocked) return;
    for (var i = 0; i < data.length; i++) {
      final char = data[i];
      if (char == '\r' || char == '\n') {
        recorder.record('\n');
        terminal.write('\r\n');
        final command = _demoBuffer;
        _demoBuffer = '';
        _demoExecute(command);
        if (status == SessionStatus.connected) _demoPrompt();
      } else if (char == '\x7f' || char == '\b') {
        if (_demoBuffer.isNotEmpty) {
          _demoBuffer = _demoBuffer.substring(0, _demoBuffer.length - 1);
          terminal.write('\b \b');
        }
      } else if (char == '\x03') {
        terminal.write('^C\r\n');
        _demoBuffer = '';
        _demoPrompt();
      } else if (char == '\x1b') {
        // Basic arrow-key history support for the demo shell.
        if (i + 2 < data.length && data[i + 1] == '[') {
          final code = data[i + 2];
          if (code == 'A' && _demoHistory.isNotEmpty) {
            _demoHistoryIndex = (_demoHistoryIndex - 1).clamp(0, _demoHistory.length - 1);
            _replaceDemoLine(_demoHistory[_demoHistoryIndex]);
          } else if (code == 'B' && _demoHistory.isNotEmpty) {
            _demoHistoryIndex = (_demoHistoryIndex + 1).clamp(0, _demoHistory.length - 1);
            _replaceDemoLine(_demoHistory[_demoHistoryIndex]);
          }
          i += 2;
        }
      } else if (char.codeUnitAt(0) >= 32) {
        _demoBuffer += char;
        recorder.record(char);
        terminal.write(char);
      }
    }
  }

  void _replaceDemoLine(String text) {
    final display = _demoCwd == '/home/demo' ? '~' : _demoCwd.replaceFirst('/home/demo', '~');
    terminal.write('\r\x1b[2K\x1b[38;5;113mdemo@sshlink-demo\x1b[0m:\x1b[38;5;39m$display\x1b[0m\$ $text');
    _demoBuffer = text;
  }

  void _demoPrompt() {
    final display = _demoCwd == '/home/demo' ? '~' : _demoCwd.replaceFirst('/home/demo', '~');
    terminal.write('\x1b[38;5;113mdemo@sshlink-demo\x1b[0m:\x1b[38;5;39m$display\x1b[0m\$ ');
  }

  void _demoExecute(String raw) {
    final command = raw.trim();
    if (command.isEmpty) return;
    if (command != 'clear') {
      _demoHistory.add(command);
      _demoHistoryIndex = _demoHistory.length;
    }
    final parts = command.split(RegExp(r'\s+'));
    var name = parts.first;
    var args = parts.skip(1).toList();

    if (name == 'sudo') {
      _demoPrint('\x1b[38;5;245m[sudo] password for demo: ********\x1b[0m');
      if (args.isEmpty) return;
      name = args.first;
      args = args.skip(1).toList();
    }

    switch (name) {
      case 'help':
        _demoHelp();
      case 'neofetch':
        _demoNeofetch(fast: false);
      case 'fastfetch':
        _demoNeofetch(fast: true);
      case 'sudo':
        break;
      case 'ls':
        _demoList(args);
      case 'cd':
        _demoCd(args);
      case 'pwd':
        _demoPrint(_demoCwd);
      case 'tree':
        _demoTreePrint();
      case 'cat':
        _demoCat(args);
      case 'whoami':
        _demoPrint('demo');
      case 'hostname':
        _demoPrint('sshlink-demo');
      case 'date':
        _demoPrint(DateTime.now().toString().split('.').first);
      case 'uname':
        _demoPrint(args.contains('-a')
            ? 'Linux sshlink-demo 6.8.0-sshlink #1 SMP PREEMPT_DYNAMIC x86_64 GNU/Linux'
            : 'Linux');
      case 'uptime':
        _demoPrint(' 09:41:00 up 3 days, 4:20, 1 user, load average: 0.14, 0.12, 0.09');
      case 'df':
        _demoPrint('''
Filesystem      Size  Used Avail Use% Mounted on
/dev/vda1        80G   24G   52G  32% /
tmpfs           2.0G     0  2.0G   0% /dev/shm
/dev/vdb1       200G   71G  119G  38% /mnt/data''');
      case 'free':
        _demoPrint('''
               total        used        free      shared  buff/cache
Mem:           1024Mi       128Mi       640Mi       4.0Mi       256Mi
Swap:             0B          0B          0B''');
      case 'ps':
        _demoPrint('''
USER       PID %CPU %MEM    VSZ   RSS TTY      STAT START   TIME COMMAND
root         1  0.0  0.1  22556  9216 ?        Ss   08:00   0:01 /sbin/init
root       412  0.0  0.3  61240 18432 ?        Ss   08:00   0:00 sshd: demo [priv]
demo       498  0.1  0.2  19840 11264 pts/0    Ss   08:01   0:00 -bash
demo       612  0.0  0.1   9860  7168 pts/0    R+   09:41   0:00 ps''');
      case 'top':
      case 'htop':
        _demoPrint('''
top - 09:41:12 up 3 days,  4:20,  1 user,  load average: 0.14, 0.12, 0.09
Tasks:  42 total,   1 running,  41 sleeping,   0 stopped,   0 zombie
%Cpu(s):  2.3 us,  0.7 sy,  0.0 ni, 96.8 id,  0.2 wa
MiB Mem :   1024.0 total,    640.2 free,    128.4 used,    255.4 buff/cache

    PID USER      PR  NI    VIRT    RES  %CPU  %MEM     TIME+ COMMAND
    498 demo      20   0   19840  11264   0.3   1.1   0:00.12 bash
      1 root      20   0   22556   9216   0.0   0.9   0:01.04 systemd
    412 root      20   0   61240  18432   0.0   1.8   0:00.33 sshd
''');
      case 'ip':
      case 'ifconfig':
        _demoPrint('''
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500
    inet 192.168.1.42/24 brd 192.168.1.255 scope global eth0
    inet6 fe80::211:22ff:fe33:4455/64 scope link
3: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500
    inet 192.168.1.87/24 brd 192.168.1.255 scope global wlan0''');
      case 'ping':
        _demoPrint('''
PING 1.1.1.1 (1.1.1.1) 56(84) bytes of data.
64 bytes from 1.1.1.1: icmp_seq=1 ttl=57 time=11.4 ms
64 bytes from 1.1.1.1: icmp_seq=2 ttl=57 time=10.9 ms
64 bytes from 1.1.1.1: icmp_seq=3 ttl=57 time=11.1 ms
64 bytes from 1.1.1.1: icmp_seq=4 ttl=57 time=11.0 ms

--- 1.1.1.1 ping statistics ---
4 packets transmitted, 4 received, 0% packet loss''');
      case 'curl':
        _demoPrint('HTTP/2 200\r\ncontent-type: text/html; charset=utf-8\r\nserver: GitHub.com\r\nx-demo: true');
      case 'docker':
        if (args.isEmpty || args.first == 'ps') {
          _demoPrint('''
CONTAINER ID   IMAGE            STATUS         PORTS                  NAMES
8f2c1a9d4b77   nginx:alpine     Up 3 days      0.0.0.0:80->80/tcp     web
c41e77aa9021   postgres:16      Up 3 days      5432/tcp               db''');
        } else if (args.first == 'images') {
          _demoPrint('REPOSITORY   TAG       IMAGE ID       SIZE\nnginx        alpine    9bea9f1c1c2d   43MB\npostgres     16        7a3f2e1d0c9b   432MB');
        } else {
          _demoPrint('docker: demo supports ps and images');
        }
      case 'git':
        if (args.isEmpty || args.first == 'status') {
          _demoPrint("On branch main\nYour branch is up to date with 'origin/main'.\n\nnothing to commit, working tree clean");
        } else if (args.first == 'log') {
          _demoPrint('''
commit 8f2c1a9 (HEAD -> main, origin/main)
Author: Demo <demo@sshlink>
Date:   Mon Dec 1 09:12:00 2026 +0100

    feat: demo session

commit 41c77aa
    fix: reconnect
''');
        } else if (args.first == 'branch') {
          _demoPrint('* main\n  feature/demo');
        } else {
          _demoPrint("git: '${args.first}' simulated in the demo");
        }
      case 'systemctl':
        if (args.isEmpty || args.first == 'status') {
          _demoPrint('● sshlink-demo.service - SSHLink demo\n     Loaded: loaded\n     Active: active (running) since Mon 09:00\n   Main PID: 1 (init)');
        } else if (args.first == '--failed') {
          _demoPrint('0 loaded units listed.');
        } else {
          _demoPrint('systemctl: simulated in the demo');
        }
      case 'tmux':
        if (args.isEmpty || args.first == 'ls') {
          _demoPrint('sshlink: 2 windows (created Mon 09:00) [180x50] (attached)');
        } else if (args.first == 'new') {
          _demoPrint('[demo] created a new tmux session');
        } else {
          _demoPrint('tmux: simulated in the demo');
        }
      case 'apt':
        if (args.isEmpty || args.first == 'update') {
          _demoPrint('''
Hit:1 http://deb.debian.org/debian trixie InRelease
Get:2 http://security.debian.org trixie-security InRelease [48.0 kB]
Fetched 48.0 kB in 1s (48.0 kB/s)
Reading package lists... Done
All packages are up to date.''');
        } else if (args.first == 'install') {
          final package = args.length > 1 ? args[1] : 'tmux';
          _demoPrint('Reading package lists... Done\nBuilding dependency tree... Done\nThe following NEW packages will be installed:\n  $package\n0 upgraded, 1 newly installed, 0 to remove.\nSetting up $package ... done.');
        } else {
          _demoPrint('apt: demo supports update and install');
        }
      case 'npm':
      case 'pip':
      case 'pip3':
        _demoPrint('Collecting packages...\nInstalling...\nSuccessfully installed. (demo)');
      case 'mkdir':
        if (args.isEmpty) {
          _demoPrint('usage: mkdir <name>');
        } else {
          DemoMachine.instance.mkdir(_demoAbs(args.first));
        }
      case 'touch':
        if (args.isEmpty) {
          _demoPrint('usage: touch <name>');
        } else {
          DemoMachine.instance.writeText(_demoAbs(args.first), '');
        }
      case 'rm':
        if (args.isEmpty) {
          _demoPrint('usage: rm <name>');
        } else {
          DemoMachine.instance.remove(_demoAbs(args.first));
        }
      case 'history':
        if (_demoHistory.isEmpty) {
          _demoPrint('(no history)');
        } else {
          for (var i = 0; i < _demoHistory.length; i++) {
            _demoPrint('${(i + 1).toString().padLeft(4)}  ${_demoHistory[i]}');
          }
        }
      case 'clear':
        terminal.write('\x1b[2J\x1b[H');
      case 'exit':
        terminal.write('\x1b[38;5;245mDemo session closed. Reopen it from Sessions.\x1b[0m\r\n');
        status = SessionStatus.disconnected;
        disconnectedAt = DateTime.now();
        _notify();
      default:
        if (command.startsWith('ssh ')) {
          _demoPrint('The demo cannot open real SSH connections. Add a host from the Hosts tab.');
        } else if (command.startsWith('echo ')) {
          _demoPrint(command.substring(5));
        } else {
          _demoPrint("\x1b[38;5;245msh: $name: command not found. Try 'help'.\x1b[0m");
        }
    }
  }

  void _demoHelp() {
    const entries = <(String, String)>[
      ('help', 'this list'),
      ('neofetch / fastfetch', 'system info'),
      ('ls [-la]', 'list files'),
      ('cd <dir>', 'change dir'),
      ('pwd', 'current dir'),
      ('tree', 'directory tree'),
      ('cat <file>', 'show file'),
      ('mkdir / touch', 'create'),
      ('rm', 'delete'),
      ('whoami / hostname', 'identity'),
      ('date / uptime', 'time'),
      ('uname -a', 'kernel'),
      ('df -h / free -h', 'disk / memory'),
      ('ps / top', 'processes'),
      ('ip addr / ping', 'network'),
      ('curl / docker / git', 'tools'),
      ('systemctl / tmux', 'services / sessions'),
      ('apt', 'packages'),
      ('sudo <cmd>', 'run as root'),
      ('history / clear', 'history / screen'),
      ('exit', 'close the demo'),
    ];
    final width = terminal.viewWidth <= 0 ? 80 : terminal.viewWidth;
    final columns = width >= 64 ? 2 : 1;
    final columnWidth = entries
            .map((entry) => entry.$1.length + 2 + entry.$2.length)
            .reduce((a, b) => a > b ? a : b) +
        3;
    final rows = (entries.length / columns).ceil();
    final buffer = StringBuffer('SSHLink demo shell\n------------------\n');
    for (var row = 0; row < rows; row++) {
      final line = StringBuffer();
      for (var col = 0; col < columns; col++) {
        final index = col * rows + row;
        if (index >= entries.length) break;
        final (command, description) = entries[index];
        final text = '$command  $description';
        line.write(col == columns - 1 ? text : text.padRight(columnWidth));
      }
      buffer.writeln(line.toString().trimRight());
    }
    _demoPrint(buffer.toString());
  }

  void _demoList(List<String> args) {
    final entries = [...?_demoTree[_demoCwd]]..sort();
    final detailed = args.any((arg) => arg.contains('l'));
    final all = args.any((arg) => arg.contains('a'));
    if (detailed) {
      _demoPrint('total ${entries.length * 4}');
      if (all) {
        _demoPrint('drwxr-xr-x 2 demo demo   4096 Dec  1 09:12 .');
        _demoPrint('drwxr-xr-x 3 root root   4096 Dec  1 08:00 ..');
      }
      for (final entry in entries) {
        final dir = _demoTree.containsKey(_demoAbs(entry));
        final size = dir ? 4096 : DemoMachine.instance.sizeOf(_demoAbs(entry));
        final isScript = entry.endsWith('.sh');
        final perms = dir
            ? 'drwxr-xr-x'
            : isScript
                ? '-rwxr-xr-x'
                : '-rw-r--r--';
        _demoPrint('$perms 2 demo demo ${size.toString().padLeft(6)} Dec  1 09:12 ${_demoColorName(entry, dir)}');
      }
    } else {
      for (final entry in entries) {
        _demoPrint(_demoColorName(entry, _demoTree.containsKey(_demoAbs(entry))));
      }
    }
  }

  String _demoColorName(String entry, bool dir) {
    if (dir) return '\x1b[38;5;39m$entry\x1b[0m';
    if (entry.endsWith('.sh')) return '\x1b[38;5;113m$entry\x1b[0m';
    if (entry.endsWith('.tar.gz') || entry.endsWith('.tgz') || entry.endsWith('.deb')) {
      return '\x1b[38;5;203m$entry\x1b[0m';
    }
    return entry;
  }

  void _demoCd(List<String> args) {
    if (args.isEmpty || args.first == '~') {
      _demoCwd = '/home/demo';
      return;
    }
    if (args.first == '-') {
      _demoCwd = '/home/demo';
      return;
    }
    final target = args.first == '..'
        ? (_demoCwd == '/' ? '/' : _demoCwd.substring(0, _demoCwd.lastIndexOf('/')).isEmpty
            ? '/'
            : _demoCwd.substring(0, _demoCwd.lastIndexOf('/')))
        : _demoAbs(args.first);
    if (_demoTree.containsKey(target)) {
      _demoCwd = target;
    } else {
      _demoPrint('cd: ${args.first}: No such directory');
    }
  }

  String _demoAbs(String path) {
    if (path.startsWith('/')) return path;
    if (path == '.') return _demoCwd;
    return '${_demoCwd == '/' ? '' : _demoCwd}/$path';
  }

  void _demoCat(List<String> args) {
    if (args.isEmpty) {
      _demoPrint('usage: cat <file>');
      return;
    }
    final path = _demoAbs(args.first);
    final text = DemoMachine.instance.readText(path) ??
        (args.first == '/etc/os-release' ? DemoMachine.instance.readText('/etc/os-release') : null);
    if (text == null) {
      _demoPrint('cat: ${args.first}: No such file or directory');
      return;
    }
    _demoPrint(text);
  }

  void _demoTreePrint() {
    _demoPrint(_demoCwd);
    final entries = _demoTree[_demoCwd] ?? const <String>[];
    for (var i = 0; i < entries.length; i++) {
      final last = i == entries.length - 1;
      final entry = entries[i];
      final dir = _demoTree.containsKey(_demoAbs(entry));
      _demoPrint('${last ? '└──' : '├──'} ${dir ? '\x1b[38;5;39m$entry\x1b[0m' : entry}');
      if (dir) {
        final children = _demoTree[_demoAbs(entry)] ?? const <String>[];
        for (var j = 0; j < children.length; j++) {
          _demoPrint('${last ? '    ' : '│   '}${j == children.length - 1 ? '└──' : '├──'} ${children[j]}');
        }
      }
    }
  }

  void _demoNeofetch({required bool fast}) {
    _demoPrint('''
\x1b[38;5;191m      .--.      \x1b[0m  \x1b[1mdemo@sshlink\x1b[0m
\x1b[38;5;191m     |o_o |     \x1b[0m  ────────────────────────
\x1b[38;5;191m     |:_/ |     \x1b[0m  OS: SSHLink Demo Linux 1.0
\x1b[38;5;191m    //   \\ \\    \x1b[0m  Host: Raspberry Pi 4 Model B (demo)
\x1b[38;5;191m   (|     | )   \x1b[0m  Kernel: 6.8.0-sshlink
\x1b[38;5;191m  /'\\_   _/`\\  \x1b[0m  Uptime: 3 days, 4 hours
\x1b[38;5;191m  \\___)=(___/  \x1b[0m  Shell: sshlink-sh 1.0
                        Terminal: xterm-256color
                        CPU: BCM2711 (4) @ 1.50 GHz
                        Memory: 816 MiB / 3.71 GiB
                        Disk (/): 13 GiB / 57 GiB
                        ${fast ? 'Fastfetch' : 'Neofetch'} · no network required''');
  }
  void _demoPrint(String text) {
    final normalized = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n', '\r\n');
    recorder.record('$normalized\r\n');
    terminal.write('$normalized\r\n');
  }
}
