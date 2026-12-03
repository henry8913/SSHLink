import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../ssh/session_manager.dart';
import '../../ssh/terminal_session.dart';
import '../../core/pro/pro_gate.dart';
import '../dashboard/dashboard_screen.dart';
import '../sftp/sftp_screen.dart';
import '../tools/multi_exec_screen.dart';
import '../terminal/terminal_screen.dart';

class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key, this.onBrowseHosts});
  final VoidCallback? onBrowseHosts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final manager = context.watch<SessionManager>();
    final app = context.watch<AppState>();
    final sessions = manager.sessions;
    final recent = app.recentlyUsed(limit: 5);

    return Column(
      children: [
        AppTopBar(
          title: 'Sessions',
          hideTitleOnNarrow: true,
          actions: [
            CircleIconButton(
              icon: Icons.terminal_rounded,
              size: 40,
              tooltip: 'Demo session',
              onPressed: () {
                final session = manager.openDemo();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
              },
            ),
            const SizedBox(width: 8),
            CircleIconButton(
              icon: Icons.add_rounded,
              size: 40,
              tooltip: 'New session',
              onPressed: () {
                if (app.hosts.isEmpty) {
                  onBrowseHosts?.call();
                } else {
                  onBrowseHosts?.call();
                }
              },
            ),
          ],
        ),
        Expanded(
          child: ResponsivePage(
            maxWidth: 860,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                AppPageHeader(
                  title: 'Sessions',
                  subtitle: sessions.isEmpty
                      ? 'Open terminals live here'
                      : '${sessions.length} open • ${manager.connectedCount} connected',
                ),
                if (sessions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: EmptyState(
                      icon: Icons.terminal_rounded,
                      title: 'No open sessions',
                      description: 'Pick a host to start a terminal, or explore the app with a safe local demo. Tabs stay alive while you browse.',
                      action: SizedBox(
                        width: 260,
                        child: PrimaryButton(
                          label: 'Browse hosts',
                          icon: Icons.dns_rounded,
                          onPressed: onBrowseHosts,
                        ),
                      ),
                      secondary: TextButton(
                        onPressed: () {
                          final session = manager.openDemo();
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
                        },
                        child: Text(
                          'Open demo session',
                          style: TextStyle(fontFamily: 'Manrope', color: c.secondaryText, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  )
                else ...[
                  const SectionLabel('Open'),
                  for (final session in sessions) ...[
                    _SessionCard(
                      session: session,
                      onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session))),
                      onSftp: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SftpScreen(session: session))),
                      onClose: () => manager.close(session.id),
                      onReconnect: () => manager.reconnect(session.id),
                      onNewWindow: () async {
                        final next = session.isDemoSession
                            ? manager.openDemo(forceNew: true)
                            : await manager.openHost(session.host, forceNew: true);
                        if (!context.mounted) return;
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: next)));
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                const SizedBox(height: 20),
                const SectionLabel('Pro tools'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Multi-exec',
                        subtitle: 'Run one command on several hosts',
                        valueLabel: 'Open',
                        icon: Icons.dynamic_feed_outlined,
                        onTap: () async {
                          final unlocked = await requirePro(context, feature: 'multi-exec');
                          if (!unlocked || !context.mounted) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const MultiExecScreen()),
                          );
                        },
                      ),
                      AppSelectRow<String>(
                        title: 'Server dashboard',
                        subtitle: 'CPU, memory, disk, services and Docker',
                        valueLabel: 'Open',
                        icon: Icons.monitor_heart_outlined,
                        divider: false,
                        onTap: () async {
                          final unlocked = await requirePro(context, feature: 'server dashboard');
                          if (!unlocked || !context.mounted) return;
                          final value = await showOptionSheet<String>(
                            context,
                            title: 'Server dashboard',
                            subtitle: 'Choose a host',
                            options: [
                              for (final host in app.hosts)
                                (value: host.id, label: host.displayName, subtitle: host.connectionLine, icon: HostAvatar.iconFor(host.iconKey)),
                              (value: 'demo', label: 'Demo sandbox', subtitle: 'Simulated metrics', icon: Icons.science_outlined),
                            ],
                          );
                          if (value == null || !context.mounted) return;
                          final manager = context.read<SessionManager>();
                          TerminalSession session;
                          if (value == 'demo') {
                            session = manager.openDemo();
                          } else {
                            final host = app.hostById(value);
                            if (host == null) return;
                            try {
                              session = await manager.ensureConnected(host);
                            } catch (error) {
                              if (context.mounted) showToast(context, '$error', icon: Icons.error_outline_rounded, error: true);
                              return;
                            }
                          }
                          if (!context.mounted) return;
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashboardScreen(session: session)));
                        },
                      ),
                    ],
                  ),
                ),
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  SectionLabel('Recently used', trailing: Text('${recent.length}', style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: c.tertiaryText))),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < recent.length; i++) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final session = await manager.openHost(recent[i]);
                              if (!context.mounted) return;
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  HostAvatar(
                                    iconKey: recent[i].iconKey,
                                    colorIndex: recent[i].colorIndex,
                                    size: 34,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(recent[i].displayName, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
                                        Text(
                                          recent[i].connectionLine,
                                          style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: c.secondaryText),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.arrow_outward_rounded, size: 17, color: c.tertiaryText),
                                ],
                              ),
                            ),
                          ),
                          if (i != recent.length - 1) const AppDivider(indent: 45),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.onOpen,
    required this.onSftp,
    required this.onClose,
    required this.onReconnect,
    required this.onNewWindow,
  });

  final TerminalSession session;
  final VoidCallback onOpen;
  final VoidCallback onSftp;
  final VoidCallback onClose;
  final VoidCallback onReconnect;
  final VoidCallback onNewWindow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final connected = session.isConnected;
    final statusColor = switch (session.status) {
      SessionStatus.connected => c.success,
      SessionStatus.connecting || SessionStatus.authenticating || SessionStatus.verifyingHost => c.warning,
      SessionStatus.failed => c.danger,
      _ => c.tertiaryText,
    };
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      onTap: onOpen,
      child: Row(
        children: [
          HostAvatar(iconKey: session.host.iconKey, colorIndex: session.host.colorIndex, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        session.host.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 7),
                    StatusDot(color: statusColor, size: 7, glow: connected),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  session.statusLabel +
                      (session.isConnected ? '  •  ${session.durationLabel}' : '') +
                      (session.isDemoSession ? '  •  sandbox' : ''),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText),
                ),
                if (session.errorMessage != null && !connected) ...[
                  const SizedBox(height: 3),
                  Text(
                    session.errorMessage!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.danger),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, size: 20, color: c.tertiaryText),
            tooltip: 'Session actions',
            onSelected: (value) {
              switch (value) {
                case 'new':
                  onNewWindow();
                case 'sftp':
                  onSftp();
                case 'reconnect':
                  onReconnect();
                case 'close':
                  onClose();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'new', child: Text('New window')),
              const PopupMenuItem(value: 'sftp', child: Text('Browse files')),
              if (!connected) const PopupMenuItem(value: 'reconnect', child: Text('Reconnect')),
              const PopupMenuItem(value: 'close', child: Text('Close session')),
            ],
          ),
        ],
      ),
    );
  }
}
