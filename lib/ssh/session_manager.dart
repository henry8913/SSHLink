import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/app_state.dart';
import '../data/models/host.dart';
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
      if (session.host.id == hostId && session.isConnected) return session;
    }
    return null;
  }

  Future<void> _persistTabs() async {
    final ids = <String>[];
    for (final session in _sessions) {
      if (!ids.contains(session.host.id)) ids.add(session.host.id);
    }
    final active = byId(_activeId);
    final activeHost = active?.host.id;
    await state.setOpenSessionState(ids, activeHost);
  }

  /// Saves the open tabs immediately, for example when iOS suspends the app.
  void persistTabs() {
    unawaited(_persistTabs());
  }

  Future<TerminalSession?> restoreOpenSessions() async {
    if (_sessions.isNotEmpty) return active;
    if (!state.settings.resumeSessions) return null;
    final ids = state.openHostIds;
    if (ids.isEmpty) return null;
    for (final id in ids) {
      if (id == 'demo') {
        openDemo();
        continue;
      }
      final host = state.hostById(id);
      if (host != null) await openHost(host);
    }
    final activeHost = state.activeHostId;
    if (activeHost != null) {
      for (final session in _sessions) {
        if (session.host.id == activeHost) {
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

  Future<TerminalSession> openHost(Host host, {bool demo = false, bool reuseConnected = true, bool forceNew = false}) async {
    if (!forceNew && reuseConnected && !demo) {
      final existing = sessionForHost(host.id);
      if (existing != null) {
        _activeId = existing.id;
        notifyListeners();
        return existing;
      }
    }
    final session = TerminalSession(
      host: host,
      state: state,
      settings: state.settings,
      isDemo: demo,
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

  TerminalSession openDemo() {
    TerminalSession? existing;
    for (final session in List<TerminalSession>.from(_sessions)) {
      if (!session.isDemoSession) continue;
      if (existing == null && session.isConnected) {
        existing = session;
      } else {
        _sessions.remove(session);
        session.dispose();
      }
    }
    if (existing != null) {
      _activeId = existing.id;
      notifyListeners();
      return existing;
    }
    final demoHost = Host(
      id: 'demo',
      label: 'Demo sandbox',
      address: 'demo.sshlink.local',
      port: 22,
      username: 'demo',
      iconKey: 'terminal',
      colorIndex: 1,
      createdAt: DateTime.now(),
    );
    final session = TerminalSession(
      host: demoHost,
      state: state,
      settings: state.settings,
      isDemo: true,
      onChanged: notifyListeners,
    );
    _sessions.add(session);
    _activeId = session.id;
    notifyListeners();
    _persistTabs();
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
