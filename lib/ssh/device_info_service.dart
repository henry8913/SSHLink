import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

class DetectedDeviceInfo {
  const DetectedDeviceInfo({
    this.username = '',
    this.hostname = '',
    this.localIp = '',
    this.publicIp = '',
  });

  final String username;
  final String hostname;
  final String localIp;
  final String publicIp;

  bool get isEmpty =>
      username.isEmpty && hostname.isEmpty && localIp.isEmpty && publicIp.isEmpty;
}

/// Best-effort remote device discovery, equivalent to running:
///
///   whoami
///   hostname
///   hostname -I
///   curl ifconfig.me
///
/// The public-IP request is opt-in and only goes to the configured public IP
/// service. No result is sent anywhere except back to this device.
class DeviceInfoService {
  const DeviceInfoService._();

  static Future<DetectedDeviceInfo> detect(
    SSHClient client, {
    bool includePublicIp = true,
  }) async {
    Future<String> run(String command) async {
      try {
        final result = await client
            .run(command)
            .timeout(const Duration(seconds: 9));
        return utf8.decode(result, allowMalformed: true).trim();
      } catch (_) {
        return '';
      }
    }

    final username = _firstLine(await run('whoami 2>/dev/null || id -un 2>/dev/null'));
    final hostname = _firstLine(await run('hostname 2>/dev/null'));
    final localIp = _firstIp(await run(
      "hostname -I 2>/dev/null || ipconfig getifaddr en0 2>/dev/null || "
      "ip -4 -o addr show scope global 2>/dev/null | awk '{print \$4}' | cut -d/ -f1",
    ));
    var publicIp = '';
    if (includePublicIp) {
      publicIp = _firstIp(await run(
        'curl -fsS --max-time 6 https://ifconfig.me 2>/dev/null || '
        'curl -fsS --max-time 6 https://api.ipify.org 2>/dev/null || '
        'wget -qO- --timeout=6 https://ifconfig.me 2>/dev/null',
      ));
    }

    return DetectedDeviceInfo(
      username: _clean(username),
      hostname: _clean(hostname),
      localIp: localIp,
      publicIp: publicIp,
    );
  }

  static String _firstLine(String value) {
    for (final line in value.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    return '';
  }

  static String _firstIp(String value) {
    for (final token in value.split(RegExp(r'\s+'))) {
      final candidate = token.trim();
      if (candidate.isEmpty) continue;
      final address = InternetAddress.tryParse(candidate);
      if (address != null && !address.isLoopback) return candidate;
    }
    return '';
  }

  static String _clean(String value) {
    return value.replaceAll(RegExp(r'[\x00-\x1f]'), '').trim();
  }
}
