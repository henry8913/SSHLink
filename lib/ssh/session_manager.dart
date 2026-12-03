import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/app_state.dart';
import '../data/models/host.dart';
import '../data/models/open_window.dart';
import 'terminal_session.dart';

class SessionManager extends ChangeNotifier {
  SessionManager(this.state);

  final AppState state;
  final List<TerminalSession> _sessions = <TerminalSession>[];
  String? _activeId;

  List<TerminalSession> get sessions => List.unmodifiable(_sessions);
  String? get activeId => _activeId;
  TerminalSession? get active {
    if (_activeId == null) return null;
    for (final session in _sessions) {
      if (session.id == _activeId) return session;
    }
    return _sessions.isEmpty ? null : _sessions.last;
  }

  int get openCount => _sessions.length;
  int get connectedCount => _sessions.where((s) => s.isConnected).length;

  TerminalSession? byId(String? id) {
    if (id == null) return null;
    for (final session in _sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  TerminalSession? sessionForHost(String hostId) {
    for (final session in _sessions) {
      if (session.host.id == hostId) return session;
    }
    return null;
  }

  /// First free tmux session name for a host: sshlink, sshlink-2, sshlink-3…
  /// Reusing a free name also means a closed window can reattach to its still
  /// running tmux session instead of creating an orphan.
  String _reserveShell(String hostId) {
    final used = _sessions.where((session) => session.host.id == hostId).map((session) => session.shellName).toSet();
    var index = 1;
    while (true) {
      final name = index == 1 ? 'sshlink' : 'sshlink-$index';
      if (!used.contains(name)) return name;
      index++;
    }
  }

  Future<void> _persistTabs() async {
    final windows = <OpenWindow>[
      for (final session in _sessions)
        OpenWindow(
          windowId: session.windowId,
          hostId: session.host.id,
          shell: session.shellName,
          isDemo: session.isDemoSession,
          persistent: session.persistentSession,
        ),
    ];
    await state.setOpenSessionState(windows, byId(_activeId)?.windowId);
  }

  /// Saves the open tabs immediately, for example when iOS suspends the app.
  void persistTabs() {
    unawaited(_persistTabs());
  }

  Future<TerminalSession?> restoreOpenSessions() async {
    if (_sessions.isNotEmpty) return active;
    if (!state.settings.resumeSessions) return null;
    final windows = state.openWindows;
    if (windows.isEmpty) return null;
    for (final window in windows) {
      if (window.isDemo || window.hostId == 'demo') {
        openDemo(
          forceNew: true,
          windowId: window.windowId,
          shellName: window.shell,
          persistent: window.persistent,
        );
        continue;
      }
      final host = state.hostById(window.hostId);
      if (host != null) {
        await openHost(
          host,
          forceNew: true,
          windowId: window.windowId,
          shellName: window.shell,
          persistent: window.persistent,
        );
      }
    }
    final activeWindow = state.activeWindowId;
    if (activeWindow != null) {
      for (final session in _sessions) {
        if (session.windowId == activeWindow) {
          _activeId = session.id;
          break;
        }
      }
    }
    notifyListeners();
    _persistTabs();
    return active;
  }

  Future<void> reconnectOpenSessions() async {
    for (final session in List<TerminalSession>.from(_sessions)) {
      if (session.isDemoSession || session.isBusy) continue;
      // Only rebuild sessions whose socket actually dropped. Reconnecting a
      // healthy session would kill whatever is running in it (and without
      // tmux the process cannot be recovered).
      if (session.canReconnect) unawaited(session.forceReconnect());
    }
  }

  Future<TerminalSession> openHost(
    Host host, {
    bool demo = false,
    bool reuseConnected = true,
    bool forceNew = false,
    String? windowId,
    String? shellName,
    bool persistent = false,
  }) async {
    if (!forceNew && reuseConnected && !demo) {
      final existing = sessionForHost(host.id);
      if (existing != null) {
        _activeId = existing.id;
        if (!existing.isConnected && !existing.isBusy) {
          unawaited(existing.connect());
        }
        notifyListeners();
        _persistTabs();
        return existing;
      }
    }
    final session = TerminalSession(
      host: host,
      state: state,
      settings: state.settings,
      isDemo: demo,
      shellName: shellName ?? _reserveShell(host.id),
      windowId: windowId,
      persistentSession: persistent,
      onChanged: notifyListeners,
    );
    _sessions.add(session);
    _activeId = session.id;
    notifyListeners();
    if (!demo) {
      unawaited(session.connect());
    }
    _persistTabs();
    return session;
  }

  static final Host demoHost = Host(
    id: 'demo',
    label: 'Demo sandbox',
    address: 'demo.sshlink.local',
    port: 22,
    username: 'demo',
    iconKey: 'terminal',
    colorIndex: 1,
    createdAt: DateTime(2026),
  );

  /// Opens the demo tab. Without [forceNew] an existing demo window is
  /// reactivated, exactly like tapping a real host. With [forceNew] a second
  /// independent demo window is created, backed by its own tmux session.
  TerminalSession openDemo({
    bool forceNew = false,
    String? windowId,
    String? shellName,
    bool persistent = false,
  }) {
    if (!forceNew) {
      for (final session in _sessions) {
        if (session.isDemoSession) {
          _activeId = session.id;
          if (!session.isConnected && !session.isBusy) {
            unawaited(session.connect());
          }
          notifyListeners();
          _persistTabs();
          return session;
        }
      }
    }
    final session = TerminalSession(
      host: demoHost,
      state: state,
      settings: state.settings,
      isDemo: true,
      shellName: shellName ?? _reserveShell(demoHost.id),
      windowId: windowId,
      persistentSession: persistent,
      onChanged: notifyListeners,
    );
    _sessions.add(session);
    _activeId = session.id;
    notifyListeners();
    _persistTabs();
    return session;
  }

  /// Opens (or reuses) a host and waits until it is connected. Used by Pro
  /// tools that need a command channel but not necessarily a visible terminal.
  Future<TerminalSession> ensureConnected(Host host) async {
    final session = await openHost(host);
    if (!session.isConnected) {
      final deadline = DateTime.now().add(const Duration(seconds: 75));
      while (session.isBusy && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      if (!session.isConnected && !session.isBusy) {
        await session.connect();
      }
    }
    if (!session.isConnected) {
      throw StateError(session.errorMessage ?? 'Could not connect to ${host.displayName}.');
    }
    return session;
  }

  void activate(String id) {
    if (byId(id) == null) return;
    _activeId = id;
    notifyListeners();
    _persistTabs();
  }

  Future<void> close(String id) async {
    final index = _sessions.indexWhere((s) => s.id == id);
    if (index == -1) return;
    final session = _sessions.removeAt(index);
    if (_activeId == id) {
      _activeId = _sessions.isEmpty ? null : _sessions[(index - 1).clamp(0, _sessions.length - 1)].id;
    }
    notifyListeners();
    _persistTabs();
    await session.disconnect();
    session.dispose();
    notifyListeners();
    _persistTabs();
  }

  Future<void> closeAll() async {
    final all = List<TerminalSession>.from(_sessions);
    _sessions.clear();
    _activeId = null;
    notifyListeners();
    _persistTabs();
    for (final session in all) {
      await session.disconnect();
      session.dispose();
    }
    notifyListeners();
  }

  Future<void> reconnect(String id) async {
    final session = byId(id);
    if (session == null) return;
    await session.connect(promptForPassword: true);
  }

  @override
  void dispose() {
    for (final session in _sessions) {
      session.dispose();
    }
    super.dispose();
  }
}
