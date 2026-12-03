import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/host.dart';
import '../keychain/keychain_screen.dart';
import '../pro/pro_paywall_screen.dart';

class HostEditorScreen extends StatefulWidget {
  const HostEditorScreen({super.key, this.host, this.draft});
  final Host? host;
  final Host? draft;

  @override
  State<HostEditorScreen> createState() => _HostEditorScreenState();
}

class _HostEditorScreenState extends State<HostEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _label;
  late final TextEditingController _address;
  late final TextEditingController _port;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _tags;
  late final TextEditingController _startup;
  late final TextEditingController _notes;
  late final TextEditingController _keepAlive;
  late final List<_EnvRow> _envRows;

  late HostAuthType _authType;
  String? _groupId;
  String? _jumpHostId;
  String? _keyId;
  String _iconKey = 'server';
  int _colorIndex = 0;
  bool _favorite = false;
  bool _savePassword = true;
  bool _obscure = true;
  bool _passwordChanged = false;
  bool _clearPassword = false;
  bool _saving = false;
  String? _paletteId;
  double? _fontSize;

  bool get _isEditing => widget.host != null && widget.host!.id.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final host = widget.host ?? widget.draft;
    final settings = context.read<AppState>().settings;
    _label = TextEditingController(text: host?.label ?? '');
    _address = TextEditingController(text: host?.address ?? '');
    _port = TextEditingController(text: (host?.port ?? settings.defaultPort).toString());
    _username = TextEditingController(text: host?.username ?? settings.defaultUsername);
    _password = TextEditingController();
    _tags = TextEditingController(text: host?.tags.join(', ') ?? '');
    _startup = TextEditingController(text: host?.startupCommand ?? '');
    _notes = TextEditingController(text: host?.notes ?? '');
    _keepAlive = TextEditingController(text: (host?.keepAliveSeconds ?? 30).toString());
    _envRows = (host?.environment.entries ?? const <MapEntry<String, String>>[])
        .map((entry) => _EnvRow(key: entry.key, value: entry.value))
        .toList();
    _authType = host?.authType ?? HostAuthType.password;
    _groupId = host?.groupId;
    _jumpHostId = host?.jumpHostId;
    _keyId = host?.keyId;
    _iconKey = host?.iconKey ?? 'server';
    _colorIndex = host?.colorIndex ?? 0;
    _favorite = host?.favorite ?? false;
    _savePassword = host?.savePassword ?? true;
    _paletteId = host?.terminalPaletteId;
    _fontSize = host?.fontSize?.toDouble();
  }

  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    _port.dispose();
    _username.dispose();
    _password.dispose();
    _tags.dispose();
    _startup.dispose();
    _notes.dispose();
    _keepAlive.dispose();
    for (final row in _envRows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_address.text.trim().isEmpty) {
      showToast(context, 'Enter a hostname or IP address', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    final parsedPort = int.tryParse(_port.text.trim());
    if (parsedPort == null || parsedPort < 1 || parsedPort > 65535) {
      showToast(context, 'Enter a port between 1 and 65535', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    if (_authType == HostAuthType.key && _keyId == null) {
      showToast(context, 'Choose an SSH key for key authentication', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    setState(() => _saving = true);
    final app = context.read<AppState>();
    final settings = app.settings;
    final host = (widget.host ?? Host.newDraft(colorIndex: _colorIndex)).copyWith(
      label: _label.text.trim(),
      address: _address.text.trim(),
      port: int.tryParse(_port.text.trim()) ?? 22,
      username: _username.text.trim().isEmpty ? settings.defaultUsername : _username.text.trim(),
      groupId: _groupId,
      clearGroup: _groupId == null,
      jumpHostId: _jumpHostId,
      clearJumpHost: _jumpHostId == null,
      tags: _tags.text.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toSet().toList(),
      colorIndex: _colorIndex,
      iconKey: _iconKey,
      favorite: _favorite,
      authType: _authType,
      keyId: _keyId,
      clearKey: _authType == HostAuthType.password || _keyId == null,
      savePassword: _savePassword,
      startupCommand: _startup.text.trim(),
      environment: {
        for (final row in _envRows)
          if (row.keyController.text.trim().isNotEmpty) row.keyController.text.trim(): row.valueController.text,
      },
      terminalPaletteId: _paletteId,
      clearPalette: _paletteId == null,
      fontSize: _fontSize?.round(),
      clearFontSize: _fontSize == null,
      notes: _notes.text.trim(),
      keepAliveSeconds: int.tryParse(_keepAlive.text.trim()) ?? 30,
    );

    try {
      if (_isEditing) {
        await app.updateHost(
          host,
          password: _password.text,
          updatePassword: _passwordChanged || _clearPassword,
        );
      } else {
        await app.addHost(
          host,
          password: _savePassword && _password.text.isNotEmpty ? _password.text : null,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showToast(context, 'Could not save host: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }
  }

  Future<void> _delete() async {
    final host = widget.host;
    if (host == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${host.displayName}?',
      message: 'The host, saved password and forwarding rules will be removed. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    await context.read<AppState>().deleteHost(host.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _selectJumpHost() async {
    final app = context.read<AppState>();
    if (!app.settings.proActive) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProPaywallScreen(feature: 'Jump host')));
      return;
    }
    final currentId = widget.host?.id;
    final options = <({String value, String label, String? subtitle, IconData? icon})>[
      (value: 'direct', label: 'Direct connection', subtitle: 'Connect straight to this server', icon: Icons.link_rounded),
      for (final host in app.hosts)
        if (host.id != currentId)
          (value: host.id, label: host.displayName, subtitle: host.connectionLine, icon: HostAvatar.iconFor(host.iconKey)),
    ];
    final value = await showOptionSheet<String>(
      context,
      title: 'Jump host',
      subtitle: 'ProxyJump through another host in your vault',
      options: options,
      selected: _jumpHostId ?? 'direct',
    );
    if (!mounted || value == null) return;
    setState(() => _jumpHostId = value == 'direct' ? null : value);
  }

  Future<void> _selectGroup() async {
    final app = context.read<AppState>();
    final value = await showOptionSheet<String?>(
      context,
      title: 'Group',
      selected: _groupId,
      options: [
        (value: null, label: 'No group', subtitle: 'Show in Ungrouped', icon: Icons.folder_off_outlined),
        for (final group in app.groups)
          (
            value: group.id,
            label: group.name,
            subtitle: '${app.hostsInGroup(group.id).length} hosts',
            icon: Icons.folder_outlined,
          ),
        (value: '__new__', label: 'New group…', subtitle: 'Create a group', icon: Icons.add_rounded),
      ],
    );
    if (!mounted) return;
    if (value == '__new__') {
      final name = await showInputDialog(context, title: 'New group', hint: 'Production, Homelab…', confirmLabel: 'Create');
      if (name == null || name.trim().isEmpty) return;
      final group = await app.addGroup(HostGroup(id: '', name: name.trim(), colorIndex: app.groups.length % hostColorCount));
      if (!mounted) return;
      setState(() => _groupId = group.id);
      return;
    }
    setState(() => _groupId = value);
  }

  Future<void> _selectKey() async {
    final app = context.read<AppState>();
    if (app.keys.isEmpty) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeychainScreen()));
      if (!mounted) return;
      final updated = context.read<AppState>().keys;
      if (updated.isNotEmpty) {
        setState(() => _keyId = updated.first.id);
      }
      return;
    }
    final value = await showOptionSheet<String>(
      context,
      title: 'SSH key',
      selected: _keyId,
      options: [
        for (final key in app.keys)
          (
            value: key.id,
            label: key.name,
            subtitle: '${key.type.label} • ${key.shortFingerprint}',
            icon: Icons.key_rounded,
          ),
        (value: '__manage__', label: 'Manage keys…', subtitle: 'Import or generate a key', icon: Icons.settings_outlined),
      ],
    );
    if (value == '__manage__') {
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeychainScreen()));
      return;
    }
    if (value != null && mounted) setState(() => _keyId = value);
  }

  Future<void> _selectPalette() async {
    final value = await showAppSheet<String?>(
      context,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(title: 'Terminal theme', subtitle: 'Overrides the global theme for this host', onClose: () => Navigator.pop(sheetContext)),
            Flexible(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                children: [
                  _PaletteOption(
                    title: 'Use global theme',
                    subtitle: TerminalPalette.resolve(context.read<AppState>().settings.terminalPaletteId, Theme.of(sheetContext).brightness).name,
                    palette: TerminalPalette.resolve(context.read<AppState>().settings.terminalPaletteId, Theme.of(sheetContext).brightness),
                    selected: _paletteId == null,
                    onTap: () => Navigator.pop(sheetContext, null),
                  ),
                  for (final palette in TerminalPalette.choices(Theme.of(sheetContext).brightness))
                    _PaletteOption(
                      title: palette.name,
                      subtitle: palette.isLight ? 'Light' : 'Dark',
                      palette: palette,
                      selected: _paletteId == palette.id,
                      onTap: () => Navigator.pop(sheetContext, palette.id),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
    setState(() => _paletteId = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final app = context.watch<AppState>();
    final group = app.groupById(_groupId);
    final key = app.keyById(_keyId);
    final hasPassword = widget.host != null && context.read<AppState>().hasHostPassword(widget.host!.id);
    final palette = _paletteId == null ? null : TerminalPalette.resolve(_paletteId, Theme.of(context).brightness);

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: _isEditing ? 'Edit host' : 'New host',
              leading: const BackButtonCircle(),
              actions: [
                CompactButton(label: _saving ? 'Saving…' : 'Save', onPressed: _saving ? null : _save),
              ],
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ResponsivePage(
                  maxWidth: 720,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                  child: ListView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      _HostPreview(
                        label: _label.text,
                        username: _username.text,
                        address: _address.text,
                        port: int.tryParse(_port.text) ?? 22,
                        iconKey: _iconKey,
                        colorIndex: _colorIndex,
                        authType: _authType,
                        keyName: key?.name,
                        favorite: _favorite,
                      ),
                      const SizedBox(height: 22),
                      const SectionLabel('Connection'),
                      AppCard(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                        child: Column(
                          children: [
                            AppTextField(
                              controller: _label,
                              label: 'Label',
                              hint: 'Production API',
                              onChanged: (_) => setState(() {}),
                              textInputAction: TextInputAction.next,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: AppTextField(
                                    controller: _address,
                                    label: 'Hostname or IP',
                                    hint: '10.0.0.42',
                                    monospace: true,
                                    keyboardType: TextInputType.url,
                                    onChanged: (_) => setState(() {}),
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: AppTextField(
                                    controller: _port,
                                    label: 'Port',
                                    hint: '22',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _username,
                              label: 'Username',
                              hint: 'deploy',
                              prefixIcon: Icons.person_outline_rounded,
                              onChanged: (_) => setState(() {}),
                              textInputAction: TextInputAction.next,
                            ),
                            const SizedBox(height: 8),
                            AppSelectRow<String?>(
                              title: 'Group',
                              valueLabel: group?.name ?? 'None',
                              icon: Icons.folder_outlined,
                              onTap: _selectGroup,
                            ),
                            AppSelectRow<String?>(
                              title: 'Jump host',
                              subtitle: app.settings.proActive
                                  ? 'Route this connection through another saved host'
                                  : 'Pro · route through a bastion host',
                              valueLabel: app.hostById(_jumpHostId)?.displayName ?? 'Direct',
                              icon: Icons.alt_route_rounded,
                              onTap: _selectJumpHost,
                            ),
                            const SizedBox(height: 2),
                            AppTextField(
                              controller: _tags,
                              label: 'Tags',
                              hint: 'production, eu-west, api',
                              helper: 'Separate tags with commas.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionLabel('Authentication'),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppSegmented<HostAuthType>(
                              values: HostAuthType.values,
                              selected: _authType,
                              labelBuilder: (value) => value.label,
                              onChanged: (value) => setState(() => _authType = value),
                            ),
                            const SizedBox(height: 16),
                            if (_authType == HostAuthType.password) ...[
                              AppTextField(
                                controller: _password,
                                label: hasPassword && !_passwordChanged ? 'Password (saved)' : 'Password',
                                hint: hasPassword ? '••••••••••  •  change password' : 'Enter the account password',
                                obscure: _obscure,
                                onChanged: (value) {
                                  if (value.isNotEmpty) _passwordChanged = true;
                                  setState(() {});
                                },
                                suffix: IconButton(
                                  icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 19),
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                ),
                              ),
                              const SizedBox(height: 6),
                              AppSwitchRow(
                                title: 'Save password',
                                subtitle: 'Encrypt and keep it in the local vault',
                                value: _savePassword,
                                onChanged: (value) => setState(() => _savePassword = value),
                              ),
                              if (hasPassword)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => setState(() {
                                      _clearPassword = true;
                                      _passwordChanged = true;
                                      _password.clear();
                                    }),
                                    icon: Icon(Icons.delete_outline_rounded, size: 16, color: c.danger),
                                    label: Text('Remove saved password', style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.danger, fontWeight: FontWeight.w600)),
                                  ),
                                ),
                            ] else ...[
                              AppSelectRow<String>(
                                title: 'SSH key',
                                valueLabel: key?.name ?? 'Choose a key',
                                subtitle: key == null ? 'Required for key authentication' : '${key.type.label} • ${key.shortFingerprint}',
                                icon: Icons.key_rounded,
                                divider: false,
                                valueColor: key == null ? c.warning : null,
                                onTap: _selectKey,
                              ),
                              if (app.keys.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: InfoBanner(
                                    text: 'No keys yet. Create an Ed25519 key or import an existing private key from the keychain.',
                                    icon: Icons.info_outline_rounded,
                                  ),
                                ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionLabel('Session'),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppTextArea(
                              controller: _startup,
                              label: 'Startup command',
                              hint: 'cd /srv/app && tmux attach -t main',
                              helper: 'Runs automatically after the shell connects. One command per line.',
                              minLines: 2,
                              maxLines: 4,
                            ),
                            const SizedBox(height: 14),
                            _EnvironmentEditor(
                              rows: _envRows,
                              onAdd: () => setState(() => _envRows.add(_EnvRow())),
                              onRemove: (row) => setState(() => _envRows.remove(row)),
                            ),
                            const SizedBox(height: 14),
                            AppSelectRow<String?>(
                              title: 'Terminal theme',
                              valueLabel: palette?.name ?? 'Global',
                              icon: Icons.palette_outlined,
                              onTap: _selectPalette,
                              divider: false,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Text('Font size', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                                const Spacer(),
                                Text(
                                  _fontSize == null ? 'Global' : '${_fontSize!.round()} pt',
                                  style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText),
                                ),
                              ],
                            ),
                            Slider(
                              value: _fontSize ?? 13,
                              min: 9,
                              max: 22,
                              divisions: 13,
                              label: '${(_fontSize ?? 13).round()}',
                              onChanged: (value) => setState(() => _fontSize = value),
                            ),
                            if (_fontSize != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () => setState(() => _fontSize = null),
                                  child: Text('Use global size', style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText)),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionLabel('Appearance'),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Icon', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final icon in hostIconKeys)
                                  GestureDetector(
                                    onTap: () => setState(() => _iconKey = icon),
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: _iconKey == icon ? c.primaryText : c.surfaceAlt,
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: Icon(
                                        HostAvatar.iconFor(icon),
                                        size: 20,
                                        color: _iconKey == icon ? c.background : c.secondaryText,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text('Tint', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 9,
                              runSpacing: 9,
                              children: [
                                for (var i = 0; i < HostAvatar.tints.length; i++)
                                  GestureDetector(
                                    onTap: () => setState(() => _colorIndex = i),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: HostAvatar.tints[i][0],
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: _colorIndex == i ? c.primaryText : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                      child: Center(
                                        child: Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(color: HostAvatar.tints[i][1], shape: BoxShape.circle),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            AppSwitchRow(
                              title: 'Favorite',
                              subtitle: 'Pin this host to the top',
                              value: _favorite,
                              onChanged: (value) => setState(() => _favorite = value),
                              divider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionLabel('Advanced'),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppTextField(
                              controller: _keepAlive,
                              label: 'Keep-alive interval (seconds)',
                              hint: '30',
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            ),
                            const SizedBox(height: 12),
                            AppTextArea(
                              controller: _notes,
                              label: 'Notes',
                              hint: 'Anything you want to remember about this machine.',
                              minLines: 3,
                              maxLines: 6,
                              monospace: false,
                            ),
                          ],
                        ),
                      ),
                      if (_isEditing) ...[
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
                                'Removing a host also removes its saved password, history and forwarding rules from this device.',
                                style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.4, color: c.secondaryText),
                              ),
                              const SizedBox(height: 12),
                              SecondaryButton(label: 'Delete host', icon: Icons.delete_outline_rounded, onPressed: _delete, height: 46),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HostPreview extends StatelessWidget {
  const _HostPreview({
    required this.label,
    required this.username,
    required this.address,
    required this.port,
    required this.iconKey,
    required this.colorIndex,
    required this.authType,
    required this.keyName,
    required this.favorite,
  });

  final String label;
  final String username;
  final String address;
  final int port;
  final String iconKey;
  final int colorIndex;
  final HostAuthType authType;
  final String? keyName;
  final bool favorite;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = label.trim().isEmpty ? (address.trim().isEmpty ? 'New host' : address.trim()) : label.trim();
    final user = username.trim().isEmpty ? 'root' : username.trim();
    final endpoint = address.trim().isEmpty ? 'address:port' : '${address.trim()}:$port';
    return AppCard(
      padding: const EdgeInsets.all(16),
      radius: AppRadius.xl,
      child: Row(
        children: [
          HostAvatar(iconKey: iconKey, colorIndex: colorIndex, size: 56, radius: 17),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 18),
                      ),
                    ),
                    if (favorite) ...[
                      const SizedBox(width: 5),
                      Icon(Icons.star_rounded, size: 15, color: c.warning),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '$user@$endpoint',
                  style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 12, color: c.secondaryText),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  children: [
                    AppBadge(
                      label: authType == HostAuthType.password ? 'PASSWORD' : 'KEY',
                      icon: authType == HostAuthType.password ? Icons.lock_outline_rounded : Icons.key_rounded,
                      color: c.surfaceAlt,
                    ),
                    if (authType == HostAuthType.key && keyName != null)
                      AppBadge(label: keyName!.toUpperCase(), color: c.brand.withValues(alpha: 0.35), foreground: c.onBrand),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaletteOption extends StatelessWidget {
  const _PaletteOption({
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final TerminalPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = palette.theme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        radius: 16,
        shadow: false,
        border: true,
        onTap: onTap,
        color: selected ? c.surfaceAlt : c.surface,
        child: Row(
          children: [
            Container(
              width: 52,
              height: 44,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: theme.background, borderRadius: BorderRadius.circular(10)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(width: 9, height: 4, decoration: BoxDecoration(color: theme.green, borderRadius: BorderRadius.circular(2))),
                      const SizedBox(width: 3),
                      Container(width: 14, height: 4, decoration: BoxDecoration(color: theme.foreground.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(2))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(width: 30, height: 4, decoration: BoxDecoration(color: theme.blue, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 4),
                  Container(width: 20, height: 4, decoration: BoxDecoration(color: theme.yellow, borderRadius: BorderRadius.circular(2))),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, fontSize: 11.5)),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, size: 20, color: c.primaryText),
          ],
        ),
      ),
    );
  }
}

class _EnvRow {
  _EnvRow({String key = '', String value = ''})
      : keyController = TextEditingController(text: key),
        valueController = TextEditingController(text: value);

  final TextEditingController keyController;
  final TextEditingController valueController;

  void dispose() {
    keyController.dispose();
    valueController.dispose();
  }
}

class _EnvironmentEditor extends StatelessWidget {
  const _EnvironmentEditor({required this.rows, required this.onAdd, required this.onRemove});
  final List<_EnvRow> rows;
  final VoidCallback onAdd;
  final ValueChanged<_EnvRow> onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Environment variables', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
            const Spacer(),
            TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text('Add', style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText, fontWeight: FontWeight.w600)),
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
            ),
          ],
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Exported in the shell before the startup command.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.tertiaryText, fontSize: 12),
            ),
          ),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: row.keyController,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 12.5, color: c.primaryText),
                    decoration: const InputDecoration(hintText: 'NAME', isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: row.valueController,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 12.5, color: c.primaryText),
                    decoration: const InputDecoration(hintText: 'value', isDense: true),
                  ),
                ),
                IconButton(
                  onPressed: () => onRemove(row),
                  icon: Icon(Icons.close_rounded, size: 18, color: c.tertiaryText),
                  tooltip: 'Remove',
                ),
              ],
            ),
          ),
      ],
    );
  }
}
