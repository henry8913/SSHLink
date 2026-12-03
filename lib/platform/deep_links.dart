import 'package:flutter/services.dart';

/// Deep links delivered by iOS (`sshlink://demo`, `sshlink://hosts`).
///
/// The native side (SceneDelegate + DeepLinkPlugin) forwards every link to the
/// `sshlink/deep_links` channel. On platforms without the bridge the methods
/// are safe no-ops.
class DeepLinks {
  const DeepLinks._();

  static const MethodChannel _channel = MethodChannel('sshlink/deep_links');

  /// Registers the listener and flushes a link captured before Flutter started.
  static Future<void> listen(void Function(Uri link) onLink) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'open') return null;
      final raw = (call.arguments as Map?)?.cast<Object?, Object?>();
      final link = _parse(raw?['url']);
      if (link != null) onLink(link);
      return null;
    });
    try {
      // Tells iOS the Dart handler is installed so queued links can be flushed.
      await _channel.invokeMethod<void>('ready');
    } on MissingPluginException {
      // Not iOS, or the native bridge is missing: deep links are unavailable.
    } on PlatformException {
      // Ignore and keep the app usable.
    }
  }

  /// Returns the URL that launched the app, if it was not delivered yet.
  static Future<Uri?> getInitialLink() async {
    try {
      return _parse(await _channel.invokeMethod<String>('getInitialLink'));
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Removes the handler; call from the owning widget's `dispose`.
  static void dispose() {
    _channel.setMethodCallHandler(null);
  }

  static Uri? _parse(Object? value) {
    if (value is! String || value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'sshlink') return null;
    return uri;
  }
}
