import 'dart:async';

import 'package:flutter/services.dart';

class NativeEditMenuResult {
  const NativeEditMenuResult({required this.action, this.text});

  final String action;
  final String? text;

  bool get dismissed => action == 'dismiss';
}

/// Shows the real iOS edit menu (Copy, Paste, Select All) at [position].
///
/// Returns null when the platform cannot show it, so the caller can fall back
/// to the in-app selection bar.
class NativeEditMenu {
  const NativeEditMenu._();

  static const _channel = MethodChannel('sshlink/native_edit_menu');

  static Future<NativeEditMenuResult?> show({
    required Offset position,
    required bool hasSelection,
    String? selectionText,
    VoidCallback? onShown,
  }) async {
    final completer = Completer<NativeEditMenuResult?>();
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'action') return null;
      final args = (call.arguments as Map?)?.cast<Object?, Object?>();
      final action = args?['action'] as String?;
      if (action != null && !completer.isCompleted) {
        completer.complete(NativeEditMenuResult(action: action, text: args?['text'] as String?));
      }
      return null;
    });
    try {
      final shown = await _channel.invokeMethod<bool>('show', {
        'x': position.dx,
        'y': position.dy,
        'hasSelection': hasSelection,
        'selectionText': selectionText ?? '',
      });
      if (shown != true) return null;
      onShown?.call();
      return await completer.future.timeout(const Duration(seconds: 45), onTimeout: () => null);
    } on MissingPluginException {
      return null;
    } finally {
      _channel.setMethodCallHandler(null);
    }
  }
}
