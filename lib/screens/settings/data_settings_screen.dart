import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/host.dart';
import '../../ssh/ssh_config_export.dart';
import '../../ssh/ssh_config_parser.dart';

class DataSettingsScreen extends StatefulWidget {
  const DataSettingsScreen({super.key});

  @override
  State<DataSettingsScreen> createState() => _DataSettingsScreenState();
}

class _DataSettingsScreenState extends State<DataSettingsScreen> {
  bool _busy = false;

  Future<void> _export({required bool includeSecrets}) async {
    final app = context.read<AppState>();
    if (includeSecrets) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Include secrets?',
        message: 'The backup will contain your passwords, private keys and passphrases in plain JSON. Store it somewhere safe and delete it after importing.',
        confirmLabel: 'Export secrets',
        destructive: true,
        icon: Icons.warning_amber_rounded,
      );
      if (!confirmed) return;
    }
    setState(() => _busy = true);
    try {
      final json = await app.exportJson(includeSecrets: includeSecrets);
      final name = 'sshlink-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json';
      Uri? uri;
      try {
        uri = await FilePicker.saveFile(
          fileName: name,
          bytes: Uint8List.fromList(utf8.encode(json)),
          mimeType: 'application/json',
          dialogTitle: 'Save SSHLink backup',
        );
      } catch (_) {
        uri = null;
      }
      if (uri == null) {
        if (mounted) showToast(context, 'Export cancelled', icon: Icons.info_outline_rounded);
      } else if (mounted) {
        showToast(context, 'Backup exported', icon: Icons.check_rounded);
      }
    } catch (error) {
      if (mounted) showToast(context, 'Export failed: $error', icon: Icons.error_outline_rounded, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importSshConfig() async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty) return;
    try {
      final content = utf8.decode(await files.first.readAsBytes(), allowMalformed: true);
      final parsed = parseSshConfig(content);
      if (!mounted) return;
      if (parsed.isEmpty) {
        showToast(context, 'No hosts found in this SSH config', icon: Icons.info_outline_rounded, error: true);
        return;
      }
      final confirmed = await showAppSheet<bool>(
        context,
        builder: (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: 'Import SSH config',
              subtitle: '${parsed.length} host${parsed.length == 1 ? '' : 's'} found',
              onClose: () => Navigator.pop(sheetContext),
            ),
            Flexible(
              child: ListView.separated(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                itemCount: parsed.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final host = parsed[index];
                  return AppCard(
                    padding: const EdgeInsets.all(10),
                    radius: 14,
                    shadow: false,
                    border: true,
                    child: Row(
                      children: [
                        const Icon(Icons.dns_outlined, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(host.alias, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13)),
                              Text(
                                host.connectionLine,
                                style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: sheetContext.colors.secondaryText),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: InfoBanner(
                text: 'IdentityFile non viene importato: aggiungi le chiavi dal Keychain. Host duplicati vengono saltati.',
                icon: Icons.info_outline_rounded,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Cancel',
                      height: 46,
                      onPressed: () => Navigator.pop(sheetContext, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Import',
                      icon: Icons.download_rounded,
                      height: 46,
                      onPressed: () => Navigator.pop(sheetContext, true),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final app = context.read<AppState>();
      HostGroup? group;
      for (final item in app.groups) {
        if (item.name.toLowerCase() == 'imported') {
          group = item;
          break;
        }
      }
      group ??= await app.addGroup(HostGroup(
        id: '',
        name: 'Imported',
        colorIndex: app.groups.length % hostColorCount,
      ));
      var added = 0;
      var skipped = 0;
      for (final host in parsed) {
        final exists = app.hosts.any(
          (item) => item.address == host.hostName && item.port == host.port && item.username == host.user,
        );
        if (exists) {
          skipped++;
          continue;
        }
        await app.addHost(Host(
          id: '',
          label: host.alias,
          address: host.hostName,
          port: host.port,
          username: host.user,
          groupId: group.id,
          tags: const ['imported'],
          notes: host.identityFile.isEmpty ? '' : 'IdentityFile: ${host.identityFile}',
        ));
        added++;
      }
      if (mounted) {
        showToast(
          context,
          added == 0 ? 'No new hosts: all $skipped already exist' : 'Imported $added host${added == 1 ? '' : 's'}${skipped > 0 ? ' · $skipped skipped' : ''}',
          icon: Icons.check_circle_outline_rounded,
        );
      }
    } catch (error) {
      if (mounted) showToast(context, 'Could not import the file: $error', icon: Icons.error_outline_rounded, error: true);
    }
  }

  Future<void> _exportSshConfig() async {
    final app = context.read<AppState>();
    if (app.hosts.isEmpty) {
      showToast(context, 'No hosts to export', icon: Icons.info_outline_rounded);
      return;
    }
    final content = exportSshConfig(app.hosts);
    final box = context.findRenderObject() as RenderBox?;
    try {
      final uri = await FilePicker.saveFile(
        fileName: 'sshlink-config',
        bytes: utf8.encode(content),
        mimeType: 'text/plain',
        dialogTitle: 'Save SSH config',
      );
      if (uri == null) {
        await SharePlus.instance.share(ShareParams(
          text: content,
          subject: 'SSHLink SSH config',
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ));
      } else if (mounted) {
        showToast(context, 'SSH config exported', icon: Icons.check_rounded);
      }
    } catch (error) {
      if (mounted) showToast(context, 'Export failed: $error', icon: Icons.error_outline_rounded, error: true);
    }
  }

  Future<void> _import() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    final file = files.first;
    String raw;
    try {
      raw = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    } catch (error) {
      if (mounted) showToast(context, 'Could not read file: $error', icon: Icons.error_outline_rounded, error: true);
      return;
    }
    if (!mounted) return;
    final mode = await showOptionSheet<bool>(
      context,
      title: 'Restore backup',
      subtitle: 'This replaces all hosts, keys and snippets on this device',
      options: [
        (
          value: false,
          label: 'Restore without secrets',
          subtitle: 'Hosts, keys metadata and settings only',
          icon: Icons.shield_outlined,
        ),
        (
          value: true,
          label: 'Restore with secrets',
          subtitle: 'Also import passwords and private keys if present',
          icon: Icons.key_rounded,
        ),
      ],
    );
    if (mode == null || !mounted) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Replace local data?',
      message: 'Everything currently in this vault will be replaced by the backup. This cannot be undone.',
      confirmLabel: 'Restore',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().importJson(raw, includeSecrets: mode);
      if (mounted) {
        showToast(context, 'Backup restored', icon: Icons.check_rounded);
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) showToast(context, 'Import failed: $error', icon: Icons.error_outline_rounded, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _erase() async {
    final text = await showInputDialog(
      context,
      title: 'Erase everything',
      message: 'Type ERASE to permanently remove hosts, keys, snippets and history from this device.',
      hint: 'ERASE',
      confirmLabel: 'Erase',
    );
    if (text != 'ERASE' || !mounted) return;
    await context.read<AppState>().resetEverything();
    if (mounted) {
      showToast(context, 'Local vault erased', icon: Icons.delete_outline_rounded);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'Backup & data', leading: BackButtonCircle()),
            Expanded(
              child: ResponsivePage(
                maxWidth: 660,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const AppPageHeader(title: 'Your data', subtitle: 'Local-first, always portable', compact: true),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AppIconTile(icon: Icons.inventory_2_outlined, size: 40, background: c.brand.withValues(alpha: 0.3), foreground: c.onBrand),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Local vault', style: Theme.of(context).textTheme.titleMedium),
                                    Text(
                                      '${app.hosts.length} hosts · ${app.keys.length} keys · ${app.snippets.length} snippets · ${app.history.length} commands',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _StatRow(label: 'Encryption', value: 'AES-256-GCM'),
                          const SizedBox(height: 6),
                          _StatRow(label: 'Key storage', value: app.vault.keySource == 'secure' ? 'System keychain' : 'Local key file'),
                          const SizedBox(height: 6),
                          _StatRow(label: 'Cloud sync', value: 'Off'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Export'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Create a JSON snapshot of your hosts, keys, snippets, settings and known hosts. Import it on another device to move your workspace.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.5, color: c.secondaryText),
                          ),
                          const SizedBox(height: 14),
                          PrimaryButton(
                            label: 'Export without secrets',
                            icon: Icons.download_rounded,
                            loading: _busy,
                            onPressed: _busy ? null : () => _export(includeSecrets: false),
                          ),
                          const SizedBox(height: 8),
                          SecondaryButton(
                            label: 'Export with secrets',
                            icon: Icons.key_rounded,
                            onPressed: _busy ? null : () => _export(includeSecrets: true),
                            height: 46,
                          ),
                          const SizedBox(height: 10),
                          const InfoBanner(
                            text: 'A backup without secrets can be shared safely but will ask for passwords and key passphrases again on the new device.',
                            icon: Icons.lock_outline_rounded,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Restore'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Select a SSHLink backup file. Restoring replaces the current vault, so export a fresh backup first if you are unsure.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.5, color: c.secondaryText),
                          ),
                          const SizedBox(height: 14),
                          SecondaryButton(
                            label: 'Choose backup file',
                            icon: Icons.upload_file_rounded,
                            onPressed: _busy ? null : _import,
                            height: 46,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Import'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Import hosts, users and ports from an OpenSSH config file. Keys are not copied: add them from the Keychain.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.5, color: c.secondaryText),
                          ),
                          const SizedBox(height: 14),
                          SecondaryButton(
                            label: 'Choose SSH config',
                            icon: Icons.upload_file_rounded,
                            onPressed: _busy ? null : _importSshConfig,
                            height: 46,
                          ),
                          const SizedBox(height: 8),
                          SecondaryButton(
                            label: 'Export SSH config',
                            icon: Icons.download_rounded,
                            onPressed: _busy ? null : _exportSshConfig,
                            height: 46,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.danger.withValues(alpha: context.isDark ? 0.12 : 0.06),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: c.danger.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, size: 18, color: c.danger),
                              const SizedBox(width: 7),
                              Text('Danger zone', style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 13, color: c.danger)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Erase the entire local vault, including every saved credential. There is no cloud copy to restore from.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.45, color: c.secondaryText),
                          ),
                          const SizedBox(height: 12),
                          SecondaryButton(
                            label: 'Erase all data',
                            icon: Icons.delete_forever_outlined,
                            onPressed: _busy ? null : _erase,
                            height: 46,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText)),
        const Spacer(),
        Text(value, style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, fontWeight: FontWeight.w600, color: c.primaryText)),
      ],
    );
  }
}
