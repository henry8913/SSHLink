import 'dart:convert';

import 'package:file_picker/file_picker.dart';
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
import '../hosts/host_device_card.dart';
import '../../ssh/session_manager.dart';
import '../../ssh/key_export.dart';
import '../../ssh/key_tools.dart';

enum KeyEditorMode { generate, import }

class KeyEditorScreen extends StatefulWidget {
  const KeyEditorScreen({super.key, this.mode = KeyEditorMode.generate});
  final KeyEditorMode mode;

  @override
  State<KeyEditorScreen> createState() => _KeyEditorScreenState();
}

class _KeyEditorScreenState extends State<KeyEditorScreen> {
  late KeyEditorMode _mode = widget.mode;
  final _name = TextEditingController();
  final _comment = TextEditingController(text: 'sshlink');
  final _pem = TextEditingController();
  final _passphrase = TextEditingController();
  ImportedKey? _inspected;
  String? _inspectError;
  bool _busy = false;
  bool _obscure = true;
  String? _hostId;

  @override
  void initState() {
    super.initState();
    final active = context.read<SessionManager>().active;
    if (active != null && !active.isDemoSession) {
      _hostId = active.host.id;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _comment.dispose();
    _pem.dispose();
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, 'Give the key a name', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final generated = await KeyTools.generateEd25519(comment: _comment.text.trim().isEmpty ? 'sshlink' : _comment.text.trim());
      if (!mounted) return;
      final key = SshKey(
        id: '',
        name: name,
        type: generated.type,
        publicKey: generated.publicKeyOpenSsh,
        fingerprint: generated.fingerprint,
        createdAt: DateTime.now(),
        hasPassphrase: false,
        imported: false,
        comment: generated.comment,
      );
      final app = context.read<AppState>();
      final created = await app.addKey(key, privateKey: generated.privateKeyPem);
      final host = app.hostById(_hostId);
      if (host != null) {
        await app.updateHost(host.copyWith(keyId: created.id, authType: HostAuthType.key));
      }
      if (!mounted) return;
      await _showPublicKey(created, host: host);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showToast(context, 'Could not generate key: $error', icon: Icons.error_outline_rounded, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile() async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty) return;
    final file = files.first;
    try {
      final content = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      _pem.text = content;
      if (_name.text.trim().isEmpty) {
        _name.text = file.name.replaceAll('.pub', '');
      }
      await _inspect();
    } catch (error) {
      if (mounted) showToast(context, 'Could not read file: $error', icon: Icons.error_outline_rounded, error: true);
    }
  }

  Future<void> _inspect() async {
    setState(() {
      _inspectError = null;
      _inspected = null;
    });
    try {
      final inspected = KeyTools.inspect(_pem.text, passphrase: _passphrase.text.isEmpty ? null : _passphrase.text);
      if (!mounted) return;
      setState(() => _inspected = inspected);
      if (_name.text.trim().isEmpty) _name.text = inspected.name;
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _inspectError = error is FormatException ? error.message : error.toString();
      });
    }
  }

  Future<void> _saveImported() async {
    final inspected = _inspected;
    if (inspected == null) {
      await _inspect();
      return;
    }
    if (_name.text.trim().isEmpty) {
      showToast(context, 'Give the key a name', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final key = SshKey(
        id: '',
        name: _name.text.trim(),
        type: inspected.type,
        publicKey: inspected.publicKeyOpenSsh,
        fingerprint: inspected.fingerprint,
        createdAt: DateTime.now(),
        hasPassphrase: inspected.encrypted,
        imported: true,
        comment: inspected.name,
      );
      final created = await context.read<AppState>().addKey(
            key,
            privateKey: inspected.privateKeyPem,
            passphrase: _passphrase.text.isEmpty ? null : _passphrase.text,
          );
      if (!mounted) return;
      await _showPublicKey(created);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showToast(context, 'Could not save key: $error', icon: Icons.error_outline_rounded, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectHost() async {
    final app = context.read<AppState>();
    if (app.hosts.isEmpty) {
      showToast(context, 'Add a host first, then generate its key', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    final value = await showOptionSheet<String>(
      context,
      title: 'Assign to host',
      subtitle: 'The key identity will be used by this host',
      selected: _hostId,
      options: [
        (value: '__none__', label: 'No host', subtitle: 'Assign later', icon: Icons.person_off_outlined),
        for (final host in app.hosts)
          (
            value: host.id,
            label: host.displayName,
            subtitle: host.connectionLine,
            icon: HostAvatar.iconFor(host.iconKey),
          ),
      ],
    );
    if (value == null) return;
    setState(() => _hostId = value == '__none__' ? null : value);
  }

  Future<void> _showPublicKey(SshKey key, {Host? host}) async {
    await showAppSheet<void>(
      context,
      builder: (sheetContext) {
        final c = sheetContext.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(title: 'Key created', subtitle: key.name, onClose: () => Navigator.pop(sheetContext)),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  if (host != null) ...[
                    HostDeviceCard(host: host),
                    if (!host.hasDetectedInfo) ...[
                      const SizedBox(height: 8),
                      const InfoBanner(
                        text: 'Connect to this host once to fill in its effective username, hostname and IP.',
                        icon: Icons.radar_rounded,
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                  InfoBanner(
                    text: host == null
                        ? 'This key is ready. Assign it to a host in the host editor whenever you want to use it.'
                        : 'The key is now assigned to ${host.displayName}. Add the public key to the server, then connect.',
                    icon: Icons.check_circle_outline_rounded,
                    tone: BannerTone.success,
                  ),
                  const SizedBox(height: 14),
                  SelectableText(
                    key.publicKey,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, height: 1.5, color: c.primaryText),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Copy public key',
                    icon: Icons.copy_rounded,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: key.publicKey));
                      if (sheetContext.mounted) showToast(sheetContext, 'Public key copied');
                    },
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Save private key',
                    icon: Icons.download_rounded,
                    height: 46,
                    onPressed: () async {
                      final pem = context.read<AppState>().keyPrivate(key.id);
                      if (pem == null) {
                        if (sheetContext.mounted) {
                          showToast(sheetContext, 'Private key is missing', icon: Icons.error_outline_rounded, error: true);
                        }
                        return;
                      }
                      final confirmed = await showConfirmDialog(
                        sheetContext,
                        title: 'Save private key?',
                        message: 'The private key is written in plain text to the file you choose. Keep it safe.',
                        confirmLabel: 'Choose location',
                        destructive: true,
                      );
                      if (!confirmed) return;
                      try {
                        final uri = await savePrivateKeyToFile(key, pem);
                        if (uri == null || !sheetContext.mounted) return;
                        final name = uri.pathSegments.isEmpty ? 'private key' : uri.pathSegments.last;
                        showToast(sheetContext, 'Saved $name', icon: Icons.check_circle_outline_rounded);
                      } catch (error) {
                        if (sheetContext.mounted) {
                          showToast(sheetContext, 'Could not save the key: $error', icon: Icons.error_outline_rounded, error: true);
                        }
                      }
                    },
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: _mode == KeyEditorMode.generate ? 'Generate key' : 'Import key',
              leading: const BackButtonCircle(),
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 640,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    AppSegmented<KeyEditorMode>(
                      values: KeyEditorMode.values,
                      selected: _mode,
                      labelBuilder: (value) => value == KeyEditorMode.generate ? 'Generate' : 'Import',
                      onChanged: (value) => setState(() => _mode = value),
                    ),
                    const SizedBox(height: 18),
                    if (_mode == KeyEditorMode.generate) ...[
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                AppIconTile(icon: Icons.auto_awesome_rounded, size: 40, background: c.brand.withValues(alpha: 0.32), foreground: c.onBrand),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Ed25519', style: Theme.of(context).textTheme.titleMedium),
                                      Text(
                                        'Modern, fast and recommended by OpenSSH.',
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            AppTextField(
                              controller: _name,
                              label: 'Key name',
                              hint: 'Work laptop',
                              autofocus: true,
                              prefixIcon: Icons.badge_outlined,
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _comment,
                              label: 'Comment',
                              hint: 'name@device',
                              helper: 'Included in the public key line.',
                            ),
                            const SizedBox(height: 8),
                            AppSelectRow<String>(
                              title: 'Target host',
                              subtitle: 'Shows its real username and IP in the key',
                              valueLabel: context.watch<AppState>().hostById(_hostId)?.displayName ?? 'No host',
                              icon: Icons.dns_outlined,
                              divider: false,
                              onTap: _selectHost,
                            ),
                            const SizedBox(height: 10),
                            if (context.watch<AppState>().hostById(_hostId) case final host?)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  HostDeviceCard(host: host),
                                  if (!host.hasDetectedInfo) ...[
                                    const SizedBox(height: 8),
                                    const InfoBanner(
                                      text: 'Connect to this host once: SSHLink will detect its effective user, hostname and IP automatically.',
                                      icon: Icons.radar_rounded,
                                    ),
                                  ],
                                ],
                              )
                            else
                              const InfoBanner(
                                text: 'Pick a target host to see its username and IP right here. You can also read them on the server with whoami and curl ifconfig.me.',
                                icon: Icons.info_outline_rounded,
                              ),
                            const SizedBox(height: 10),
                            const InfoBanner(
                              text: 'The private key is generated on this device and stored in your encrypted vault. It never leaves the device.',
                              icon: Icons.shield_outlined,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      PrimaryButton(
                        label: 'Generate Ed25519 key',
                        icon: Icons.vpn_key_rounded,
                        loading: _busy,
                        onPressed: _busy ? null : _generate,
                      ),
                    ] else ...[
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('Private key', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
                                ),
                                TextButton.icon(
                                  onPressed: _pickFile,
                                  icon: const Icon(Icons.file_open_outlined, size: 16),
                                  label: const Text('Choose file'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            AppTextArea(
                              controller: _pem,
                              hint: '-----BEGIN OPENSSH PRIVATE KEY-----\n…',
                              minLines: 7,
                              maxLines: 12,
                              onChanged: (_) {
                                if (_inspected != null) setState(() => _inspected = null);
                              },
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _passphrase,
                              label: 'Passphrase (optional)',
                              hint: 'Needed for encrypted keys',
                              obscure: _obscure,
                              suffix: IconButton(
                                icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 19),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _name,
                              label: 'Key name',
                              hint: 'Imported key',
                              prefixIcon: Icons.badge_outlined,
                            ),
                            const SizedBox(height: 12),
                            SecondaryButton(
                              label: _inspected == null ? 'Read key' : 'Read again',
                              icon: Icons.search_rounded,
                              onPressed: _inspect,
                              height: 46,
                            ),
                            if (_inspectError != null) ...[
                              const SizedBox(height: 10),
                              InfoBanner(text: _inspectError!, icon: Icons.error_outline_rounded, tone: BannerTone.danger),
                            ],
                            if (_inspected != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.check_circle_rounded, size: 16, color: c.success),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${_inspected!.type.label} key detected',
                                          style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primaryText),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      _inspected!.fingerprint,
                                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, color: c.secondaryText),
                                    ),
                                    if (_inspected!.encrypted) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Passphrase protected',
                                        style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.secondaryText),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      PrimaryButton(
                        label: 'Save key',
                        icon: Icons.key_rounded,
                        loading: _busy,
                        onPressed: _busy ? null : _saveImported,
                      ),
                    ],
                    const SizedBox(height: 20),
                    InfoBanner(
                      text: 'Supported formats: OpenSSH private keys, PKCS#1 RSA and SEC1 EC keys. Putty .ppk files must be converted first with puttygen.',
                      icon: Icons.info_outline_rounded,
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
