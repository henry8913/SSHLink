import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  const NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static int _sessionId = (DateTime.now().millisecondsSinceEpoch ~/ 1000) & 0x3FFFFFFF;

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

  static Future<int?> showSessionActive(List<String> hosts) async {
    await init();
    if (!_initialized) return null;
    if (!await notificationsEnabled()) return null;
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
    final id = ++_sessionId;
    await _plugin.show(
      id: id,
      title: 'SSHLink session open',
      body: label,
      notificationDetails: details,
    );
    return id;
  }

  static Future<void> cancelSession(int id) async {
    await init();
    if (!_initialized) return;
    await _plugin.cancel(id: id);
  }

  /// Opens the system notification settings for SSHLink when possible.
  static Future<bool> openSettings() async {
    await init();
    if (!_initialized) return false;
    try {
      if (Platform.isIOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        return await ios?.openAppNotificationSettings() ?? false;
      }
      if (Platform.isMacOS) {
        final macos = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
        return await macos?.openAppNotificationSettings() ?? false;
      }
    } catch (_) {
      // Fall through to the caller's fallback.
    }
    return false;
  }

  static Future<bool> showTest() async {
    await init();
    if (!_initialized) return false;
    if (!await notificationsEnabled()) return false;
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


}
