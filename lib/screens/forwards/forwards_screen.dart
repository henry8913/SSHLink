import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/forward_rule.dart';
import '../../ssh/forward_manager.dart';
import '../../ssh/terminal_session.dart';
import 'forward_editor_screen.dart';

class ForwardsScreen extends StatefulWidget {
  const ForwardsScreen({super.key, required this.session});
  final TerminalSession session;

  @override
  State<ForwardsScreen> createState() => _ForwardsScreenState();
}

class _ForwardsScreenState extends State<ForwardsScreen> {
  ForwardManager? _manager;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    if (widget.session.client != null) {
      _manager = widget.session.requireForwardManager();
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _toggle(ForwardRule rule, bool start) async {
    final manager = _manager;
    if (manager == null) {
      if (mounted) showToast(context, 'Connect to the host first', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    if (start) {
      try {
        await manager.start(rule, onError: (message) {
          if (mounted) showToast(context, message, icon: Icons.error_outline_rounded, error: true);
        });
      } catch (_) {
        // The error is surfaced through onError.
      }
    } else {
      await manager.stop(rule.id);
    }
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ForwardEditorScreen(session: widget.session),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _edit(ForwardRule rule) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ForwardEditorScreen(session: widget.session, rule: rule),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final rules = app.forwardsForHost(widget.session.host.id);
    final manager = _manager;
    final connected = widget.session.isConnected && !widget.session.isDemoSession;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'Port forwarding',
              subtitle: widget.session.host.displayName,
              leading: const BackButtonCircle(),
              actions: [
                CircleIconButton(icon: Icons.add_rounded, size: 40, tooltip: 'New rule', onPressed: connected ? _add : null),
              ],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 760,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    AppPageHeader(
                      title: 'Tunnels',
                      subtitle: '${rules.length} rule${rules.length == 1 ? '' : 's'} for this host',
                      compact: true,
                    ),
                    if (!connected)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: const InfoBanner(
                          text: 'Tunnels can be configured offline, but the SSH session must be connected before they can run.',
                          icon: Icons.info_outline_rounded,
                          tone: BannerTone.warning,
                        ),
                      ),
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              AppIconTile(icon: Icons.alt_route_rounded, size: 38, background: c.brand.withValues(alpha: 0.3), foreground: c.onBrand),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Forward anything', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Expose a database, a web UI or route traffic through a SOCKS5 proxy.',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, fontSize: 11.5, height: 1.4),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: const [
                              PillChip(label: 'Local -L', dense: true),
                              PillChip(label: 'Remote -R', dense: true),
                              PillChip(label: 'SOCKS5 -D', dense: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (rules.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: EmptyState(
                          icon: Icons.alt_route_rounded,
                          title: 'No tunnels yet',
                          description: 'Create a local forward for 127.0.0.1:5432, a remote forward for a local dev server, or a dynamic SOCKS5 proxy.',
                          action: SizedBox(
                            width: 240,
                            child: PrimaryButton(label: 'New forwarding rule', icon: Icons.add_rounded, onPressed: connected ? _add : null),
                          ),
                        ),
                      )
                    else ...[
                      const SectionLabel('Rules'),
                      for (final rule in rules) ...[
                        _ForwardCard(
                          rule: rule,
                          runtime: manager?.runtimeFor(rule.id),
                          enabled: connected,
                          onToggle: (value) => _toggle(rule, value),
                          onEdit: () => _edit(rule),
                          onDelete: () async {
                            final confirmed = await showConfirmDialog(
                              context,
                              title: 'Delete tunnel?',
                              message: '"${rule.name}" will be removed. Stop it first if it is running.',
                              confirmLabel: 'Delete',
                              destructive: true,
                            );
                            if (!confirmed) return;
                            await manager?.stop(rule.id);
                            if (!context.mounted) return;
                            await context.read<AppState>().deleteForward(rule.id);
                            if (mounted) setState(() {});
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                    const SizedBox(height: 20),
                    InfoBanner(
                      text: _forwardTip(manager),
                      icon: Icons.lightbulb_outline_rounded,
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

  static String _forwardTip(ForwardManager? manager) {
    final count = manager?.runtimes.length ?? 0;
    if (count == 0) {
      return 'Local forwards listen on this device. Remote forwards listen on the server. Dynamic forwards start a SOCKS5 server on this device.';
    }
    return '$count tunnel${count == 1 ? '' : 's'} running. Bound ports stay open while the session is connected.';
  }
}

class _ForwardCard extends StatelessWidget {
  const _ForwardCard({
    required this.rule,
    required this.runtime,
    required this.enabled,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final ForwardRule rule;
  final ForwardRuntime? runtime;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final running = runtime?.isRunning ?? false;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(
                icon: switch (rule.type) {
                  ForwardType.local => Icons.arrow_forward_rounded,
                  ForwardType.remote => Icons.arrow_back_rounded,
                  ForwardType.dynamic => Icons.hub_outlined,
                },
                size: 38,
                radius: 12,
                background: running ? c.brand.withValues(alpha: 0.3) : c.surfaceAlt,
                foreground: running ? c.onBrand : c.primaryText,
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
                            rule.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (running) StatusDot(color: c.success, size: 6, glow: true),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      rule.summary,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, color: c.secondaryText),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Switch(value: running, onChanged: enabled ? onToggle : null),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, size: 19, color: c.tertiaryText),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit rule')),
                  PopupMenuItem(value: 'delete', child: Text('Delete rule')),
                ],
              ),
            ],
          ),
          if (running) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(9)),
              child: Row(
                children: [
                  Text(
                    'LISTENING',
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.7, color: c.success),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${runtime!.boundHost}:${runtime!.boundPort}',
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, color: c.primaryText),
                    ),
                  ),
                  Text(
                    '${runtime!.connections} conn · ${_bytes(runtime!.bytes)}',
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, color: c.tertiaryText),
                  ),
                ],
              ),
            ),
          ],
          if (runtime?.error != null) ...[
            const SizedBox(height: 8),
            Text(
              runtime!.error!,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.danger),
            ),
          ],
        ],
      ),
    );
  }

  static String _bytes(int bytes) {
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)}K';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)}M';
  }
}
