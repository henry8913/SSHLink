import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../ssh/session_manager.dart';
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
  DateTime? _backgroundedAt;
  Timer? _backgroundTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _backgroundTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _backgroundedAt ??= DateTime.now();
        _notifyOnce();
      case AppLifecycleState.resumed:
        _backgroundTimer?.cancel();
        _notifiedForBackground = false;
        final since = _backgroundedAt;
        _backgroundedAt = null;
        NotificationService.clearSession();
        if (since != null && DateTime.now().difference(since).inSeconds >= 2) {
          _reconnect();
        }
      case AppLifecycleState.detached:
        _backgroundTimer?.cancel();
        _notifiedForBackground = false;
        NotificationService.clearSession();
      case AppLifecycleState.inactive:
        // iOS can suspend the process right after `paused`, so post while the
        // app is still running. A short delay ignores quick Control Center or
        // notification-shade visits that never actually leave the app.
        _backgroundedAt ??= DateTime.now();
        _backgroundTimer?.cancel();
        _backgroundTimer = Timer(const Duration(milliseconds: 700), _notifyOnce);
    }
  }

  void _notifyOnce() {
    if (!mounted || _notifiedForBackground) return;
    _notifiedForBackground = true;
    _show();
  }

  void _reconnect() {
    final settings = context.read<AppState>().settings;
    if (!settings.resumeSessions) return;
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      unawaited(context.read<SessionManager>().reconnectOpenSessions());
    });
  }

  Future<void> _show() async {
    if (!mounted) return;
    final settings = context.read<AppState>().settings;
    if (!settings.sessionNotifications) return;
    final hosts = context
        .read<SessionManager>()
        .sessions
        .where((session) => session.isConnected && !session.isDemoSession)
        .map((session) => session.host.displayName)
        .toList();
    if (hosts.isEmpty) {
      await NotificationService.clearSession();
      return;
    }
    await NotificationService.showSessionActive(hosts);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
