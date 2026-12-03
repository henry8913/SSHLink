import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/host.dart';
import '../../ssh/session_manager.dart';
import '../../ssh/terminal_session.dart';
import '../../core/pro/pro_gate.dart';
import '../keychain/keychain_screen.dart';
import '../tools/multi_exec_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../sftp/sftp_screen.dart';
import '../terminal/terminal_screen.dart';
import 'connection_info_sheet.dart';
import 'host_editor_screen.dart';

class HostsScreen extends StatefulWidget {
  const HostsScreen({super.key});

  @override
  State<HostsScreen> createState() => _HostsScreenState();
}

class _HostsScreenState extends State<HostsScreen> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _quick = TextEditingController();
  final FocusNode _quickFocus = FocusNode();
  String _filter = 'all';
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _quick.dispose();
    _quickFocus.dispose();
    super.dispose();
  }

  static final _demoHost = Host(
    id: 'demo',
    label: 'Demo sandbox',
    address: 'demo.sshlink.local',
    username: 'demo',
    iconKey: 'terminal',
    colorIndex: 1,
    notes: 'A safe local Linux sandbox',
  );

  Future<void> _openDemo() async {
    final manager = context.read<SessionManager>();
    final session = manager.openDemo();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TerminalScreen(session: session)),
    );
  }

  Future<void> _demoActions() async {
    final manager = context.read<SessionManager>();
    await showActionSheet(
      context,
      title: 'Demo sandbox',
      subtitle: 'Local Linux simulation · no server required',
      actions: [
        ActionSheetItem(
          label: 'Open demo',
          keepOpen: true,
          icon: Icons.play_arrow_rounded,
          onTap: _openDemo,
        ),
        ActionSheetItem(
          label: 'New window',
          keepOpen: true,
          subtitle: 'A separate demo shell with its own tmux session',
          icon: Icons.open_in_new_rounded,
          onTap: () async {
            final session = manager.openDemo(forceNew: true);
            if (!mounted) return;
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
          },
        ),
        ActionSheetItem(
          label: 'Browse files (SFTP)',
          keepOpen: true,
          subtitle: 'Explore the simulated Linux filesystem',
          icon: Icons.folder_open_rounded,
          onTap: () {
            final session = manager.openDemo();
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SftpScreen(session: session)));
          },
        ),
        ActionSheetItem(
          label: 'Server dashboard',
          keepOpen: true,
          subtitle: 'Pro · simulated CPU, memory, disk and Docker',
          icon: Icons.monitor_heart_outlined,
          onTap: () async {
            final unlocked = await requirePro(context, feature: 'server dashboard');
            if (!unlocked || !mounted) return;
            final session = manager.openDemo();
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashboardScreen(session: session)));
          },
        ),
        ActionSheetItem(
          label: 'Multi-exec',
          keepOpen: true,
          subtitle: 'Pro · try it with the sandbox',
          icon: Icons.dynamic_feed_outlined,
          onTap: () async {
            final unlocked = await requirePro(context, feature: 'multi-exec');
            if (!unlocked || !mounted) return;
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MultiExecScreen(initialHostId: 'demo')));
          },
        ),
        ActionSheetItem(
          label: 'Demo info',
          subtitle: 'A local Linux simulation, no server required',
          icon: Icons.science_outlined,
          onTap: () => showToast(
            context,
            'Demo sandbox: a local Linux simulation, no server required.',
            icon: Icons.science_outlined,
          ),
        ),
      ],
      cancelLabel: 'Close',
    );
  }

  Future<void> _openHost(Host host, {bool newWindow = false}) async {
    final manager = context.read<SessionManager>();
    final session = await manager.openHost(host, forceNew: newWindow);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TerminalScreen(session: session)),
    );
  }

  Future<void> _openDashboard(Host host) async {
    final unlocked = await requirePro(context, feature: 'server dashboard');
    if (!unlocked || !mounted) return;
    final manager = context.read<SessionManager>();
    TerminalSession session;
    if (host.id == _demoHost.id) {
      session = manager.openDemo();
    } else {
      try {
        session = await manager.ensureConnected(host);
      } catch (error) {
        if (mounted) {
          showToast(context, '$error', icon: Icons.error_outline_rounded, error: true);
        }
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashboardScreen(session: session)));
  }

  Future<void> _openSftp(Host host) async {
    final manager = context.read<SessionManager>();
    final session = await manager.openHost(host);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SftpScreen(session: session)),
    );
  }

  Future<void> _quickConnect() async {
    final input = _quick.text.trim();
    if (input.isEmpty) {
      _quickFocus.requestFocus();
      return;
    }
    final parsed = _parseQuickConnect(input);
    if (parsed == null) {
      showToast(context, 'Use the format user@host:port', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    final settings = context.read<AppState>().settings;
    final host = Host(
      id: 'quick:${const Uuid().v4()}',
      label: parsed.host,
      address: parsed.host,
      port: parsed.port,
      username: parsed.user.isEmpty ? settings.defaultUsername : parsed.user,
      colorIndex: 0,
      iconKey: 'terminal',
      authType: HostAuthType.password,
      savePassword: false,
      createdAt: DateTime.now(),
    );
    _quick.clear();
    await _openHost(host);
  }

  ({String user, String host, int port})? _parseQuickConnect(String input) {
    var value = input.trim();
    var user = '';
    if (value.contains('@')) {
      final index = value.lastIndexOf('@');
      user = value.substring(0, index);
      value = value.substring(index + 1);
    }
    var port = 22;
    if (value.contains(':')) {
      final parts = value.split(':');
      if (parts.length != 2) return null;
      value = parts[0];
      port = int.tryParse(parts[1]) ?? 22;
    }
    if (value.isEmpty) return null;
    if (port < 1 || port > 65535) return null;
    return (user: user, host: value, port: port);
  }

  Future<void> _newHost() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostEditorScreen()));
  }

  Future<void> _saveQuickAsHost() async {
    final parsed = _parseQuickConnect(_quick.text.trim());
    if (parsed == null) {
      await _newHost();
      return;
    }
    final settings = context.read<AppState>().settings;
    final draft = Host(
      id: '',
      label: '',
      address: parsed.host,
      port: parsed.port,
      username: parsed.user.isEmpty ? settings.defaultUsername : parsed.user,
      createdAt: DateTime.now(),
    );
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HostEditorScreen(draft: draft)));
  }

  Future<void> _showHostActions(Host host) async {
    final app = context.read<AppState>();
    await showActionSheet(
      context,
      title: host.displayName,
      subtitle: host.connectionLine,
      actions: [
        ActionSheetItem(
          label: 'Connect',
          subtitle: 'Open an SSH terminal',
          icon: Icons.play_arrow_rounded,
          onTap: () => _openHost(host),
        ),
        ActionSheetItem(
          label: 'New window',
          keepOpen: true,
          subtitle: 'Open another terminal on the same host',
          icon: Icons.open_in_new_rounded,
          onTap: () => _openHost(host, newWindow: true),
        ),
        ActionSheetItem(
          label: 'Connection info',
          keepOpen: true,
          subtitle: 'SSH command, user, IP and public key',
          icon: Icons.info_outline_rounded,
          onTap: () => showConnectionInfo(context, host),
        ),
        ActionSheetItem(
          label: 'Browse files',
          keepOpen: true,
          subtitle: 'Open SFTP for this host',
          icon: Icons.folder_open_rounded,
          onTap: () => _openSftp(host),
        ),
        ActionSheetItem(
          label: 'Server dashboard',
          keepOpen: true,
          subtitle: 'Pro · CPU, memory, disk, services and Docker',
          icon: Icons.monitor_heart_outlined,
          onTap: () => _openDashboard(host),
        ),
        ActionSheetItem(
          label: 'Multi-exec',
          keepOpen: true,
          subtitle: 'Pro · run a command on several hosts',
          icon: Icons.dynamic_feed_outlined,
          onTap: () async {
            final unlocked = await requirePro(context, feature: 'multi-exec');
            if (!unlocked || !mounted) return;
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MultiExecScreen(initialHostId: host.id)));
          },
        ),
        ActionSheetItem(
          label: 'Edit host',
          keepOpen: true,
          icon: Icons.edit_outlined,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HostEditorScreen(host: host))),
        ),
        ActionSheetItem(
          label: 'Duplicate',
          icon: Icons.copy_rounded,
          onTap: () async {
            final copy = host.copyWith(id: '', label: '${host.displayName} copy');
            await app.addHost(copy, password: app.hostPassword(host.id));
          },
        ),
        ActionSheetItem(
          label: host.favorite ? 'Remove from favorites' : 'Add to favorites',
          icon: host.favorite ? Icons.star_border_rounded : Icons.star_rounded,
          onTap: () => app.toggleFavorite(host.id),
        ),
        ActionSheetItem(
          label: 'Open keychain',
          keepOpen: true,
          icon: Icons.key_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeychainScreen())),
        ),
        const ActionSheetItem(label: '', icon: Icons.close),
      ].where((item) => item.label.isNotEmpty).toList()
        ..add(
          ActionSheetItem(
            label: 'Delete host',
            icon: Icons.delete_outline_rounded,
            destructive: true,
            onTap: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: 'Delete ${host.displayName}?',
                message: 'The host, its saved password and its forwarding rules will be removed from this device.',
                confirmLabel: 'Delete',
                destructive: true,
                icon: Icons.delete_outline_rounded,
              );
              if (confirmed) await app.deleteHost(host.id);
            },
          ),
        ),
    );
  }

  Future<void> _createGroup() async {
    final name = await showInputDialog(context, title: 'New group', hint: 'Production, Homelab…', confirmLabel: 'Create');
    if (name == null || name.trim().isEmpty || !mounted) return;
    await context.read<AppState>().addGroup(HostGroup(
          id: '',
          name: name.trim(),
          colorIndex: context.read<AppState>().groups.length % hostColorCount,
        ));
  }

  Future<void> _groupActions(HostGroup group) async {
    final app = context.read<AppState>();
    await showActionSheet(
      context,
      title: group.name,
      subtitle: '${app.hostsInGroup(group.id).length} hosts',
      actions: [
        ActionSheetItem(
          label: 'Rename group',
          icon: Icons.edit_outlined,
          onTap: () async {
            final name = await showInputDialog(context, title: 'Rename group', initialValue: group.name);
            if (name != null && name.trim().isNotEmpty) {
              await app.updateGroup(group.copyWith(name: name.trim()));
            }
          },
        ),
        ActionSheetItem(
          label: 'Delete group',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await showConfirmDialog(
              context,
              title: 'Delete ${group.name}?',
              message: 'Hosts in this group will be moved to Ungrouped. They will not be deleted.',
              confirmLabel: 'Delete group',
              destructive: true,
            );
            if (confirmed) await app.deleteGroup(group.id);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final manager = context.watch<SessionManager>();
    final c = context.colors;
    final groups = app.groups;
    final filtered = app.searchHosts(_query).where((host) {
      if (_filter == 'favorites') return host.favorite;
      if (_filter != 'all') return host.groupId == _filter;
      return true;
    }).toList();

    final activeSessions = manager.sessions.where((s) => s.isConnected).toList();
    final ungrouped = filtered.where((h) => h.groupId == null).toList();

    return Column(
      children: [
        AppTopBar(
          title: 'Hosts',
          hideTitleOnNarrow: true,
          actions: [
            CircleIconButton(
              icon: Icons.key_rounded,
              size: 40,
              tooltip: 'Keychain',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeychainScreen())),
            ),
            const SizedBox(width: 8),
            CircleIconButton(
              icon: Icons.add_rounded,
              size: 40,
              tooltip: 'New host',
              onPressed: _newHost,
            ),
          ],
        ),
        Expanded(
          child: ResponsivePage(
            maxWidth: 900,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: AppPageHeader(
                    title: 'Hosts',
                    subtitle: app.hosts.isEmpty
                        ? 'Your private server vault'
                        : '${app.countLabel()} • ${manager.connectedCount} active session${manager.connectedCount == 1 ? '' : 's'}',
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: 'Search hosts, users, tags…',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          PillChip(label: 'All', selected: _filter == 'all', onTap: () => setState(() => _filter = 'all')),
                          const SizedBox(width: 7),
                          PillChip(
                            label: 'Favorites',
                            icon: Icons.star_rounded,
                            selected: _filter == 'favorites',
                            onTap: () => setState(() => _filter = 'favorites'),
                          ),
                          for (final group in groups) ...[
                            const SizedBox(width: 7),
                            GestureDetector(
                              onLongPress: () => _groupActions(group),
                              child: PillChip(
                                label: group.name,
                                selected: _filter == group.id,
                                dotColor: HostAvatar.tints[group.colorIndex % HostAvatar.tints.length][1],
                                onTap: () => setState(() => _filter = group.id),
                              ),
                            ),
                          ],
                          const SizedBox(width: 7),
                          PillChip(label: 'Group', icon: Icons.add_rounded, dense: true, onTap: _createGroup),
                        ],
                      ),
                    ),
                  ),
                ),
                if (app.hosts.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 22),
                      child: _QuickConnectCard(
                        controller: _quick,
                        focusNode: _quickFocus,
                        onConnect: _quickConnect,
                        onNewHost: _saveQuickAsHost,
                      ),
                    ),
                  ),
                if (_query.isEmpty && _filter == 'all') ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: _HostRow(
                        host: _demoHost,
                        onTap: _openDemo,
                        onMore: _demoActions,
                        onLongPress: _demoActions,
                      ),
                    ),
                  ),
                ],
                if (filtered.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: EmptyState(
                        icon: _query.isNotEmpty || _filter != 'all' ? Icons.search_off_rounded : Icons.dns_outlined,
                        title: _query.isNotEmpty || _filter != 'all' ? 'No hosts match' : 'Add your first server',
                        description: _query.isNotEmpty || _filter != 'all'
                            ? 'Try another search, or clear the filters to see everything.'
                            : 'Store a host once and connect with one tap. Credentials stay encrypted on this device.',
                        action: SizedBox(
                          width: 260,
                          child: PrimaryButton(
                            label: 'New host',
                            icon: Icons.add_rounded,
                            onPressed: _newHost,
                          ),
                        ),

                      ),
                    ),
                  )
                else ...[
                  if (_query.isEmpty && _filter == 'all' && activeSessions.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionLabel('Active now', trailing: Text('${activeSessions.length}', style: TextStyle(color: c.tertiaryText, fontSize: 12, fontFamily: 'Manrope'))),
                            SizedBox(
                              height: 96,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: activeSessions.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 10),
                                itemBuilder: (context, index) {
                                  final session = activeSessions[index];
                                  return _ActiveSessionCard(
                                    session: session,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => TerminalScreen(session: session)),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_query.isNotEmpty)
                    ..._hostSection(context, 'Results', filtered, showIcon: false)
                  else ...[
                    for (final group in groups)
                      if ((_filter == 'all' || _filter == group.id) && app.hostsInGroup(group.id).where((h) => filtered.contains(h)).isNotEmpty)
                        ..._hostSection(context, group.name, filtered.where((h) => h.groupId == group.id).toList(),
                            onLongPressLabel: () => _groupActions(group)),
                    if (ungrouped.isNotEmpty && _filter != 'favorites')
                      ..._hostSection(context, 'Ungrouped', ungrouped),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _hostSection(
    BuildContext context,
    String title,
    List<Host> hosts, {
    bool showIcon = false,
    VoidCallback? onLongPressLabel,
  }) {
    final c = context.colors;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: GestureDetector(
            onLongPress: onLongPressLabel,
            child: SectionLabel(
              title,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${hosts.length}',
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: c.tertiaryText),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      SliverList.builder(
        itemCount: hosts.length,
        itemBuilder: (context, index) {
          final host = hosts[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _HostRow(
              host: host,
              onTap: () => _openHost(host),
              onMore: () => _showHostActions(host),
              onLongPress: () => _showHostActions(host),
            ),
          );
        },
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 14)),
    ];
  }
}

class _QuickConnectCard extends StatelessWidget {
  const _QuickConnectCard({
    required this.controller,
    required this.focusNode,
    required this.onConnect,
    required this.onNewHost,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onConnect;
  final VoidCallback onNewHost;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(icon: Icons.bolt_rounded, size: 38, background: c.brand.withValues(alpha: 0.35), foreground: c.onBrand),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quick connect', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 1),
                    Text(
                      'No need to save anything first',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onNewHost,
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                child: Text('Save host', style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 13),
          TextField(
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => onConnect(),
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'deploy@10.0.0.42:22',
              hintStyle: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 13, color: c.tertiaryText),
              prefixIcon: const Icon(Icons.terminal_rounded, size: 18),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  onPressed: onConnect,
                  style: IconButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.onAccent),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HostRow extends StatelessWidget {
  const _HostRow({
    required this.host,
    required this.onTap,
    required this.onMore,
    required this.onLongPress,
  });

  final Host host;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final manager = context.watch<SessionManager>();
    final active = manager.sessions.where((s) => s.host.id == host.id && s.isConnected).toList();
    final group = context.read<AppState>().groupById(host.groupId);
    final jump = context.read<AppState>().hostById(host.jumpHostId);
    return GestureDetector(
      onLongPress: onLongPress,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        onTap: onTap,
        child: Row(
          children: [
            HostAvatar(iconKey: host.iconKey, colorIndex: host.colorIndex, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          host.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (host.favorite) ...[
                        const SizedBox(width: 5),
                        Icon(Icons.star_rounded, size: 14, color: c.warning),
                      ],
                      if (active.isNotEmpty) ...[
                        const SizedBox(width: 7),
                        StatusDot(color: c.success, size: 7, glow: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    host.connectionLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, color: c.secondaryText, height: 1.3),
                  ),
                  if (host.tags.isNotEmpty || group != null || jump != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (jump != null) _MiniTag(label: 'via ${jump.displayName}', color: c.brand),
                        if (group != null)
                          _MiniTag(label: group.name, color: HostAvatar.tints[group.colorIndex % HostAvatar.tints.length][1]),
                        for (final tag in host.tags.take(3)) _MiniTag(label: tag),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              onPressed: onMore,
              icon: Icon(Icons.more_horiz_rounded, size: 20, color: c.tertiaryText),
              tooltip: 'Host actions',
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: (color ?? c.secondaryText).withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontFamily: 'Manrope', fontSize: 10, fontWeight: FontWeight.w600, color: color ?? c.secondaryText),
      ),
    );
  }
}

class _ActiveSessionCard extends StatelessWidget {
  const _ActiveSessionCard({required this.session, required this.onTap});
  final TerminalSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 240,
      child: AppCard(
        padding: const EdgeInsets.all(12),
        radius: 18,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                HostAvatar(iconKey: session.host.iconKey, colorIndex: session.host.colorIndex, size: 30, radius: 9),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    session.host.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                StatusDot(color: c.success, size: 7, glow: true),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              '${session.durationLabel}  •  ${session.isDemoSession ? 'demo' : 'ssh'}',
              style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.secondaryText),
            ),
            const SizedBox(height: 5),
            Container(
              height: 3,
              width: double.infinity,
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.7,
                child: Container(decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(99))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
