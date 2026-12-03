import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/host.dart';
import '../../data/models/ssh_key.dart';
import '../../ssh/key_export.dart';
import '../hosts/connection_info_sheet.dart';
import '../hosts/host_device_card.dart';
import 'key_editor_screen.dart';

class KeychainScreen extends StatelessWidget {
  const KeychainScreen({super.key});

  Future<void> _add(BuildContext context) async {
    await showActionSheet(
      context,
      title: 'Add a key',
      subtitle: 'Keys are stored in your encrypted vault',
      actions: [
        ActionSheetItem(
          label: 'Generate Ed25519 key',
          keepOpen: true,
          subtitle: 'Recommended for new servers',
          icon: Icons.auto_awesome_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeyEditorScreen(mode: KeyEditorMode.generate))),
        ),
        ActionSheetItem(
          label: 'Import private key',
          keepOpen: true,
          subtitle: 'OpenSSH, PKCS#1 RSA or SEC1 EC',
          icon: Icons.file_open_outlined,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeyEditorScreen(mode: KeyEditorMode.import))),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final keys = app.keys;
    final known = app.knownHosts;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'Keychain',
              leading: const BackButtonCircle(),
              actions: [
                CircleIconButton(icon: Icons.add_rounded, size: 40, tooltip: 'Add key', onPressed: () => _add(context)),
              ],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 780,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    AppPageHeader(
                      title: 'Keychain',
                      subtitle: '${keys.length} key${keys.length == 1 ? '' : 's'} · ${known.length} trusted host${known.length == 1 ? '' : 's'}',
                      compact: true,
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadius.lg)),
                      child: Row(
                        children: [
                          AppIconTile(icon: Icons.shield_rounded, size: 40, background: c.brand.withValues(alpha: 0.32), foreground: c.onBrand),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Encrypted on this device', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5)),
                                const SizedBox(height: 2),
                                Text(
                                  'AES-256-GCM · keys never sync to a server',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    SectionLabel(
                      'SSH keys',
                      trailing: Text('${keys.length}', style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: c.tertiaryText)),
                    ),
                    if (keys.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            AppIconTile(icon: Icons.key_rounded, size: 50, radius: 16),
                            const SizedBox(height: 12),
                            Text('No SSH keys', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              'Generate a key for passwordless login, or import an existing one.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, height: 1.4),
                            ),
                            const SizedBox(height: 14),
                            PrimaryButton(
                              label: 'Generate key',
                              height: 44,
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeyEditorScreen(mode: KeyEditorMode.generate))),
                            ),
                            const SizedBox(height: 8),
                            SecondaryButton(
                              label: 'Import key',
                              icon: Icons.file_open_outlined,
                              height: 44,
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeyEditorScreen(mode: KeyEditorMode.import))),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final key in keys) ...[
                        _KeyCard(sshKey: key),
                        const SizedBox(height: 8),
                      ],
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: 'Generate key',
                      icon: Icons.auto_awesome_rounded,
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeyEditorScreen(mode: KeyEditorMode.generate))),
                      height: 46,
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: 'Import key',
                      icon: Icons.file_open_outlined,
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeyEditorScreen(mode: KeyEditorMode.import))),
                      height: 46,
                    ),
                    const SizedBox(height: 26),
                    SectionLabel(
                      'Known hosts',
                      trailing: known.isEmpty
                          ? null
                          : Text('${known.length}', style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: c.tertiaryText)),
                    ),
                    if (known.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            AppIconTile(icon: Icons.verified_user_outlined, size: 38),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                'Host keys you trust will appear here after the first connection.',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: Column(
                          children: [
                            for (var i = 0; i < known.length; i++) ...[
                              _KnownHostRow(
                                host: known[i],
                                onTap: () => _showKnownHost(context, known[i]),
                              ),
                              if (i != known.length - 1) const AppDivider(indent: 44),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 22),
                    InfoBanner(
                      text: 'Back up your vault from Settings → Data. If you delete a key from SSHLink, keep your own copy elsewhere.',
                      icon: Icons.backup_outlined,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showKnownHost(BuildContext context, KnownHost host) {
    showAppSheet<void>(
      context,
      builder: (sheetContext) {
        final c = sheetContext.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(title: host.endpoint, subtitle: host.keyType, onClose: () => Navigator.pop(sheetContext)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('FINGERPRINT', style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText)),
                  const SizedBox(height: 4),
                  SelectableText(
                    host.fingerprint,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, height: 1.5, color: c.primaryText),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'First trusted ${_formatDate(host.addedAt)}',
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.secondaryText),
                  ),
                  const SizedBox(height: 18),
                  SecondaryButton(
                    label: 'Forget host',
                    icon: Icons.link_off_rounded,
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      await context.read<AppState>().forgetHost(host.id);
                    },
                    height: 46,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays < 1) return 'today';
    if (diff.inDays == 1) return 'yesterday';
    if (diff.inDays < 30) return '${diff.inDays} days ago';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

class _KnownHostRow extends StatefulWidget {
  const _KnownHostRow({required this.host, required this.onTap});

  final KnownHost host;
  final VoidCallback onTap;

  @override
  State<_KnownHostRow> createState() => _KnownHostRowState();
}

class _KnownHostRowState extends State<_KnownHostRow> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            AppIconTile(icon: Icons.dns_rounded, size: 34, radius: 10),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.host.endpoint, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5)),
                  Text(
                    _revealed ? widget.host.fingerprint : maskFingerprint(widget.host.fingerprint),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 9.5, color: c.secondaryText),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: _revealed ? 'Hide fingerprint' : 'Show fingerprint',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 34, height: 34),
              icon: Icon(
                _revealed ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 18,
                color: c.tertiaryText,
              ),
              onPressed: () => setState(() => _revealed = !_revealed),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: c.tertiaryText),
          ],
        ),
      ),
    );
  }
}

