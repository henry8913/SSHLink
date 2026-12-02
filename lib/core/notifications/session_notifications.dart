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
        if (_notifiedForBackground) return;
        _notifiedForBackground = true;
        _show();
      case AppLifecycleState.resumed:
        _notifiedForBackground = false;
        NotificationService.clearSession();
        _reconnect();
      case AppLifecycleState.detached:
        _notifiedForBackground = false;
        NotificationService.clearSession();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _reconnect() {
    final settings = context.read<AppState>().settings;
    if (!settings.autoReconnect) return;
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      final manager = context.read<SessionManager>();
      for (final session in manager.sessions) {
        if (session.canReconnect) {
          unawaited(manager.reconnect(session.id));
        }
      }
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
