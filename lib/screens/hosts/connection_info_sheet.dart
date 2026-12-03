import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/host.dart';

Future<void> showConnectionInfo(BuildContext context, Host host) {
  return showAppSheet<void>(
    context,
    builder: (_) => _ConnectionInfoSheet(host: host),
  );
}

class _ConnectionInfoSheet extends StatelessWidget {
  const _ConnectionInfoSheet({required this.host});

  final Host host;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final key = app.keyById(host.keyId);
    final user = host.detectedUsername.isNotEmpty
        ? host.detectedUsername
        : (host.username.trim().isEmpty ? 'root' : host.username.trim());
    final commandHost = host.detectedPublicIp.isNotEmpty ? host.detectedPublicIp : host.address;
    final jump = app.hostById(host.jumpHostId);
    final jumpPart = jump == null
        ? ''
        : ' -J ${jump.username.isEmpty ? 'root' : jump.username}@${jump.address}:${jump.port}';
    final sshCommand = 'ssh$jumpPart -p ${host.port} $user@$commandHost';
    final authorizedKey = key?.publicKey ?? '';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Connection info',
          subtitle: host.displayName,
          onClose: () => Navigator.pop(context),
        ),
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: SelectionArea(
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SERVER', style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText)),
                      const SizedBox(height: 4),
                      Text(
                        '$user@${host.address}',
                        style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 14, fontWeight: FontWeight.w600, color: c.primaryText),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Port ${host.port}  ·  ${host.authType == HostAuthType.key ? 'SSH key' : 'Password'}',
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText),
                      ),
                      if (jump != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Via ${jump.displayName} · ${jump.connectionLine}',
                          style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.brand),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (host.hasDetectedInfo) ...[
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('DETECTED DEVICE', style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText)),
                            const Spacer(),
                            Icon(Icons.check_circle_rounded, size: 14, color: c.success),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (host.detectedUsername.isNotEmpty) _DetectedRow(label: 'User', value: host.detectedUsername),
                        if (host.detectedHostname.isNotEmpty) _DetectedRow(label: 'Hostname', value: host.detectedHostname),
                        if (host.detectedLocalIp.isNotEmpty) _DetectedRow(label: 'Local IP', value: host.detectedLocalIp),
                        if (host.detectedPublicIp.isNotEmpty) _DetectedRow(label: 'Public IP', value: host.detectedPublicIp),
                        if (host.detectedAt != null)
                          _DetectedRow(label: 'Updated', value: _timeAgo(host.detectedAt!)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: InfoBanner(
                      text: 'Connect to this host once to detect its username, hostname, local IP and public IP automatically.',
                      icon: Icons.radar_rounded,
                    ),
                  ),
                _CopyBlock(
                  title: 'SSH command',
                  value: sshCommand,
                  hint: 'Run this from any terminal to connect.',
                ),
                if (host.authType == HostAuthType.key) ...[
                  const SizedBox(height: 12),
                  if (key == null)
                    const InfoBanner(
                      text: 'This host uses key authentication but no key is selected. Open the host editor and choose a key.',
                      icon: Icons.warning_amber_rounded,
                      tone: BannerTone.warning,
                    )
                  else ...[
                    _CopyBlock(
                      title: 'Public key',
                      value: authorizedKey,
                      hint: 'Copy this key to the server if it is not configured yet.',
                      maxLines: 4,
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ADD THE KEY TO THE SERVER',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            "mkdir -p ~/.ssh && chmod 700 ~/.ssh\necho '$authorizedKey' >> ~/.ssh/authorized_keys\nchmod 600 ~/.ssh/authorized_keys",
                            style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, height: 1.55, color: c.primaryText),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Run these commands on the server as the user above. Then connect with SSHLink.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.4, color: c.secondaryText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ] else ...[
                  const SizedBox(height: 12),
                  const InfoBanner(
                    text: 'This host uses password authentication. The password is stored in the encrypted local vault.',
                    icon: Icons.lock_outline_rounded,
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Copy command',
                        icon: Icons.copy_rounded,
                        height: 46,
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: sshCommand));
                          if (context.mounted) showToast(context, 'SSH command copied', icon: Icons.check_rounded);
                        },
                      ),
                    ),
                    if (key != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: SecondaryButton(
                          label: 'Copy key',
                          icon: Icons.key_rounded,
                          height: 46,
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: key.publicKey));
                            if (context.mounted) showToast(context, 'Public key copied', icon: Icons.check_rounded);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DetectedRow extends StatelessWidget {
  const _DetectedRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.tertiaryText)),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11, color: c.primaryText),
            ),
          ),
        ],
      ),
    );
  }
}

String _timeAgo(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

class _CopyBlock extends StatelessWidget {
  const _CopyBlock({
    required this.title,
    required this.value,
    required this.hint,
    this.maxLines = 2,
  });

  final String title;
  final String value;
  final String hint;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText),
                ),
              ),
              IconButton(
                tooltip: 'Copy $title',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  if (context.mounted) showToast(context, '$title copied', icon: Icons.check_rounded);
                },
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.copy_rounded, size: 16, color: c.secondaryText),
              ),
            ],
          ),
          SelectableText(
            value,
            maxLines: maxLines,
            style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, height: 1.5, color: c.primaryText),
          ),
          const SizedBox(height: 7),
          Text(
            hint,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, height: 1.4, color: c.secondaryText),
          ),
        ],
      ),
    );
  }
}
