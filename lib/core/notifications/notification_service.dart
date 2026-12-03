import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  const NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static int _sessionId = 1201;

  static Future<void> init() async {
    if (_initialized) return;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  /// Whether the system currently allows SSHLink to post notifications.
  static Future<bool> notificationsEnabled() async {
    await init();
    if (!_initialized) return false;
    try {
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await android?.areNotificationsEnabled() ?? false;
      }
      if (Platform.isIOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        return (await ios?.checkPermissions())?.isEnabled ?? false;
      }
      if (Platform.isMacOS) {
        final macos = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
        return (await macos?.checkPermissions())?.isEnabled ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermissions() async {
    await init();
    if (!_initialized) return false;
    try {
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        final result = await android?.requestNotificationsPermission();
        return result ?? true;
      }
      if (Platform.isIOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        final result = await ios?.requestPermissions(alert: true, badge: false, sound: false);
        return result ?? false;
      }
      if (Platform.isMacOS) {
        final macos = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
        final result = await macos?.requestPermissions(alert: true, badge: false, sound: false);
        return result ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showSessionActive(List<String> hosts) async {
    await init();
    if (!_initialized) return;
    final label = hosts.isEmpty
        ? 'SSH session active'
        : hosts.length == 1
            ? 'Connected to ${hosts.first}'
            : 'Connected to ${hosts.length} hosts: ${hosts.take(3).join(', ')}${hosts.length > 3 ? '…' : ''}';
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'ssh_sessions_v2',
        'SSH sessions',
        channelDescription: 'Shown while an SSH session is open',
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.public,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        showWhen: false,
        playSound: false,
        enableVibration: false,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: false,
        presentBanner: true,
        presentList: true,
        interruptionLevel: InterruptionLevel.active,
        threadIdentifier: 'ssh_sessions',
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: false,
        interruptionLevel: InterruptionLevel.active,
        threadIdentifier: 'ssh_sessions',
      ),
    );
    await _plugin.show(
      id: ++_sessionId,
      title: 'SSHLink session open',
      body: label,
      notificationDetails: details,
    );
  }

  static Future<bool> showTest() async {
    await init();
    if (!_initialized) return false;
    try {
      await _plugin.show(
        id: 1299,
        title: 'SSHLink notifications work',
        body: 'This is a local test notification.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'ssh_test',
            'SSHLink tests',
            channelDescription: 'Test notifications',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
          macOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearSession() async {
    await init();
    if (!_initialized) return;
    // A fresh id is used for every background event so iOS alerts again
    // instead of silently replacing an old notification.
    await _plugin.cancelAll();
  }
}
