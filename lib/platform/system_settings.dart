import 'package:flutter/services.dart';

class SystemSettings {
  const SystemSettings._();

  static const _channel = MethodChannel('sshlink/system');

  static Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
