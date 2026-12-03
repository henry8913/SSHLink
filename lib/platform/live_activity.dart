import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Dart side of the iOS Live Activity bridge (`sshlink/live_activity`).
///
/// Every method returns `false` when the platform cannot show Live Activities
/// (Android, iOS < 16.2, feature disabled in Settings) so callers can simply
/// ignore the result.
class LiveActivity {
  const LiveActivity._();

  static const MethodChannel _channel = MethodChannel('sshlink/live_activity');

  static bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Whether the user allows Live Activities for SSHLink.
  static Future<bool> isSupported() => _invoke('isSupported');

  /// Starts (or refreshes) the workspace Live Activity.
  static Future<bool> start({
    required String title,
    String detail = '',
    DateTime? connectedAt,
    int sessionCount = 0,
  }) {
    return _invoke('start', {
      'title': title,
      'detail': detail,
      'connectedAt': (connectedAt ?? DateTime.now()).millisecondsSinceEpoch,
      'sessionCount': sessionCount,
    });
  }

  /// Updates the existing Live Activity with a new state.
  static Future<bool> update({
    required String title,
    String detail = '',
    DateTime? connectedAt,
    int sessionCount = 0,
  }) {
    return _invoke('update', {
      'title': title,
      'detail': detail,
      'connectedAt': (connectedAt ?? DateTime.now()).millisecondsSinceEpoch,
      'sessionCount': sessionCount,
    });
  }

  /// Ends the Live Activity, or only [id] when provided.
  static Future<bool> end({String? id}) {
    return _invoke('end', {
      if (id != null && id.isNotEmpty) 'id': id,
    });
  }

  /// Ends every SSHLink Live Activity.
  static Future<bool> endAll() => _invoke('endAll');

  static Future<bool> _invoke(String method, [Map<String, Object?>? args]) async {
    if (!_isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
