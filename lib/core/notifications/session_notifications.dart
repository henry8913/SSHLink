import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../ssh/session_manager.dart';
import '../../platform/live_activity.dart';
import 'notification_service.dart';

/// Posts a local "session active" notification when the app goes to the
/// background with at least one connected SSH session, and clears it on return.
class SessionNotifications extends StatefulWidget {
  const SessionNotifications({super.key, required this.child});
  final Widget child;

  @override
  State<SessionNotifications> createState() => _SessionNotificationsState();
}

class _SessionNotificationsState extends State<SessionNotifications> with WidgetsBindingObserver {
  bool _notifiedForBackground = false;
  bool _notifying = false;
  int? _postedId;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _backgroundedAt ??= DateTime.now();
        if (mounted) context.read<SessionManager>().persistTabs();
        _notifyOnce();
      case AppLifecycleState.resumed:
        _notifiedForBackground = false;
        final since = _backgroundedAt;
        _backgroundedAt = null;
        final id = _postedId;
        _postedId = null;
        if (id != null) {
          unawaited(NotificationService.cancelSession(id));
        }
        unawaited(LiveActivity.endAll());
        if (since != null && DateTime.now().difference(since).inSeconds >= 2) {
          _reconnect();
        }
      case AppLifecycleState.detached:
        _notifiedForBackground = false;
        final id = _postedId;
        _postedId = null;
        if (id != null) {
          unawaited(NotificationService.cancelSession(id));
        }
        unawaited(LiveActivity.endAll());
        unawaited(LiveActivity.endAll());
      case AppLifecycleState.inactive:
        break;
    }
  }

  Future<void> _notifyOnce() async {
    if (!mounted || _notifiedForBackground || _notifying) return;
    _notifying = true;
    final id = await _show();
    _notifying = false;
    if (id != null) {
      _notifiedForBackground = true;
      _postedId = id;
    }
  }

  void _reconnect() {
    final settings = context.read<AppState>().settings;
    if (!settings.resumeSessions) return;
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      unawaited(context.read<SessionManager>().reconnectOpenSessions());
    });
  }

  Future<int?> _show() async {
    if (!mounted) return null;
    final settings = context.read<AppState>().settings;
    final sessions = context.read<SessionManager>().sessions.where((session) => session.isConnected).toList();
    final hosts = sessions.map((session) => session.host.displayName).toSet().toList();
    if (hosts.isEmpty) return null;
    if (settings.proActive) {
      final started = sessions
          .map((session) => session.connectedAt)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (earliest, value) => earliest == null || value.isBefore(earliest) ? value : earliest);
      unawaited(LiveActivity.start(
        title: hosts.length == 1 ? hosts.first : '${hosts.first} +${hosts.length - 1}',
        detail: sessions.length == 1 ? 'SSH session active' : '${sessions.length} sessions active',
        connectedAt: started,
        sessionCount: sessions.length,
      ));
    }
    if (!settings.sessionNotifications) return null;
    return NotificationService.showSessionActive(hosts);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
