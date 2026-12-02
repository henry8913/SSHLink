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
        _show();
      case AppLifecycleState.resumed:
        NotificationService.clearSession();
      case AppLifecycleState.detached:
        NotificationService.clearSession();
      case AppLifecycleState.inactive:
        break;
    }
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