class _KeyCard extends StatefulWidget {
  const _KeyCard({required this.sshKey});
  final SshKey sshKey;

  @override
  State<_KeyCard> createState() => _KeyCardState();
}

class _KeyCardState extends State<_KeyCard> {
  bool _revealed = false;

  SshKey get sshKey => widget.sshKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final users = context.watch<AppState>().hosts.where((host) => host.keyId == sshKey.id).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      onTap: () => _showDetails(context),
      child: Row(
        children: [
          AppIconTile(
            icon: sshKey.imported ? Icons.file_download_outlined : Icons.vpn_key_rounded,
            size: 42,
            radius: 13,
            background: c.brand.withValues(alpha: 0.28),
            foreground: c.onBrand,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        sshKey.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (sshKey.hasPassphrase) ...[
                      const SizedBox(width: 5),
                      Icon(Icons.lock_outline_rounded, size: 13, color: c.tertiaryText),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${sshKey.type.label} · ${_revealed ? sshKey.fingerprint : sshKey.shortFingerprint}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: c.secondaryText),
                ),
                if (users.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    users.length == 1 ? users.first.bestConnectionLine : '${users.length} hosts use this key',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: c.tertiaryText),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: _revealed ? 'Hide fingerprint' : 'Show fingerprint',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            icon: Icon(
              _revealed ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              size: 18,
              color: c.tertiaryText,
            ),
            onPressed: () => setState(() => _revealed = !_revealed),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, size: 19, color: c.tertiaryText),
            onSelected: (value) {
              switch (value) {
                case 'copy':
                  Clipboard.setData(ClipboardData(text: sshKey.publicKey));
                  showToast(context, 'Public key copied');
                case 'rename':
                  _rename(context);
                case 'delete':
                  _delete(context);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'copy', child: Text('Copy public key')),
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final name = await showInputDialog(context, title: 'Rename key', initialValue: sshKey.name);
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    await context.read<AppState>().updateKey(sshKey.copyWith(name: name.trim()));
  }

  Future<void> _delete(BuildContext context) async {
    final app = context.read<AppState>();
    final hostsUsing = app.hosts.where((h) => h.keyId == sshKey.id).length;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete key?',
      message: hostsUsing == 0
          ? '"${sshKey.name}" will be removed from this device.'
          : '"${sshKey.name}" is used by $hostsUsing host${hostsUsing == 1 ? '' : 's'}. They will fall back to password authentication.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await app.deleteKey(sshKey.id);
  }

  Future<void> _assignToHost(BuildContext context) async {
    final app = context.read<AppState>();
    if (app.hosts.isEmpty) {
      showToast(context, 'Add a host first', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    final value = await showOptionSheet<String>(
      context,
      title: 'Assign to host',
      subtitle: 'The key will be used by this host',
      options: [
        for (final host in app.hosts)
          (
            value: host.id,
            label: host.displayName,
            subtitle: host.bestConnectionLine,
            icon: HostAvatar.iconFor(host.iconKey),
          ),
      ],
    );
    if (value == null || !context.mounted) return;
    final host = app.hostById(value);
    if (host == null) return;
    await app.updateHost(host.copyWith(keyId: sshKey.id, authType: HostAuthType.key));
    if (context.mounted) {
      showToast(context, 'Key assigned to ${host.displayName}', icon: Icons.check_circle_outline_rounded);
    }
  }

  Future<void> _showDetails(BuildContext context) async {
    final app = context.read<AppState>();
    await showAppSheet<void>(
      context,
      builder: (sheetContext) {
        final c = sheetContext.colors;
        final users = sheetContext
            .watch<AppState>()
            .hosts
            .where((host) => host.keyId == sshKey.id)
            .toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(title: sshKey.name, subtitle: '${sshKey.type.label} · created ${_date(sshKey.createdAt)}', onClose: () => Navigator.pop(sheetContext)),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('PUBLIC KEY', style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText)),
                    const SizedBox(height: 4),
                    SelectableText(
                      sshKey.publicKey,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11, height: 1.5, color: c.primaryText),
                    ),
                    const SizedBox(height: 14),
                    Text('FINGERPRINT', style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText)),
                    const SizedBox(height: 4),
                    SelectableText(
                      sshKey.fingerprint,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11, color: c.primaryText),
                    ),
                    const SizedBox(height: 20),
                    Text('DEVICE', style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText)),
                    const SizedBox(height: 8),
                    if (users.isEmpty) ...[
                      const InfoBanner(
                        text: 'This key is not assigned to a host yet. Assign it to see the effective username and IP of the device it unlocks.',
                        icon: Icons.info_outline_rounded,
                      ),
                      const SizedBox(height: 8),
                      SecondaryButton(
                        label: 'Assign to host',
                        icon: Icons.add_link_rounded,
                        onPressed: () => _assignToHost(sheetContext),
                        height: 44,
                      ),
                    ] else
                      for (final host in users) ...[
                        HostDeviceCard(
                          host: host,
                          padding: const EdgeInsets.all(10),
                          onTap: () => showConnectionInfo(sheetContext, host),
                        ),
                        const SizedBox(height: 6),
                      ],
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: 'Copy public key',
                      icon: Icons.copy_rounded,
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: sshKey.publicKey));
                        if (sheetContext.mounted) showToast(sheetContext, 'Public key copied');
                      },
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: 'Export private key',
                      icon: Icons.download_rounded,
                      onPressed: () async {
                        final pem = app.keyPrivate(sshKey.id);
                        if (pem == null) {
                          if (sheetContext.mounted) showToast(sheetContext, 'Private key is missing', icon: Icons.error_outline_rounded, error: true);
                          return;
                        }
                        final confirmed = await showConfirmDialog(
                          sheetContext,
                          title: 'Save private key?',
                          message: 'The private key is written in plain text to the file you choose. Keep it safe: anyone with this file can access the servers that trust this key.',
                          confirmLabel: 'Choose location',
                          destructive: true,
                        );
                        if (!confirmed) return;
                        try {
                          final uri = await savePrivateKeyToFile(sshKey, pem);
                          if (uri == null || !sheetContext.mounted) return;
                          final name = uri.pathSegments.isEmpty ? 'private key' : uri.pathSegments.last;
                          showToast(sheetContext, 'Saved $name', icon: Icons.check_circle_outline_rounded);
                        } catch (error) {
                          if (sheetContext.mounted) {
                            showToast(sheetContext, 'Could not save the key: $error', icon: Icons.error_outline_rounded, error: true);
                          }
                        }
                      },
                      height: 46,
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: 'Copy private key',
                      icon: Icons.copy_rounded,
                      onPressed: () async {
                        final confirmed = await showConfirmDialog(
                          sheetContext,
                          title: 'Copy private key?',
                          message: 'The private key will be placed on the clipboard in plain text. Clear the clipboard afterwards.',
                          confirmLabel: 'Copy',
                          destructive: true,
                        );
                        if (!confirmed) return;
                        final pem = app.keyPrivate(sshKey.id);
                        if (pem == null) {
                          if (sheetContext.mounted) showToast(sheetContext, 'Private key is missing', icon: Icons.error_outline_rounded, error: true);
                          return;
                        }
                        await Clipboard.setData(ClipboardData(text: pem));
                        if (sheetContext.mounted) showToast(sheetContext, 'Private key copied');
                      },
                      height: 46,
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: 'Delete key',
                      icon: Icons.delete_outline_rounded,
                      onPressed: () async {
                        Navigator.pop(sheetContext);
                        await _delete(context);
                      },
                      height: 46,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static String _date(DateTime date) => '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
