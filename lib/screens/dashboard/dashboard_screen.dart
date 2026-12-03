import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/ui.dart';
import '../../ssh/server_metrics.dart';
import '../../ssh/terminal_session.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.session});

  final TerminalSession session;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ServerMetrics? _metrics;
  String? _error;
  bool _refreshing = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _refresh();
    _ticker = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && !_refreshing) _refresh();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    if (mounted) setState(() => _error = null);
    try {
      if (widget.session.isDemoSession) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (mounted) setState(() => _metrics = ServerMetrics.demo());
        return;
      }
      if (!widget.session.isConnected) {
        throw StateError(
          'Connect to ${widget.session.host.displayName} to read metrics.',
        );
      }
      final output = await widget.session.runCommand(buildMetricsCommand());
      if (mounted) setState(() => _metrics = ServerMetrics.parse(output));
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _connect() async {
    await widget.session.connect();
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final metrics = _metrics;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'Server dashboard',
              subtitle: widget.session.host.displayName,
              leading: const BackButtonCircle(),
              actions: [
                CircleIconButton(
                  icon: Icons.refresh_rounded,
                  size: 40,
                  tooltip: 'Refresh metrics',
                  onPressed: _refreshing ? null : _refresh,
                ),
              ],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 980,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    _HeaderCard(session: widget.session, metrics: metrics),
                    if (widget.session.isDemoSession) ...[
                      const SizedBox(height: 12),
                      const InfoBanner(
                        text: 'The demo dashboard is simulated. Connect a real Linux or macOS host to read live values.',
                        icon: Icons.science_outlined,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      InfoBanner(
                        text: _error!,
                        icon: Icons.error_outline_rounded,
                        tone: BannerTone.warning,
                      ),
                      if (!widget.session.isConnected &&
                          !widget.session.isDemoSession) ...[
                        const SizedBox(height: 10),
                        PrimaryButton(
                          label: 'Connect',
                          icon: Icons.power_settings_new_rounded,
                          onPressed: _connect,
                        ),
                      ],
                    ],
                    if (metrics == null && _error == null) ...[
                      const SizedBox(height: 22),
                      const Center(
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ],
                    if (metrics != null) ...[
                      const SizedBox(height: 20),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 760
                              ? 4
                              : constraints.maxWidth >= 500
                              ? 2
                              : 1;
                          final width =
                              (constraints.maxWidth - (columns - 1) * 10) /
                              columns;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.speed_rounded,
                                  label: 'CPU',
                                  value: metrics.load1 == null
                                      ? '—'
                                      : metrics.load1!.toStringAsFixed(2),
                                  caption: metrics.cpuSummary,
                                  percent: null,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.memory_rounded,
                                  label: 'Memory',
                                  value: metrics.memoryPercent == null
                                      ? '—'
                                      : '${metrics.memoryPercent!.round()}%',
                                  caption: metrics.memoryTotalKb == null
                                      ? '—'
                                      : '${_mb(metrics.memoryUsedKb)} of ${_mb(metrics.memoryTotalKb)}',
                                  percent: metrics.memoryPercent,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.storage_rounded,
                                  label: 'Disk /',
                                  value: metrics.diskPercent == null
                                      ? '—'
                                      : '${metrics.diskPercent!.round()}%',
                                  caption: metrics.diskTotalKb == null
                                      ? '—'
                                      : '${_gb(metrics.diskUsedKb)} of ${_gb(metrics.diskTotalKb)}',
                                  percent: metrics.diskPercent,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.monitor_heart_outlined,
                                  label: 'Services',
                                  value: metrics.failedServices == null
                                      ? '—'
                                      : metrics.failedServices == 0
                                      ? 'Healthy'
                                      : '${metrics.failedServices} failed',
                                  caption:
                                      metrics.uptimeText ?? 'Uptime unknown',
                                  percent: null,
                                  warning: (metrics.failedServices ?? 0) > 0,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      SectionLabel(metrics.hasDocker ? 'Docker' : 'Processes'),
                      if (metrics.hasDocker) ...[
                        for (final container in metrics.dockerContainers) ...[
                          _ContainerRow(container: container),
                          const SizedBox(height: 8),
                        ],
                        const SizedBox(height: 10),
                        const SectionLabel('Top processes'),
                      ],
                      AppCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: metrics.processes.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  'No process data available.',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 12.5,
                                    color: c.secondaryText,
                                  ),
                                ),
                              )
                            : Column(
                                children: [
                                  for (
                                    var index = 0;
                                    index < metrics.processes.length;
                                    index++
                                  ) ...[
                                    _ProcessRow(
                                      process: metrics.processes[index],
                                    ),
                                    if (index != metrics.processes.length - 1)
                                      const AppDivider(indent: 14),
                                  ],
                                ],
                              ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Updated ${_time(metrics.collectedAt)} · refreshes every 12 seconds',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 10.5,
                          color: c.tertiaryText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _mb(int? kb) =>
      kb == null ? '—' : '${(kb / 1024).toStringAsFixed(1)} MB';
  static String _gb(int? kb) =>
      kb == null ? '—' : '${(kb / 1024 / 1024).toStringAsFixed(1)} GB';
  static String _time(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.session, required this.metrics});

  final TerminalSession session;
  final ServerMetrics? metrics;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          HostAvatar(
            iconKey: session.host.iconKey,
            colorIndex: session.host.colorIndex,
            size: 48,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.host.displayName,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  session.host.connectionLine,
                  style: TextStyle(
                    fontFamily: 'Menlo',
                    fontSize: 11,
                    color: c.secondaryText,
                  ),
                ),
                if (metrics?.uptimeText != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Up ${metrics!.uptimeText}',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11,
                      color: c.tertiaryText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          StatusDot(
            color: session.isConnected ? c.success : c.tertiaryText,
            size: 7,
            glow: session.isConnected,
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
    required this.percent,
    this.warning = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String caption;
  final double? percent;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = warning ? c.danger : c.primaryText;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(icon: icon, size: 30, radius: 9),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: c.secondaryText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10.5,
              color: c.tertiaryText,
            ),
          ),
          if (percent != null) ...[
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (percent! / 100).clamp(0, 1),
                minHeight: 5,
                backgroundColor: c.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(
                  warning ? c.danger : c.brand,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContainerRow extends StatelessWidget {
  const _ContainerRow({required this.container});

  final DockerContainer container;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final healthy = container.status.toLowerCase().contains('up');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          AppIconTile(icon: Icons.inventory_2_outlined, size: 34, radius: 10),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  container.name,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.primaryText,
                  ),
                ),
                Text(
                  container.image,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Menlo',
                    fontSize: 10.5,
                    color: c.tertiaryText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            container.status,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: healthy ? c.success : c.warning,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProcessRow extends StatelessWidget {
  const _ProcessRow({required this.process});

  final ProcessInfo process;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
      child: Row(
        children: [
          SizedBox(
            width: 58,
            child: Text(
              '${process.cpuPercent.toStringAsFixed(1)}%',
              style: TextStyle(
                fontFamily: 'Menlo',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: process.cpuPercent > 50 ? c.danger : c.primaryText,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${process.memPercent.toStringAsFixed(1)}%',
              style: TextStyle(
                fontFamily: 'Menlo',
                fontSize: 10.5,
                color: c.secondaryText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              process.command,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Menlo',
                fontSize: 10.5,
                color: c.primaryText,
              ),
            ),
          ),
          Text(
            '#${process.pid}',
            style: TextStyle(
              fontFamily: 'Menlo',
              fontSize: 9.5,
              color: c.tertiaryText,
            ),
          ),
        ],
      ),
    );
  }
}
