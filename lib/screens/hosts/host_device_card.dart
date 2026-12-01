import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/models/host.dart';

/// Compact card that shows the effective SSH identity of a host:
/// detected username, hostname, local IP and public IP (when available).
class HostDeviceCard extends StatelessWidget {
  const HostDeviceCard({
    super.key,
    required this.host,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
  });

  final Host host;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  String get _user {
    if (host.detectedUsername.isNotEmpty) return host.detectedUsername;
    if (host.username.trim().isNotEmpty) return host.username.trim();
    return 'root';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = <(String, String)>[
      ('User', _user),
      if (host.detectedHostname.isNotEmpty) ('Hostname', host.detectedHostname),
      if (host.detectedLocalIp.isNotEmpty) ('Local IP', host.detectedLocalIp),
      if (host.detectedPublicIp.isNotEmpty) ('Public IP', host.detectedPublicIp),
      ('Address', '${host.address}:${host.port}'),
    ];

    return AppCard(
      padding: padding,
      radius: 14,
      shadow: false,
      border: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HostAvatar(iconKey: host.iconKey, colorIndex: host.colorIndex, size: 34, radius: 9),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      host.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5),
                    ),
                    Text(
                      host.bestConnectionLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10, color: c.secondaryText),
                    ),
                  ],
                ),
              ),
              if (host.hasDetectedInfo)
                Icon(Icons.verified_rounded, size: 16, color: c.success)
              else
                Text('not detected', style: TextStyle(fontFamily: 'Manrope', fontSize: 9, color: c.tertiaryText)),
            ],
          ),
          const SizedBox(height: 9),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 66,
                    child: Text(
                      row.$1,
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 10, color: c.tertiaryText),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      row.$2,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, color: c.primaryText),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
