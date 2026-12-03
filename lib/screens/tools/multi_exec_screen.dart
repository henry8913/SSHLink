import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/pro/pro_gate.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/host.dart';
import '../../ssh/session_manager.dart';

class MultiExecScreen extends StatefulWidget {
  const MultiExecScreen({super.key, this.initialHostId});

  final String? initialHostId;

  @override
  State<MultiExecScreen> createState() => _MultiExecScreenState();
}

class _MultiExecResult {
  _MultiExecResult();

  bool running = true;
  String? output;
  String? error;
  Duration? duration;

  bool get failed => error != null;
}

class _MultiExecScreenState extends State<MultiExecScreen> {
  final _command = TextEditingController(text: 'uptime');
  final Set<String> _selected = <String>{};
  final Map<String, _MultiExecResult> _results = <String, _MultiExecResult>{};
  bool _running = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialHostId != null) _selected.add(widget.initialHostId!);
  }

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final command = _command.text.trim();
    if (command.isEmpty || _selected.isEmpty || _running) return;
    final app = context.read<AppState>();
    final manager = context.read<SessionManager>();
    final hosts = <Host>[
      for (final host in app.hosts)
        if (_selected.contains(host.id)) host,
      if (_selected.contains(SessionManager.demoHost.id))
        SessionManager.demoHost,
    ];
    setState(() {
      _running = true;
      _results.clear();
      for (final host in hosts) {
        _results[host.id] = _MultiExecResult();
      }
    });

    await Future.wait(
      hosts.map((host) async {
        final started = DateTime.now();
        try {
          String output;
          if (host.id == SessionManager.demoHost.id) {
            await Future<void>.delayed(const Duration(milliseconds: 350));
            output =
                'demo@sshlink-demo:~\$ $command\n'
                '[demo] command simulated on the sandbox\n'
                'Linux sshlink-demo 6.8.0-sshlink aarch64\n'
                ' 09:41:00 up 3 days, 4:20, 1 user, load average: 0.14, 0.12, 0.09';
          } else {
            final session = await manager.ensureConnected(host);
            output = await session.runCommand(
              command,
              timeout: const Duration(seconds: 45),
            );
          }
          if (!mounted) return;
          setState(() {
            final result = _results[host.id]!;
            result
              ..running = false
              ..output = output.trim().isEmpty ? '(no output)' : output
              ..duration = DateTime.now().difference(started);
          });
        } catch (error) {
          if (!mounted) return;
          setState(() {
            final result = _results[host.id]!;
            result
              ..running = false
              ..error = '$error'
              ..duration = DateTime.now().difference(started);
          });
        }
      }),
    );
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final hosts = <Host>[...app.hosts, SessionManager.demoHost];

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'Multi-exec',
              subtitle: 'Run one command on many hosts',
              leading: const BackButtonCircle(),
              actions: [
                CircleIconButton(
                  icon: Icons.play_arrow_rounded,
                  size: 40,
                  tooltip: 'Run on selected hosts',
                  onPressed: _running || _selected.isEmpty ? null : _run,
                ),
              ],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 900,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const AppPageHeader(
                      title: 'One command, many servers',
                      subtitle: 'Output stays on this device. Sessions open in the background when needed.',
                      compact: true,
                    ),
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            controller: _command,
                            label: 'Command',
                            hint: 'uptime',
                            monospace: true,
                            onSubmitted: (_) => _run(),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final sample in const [
                                'uptime',
                                'df -h',
                                'free -h',
                                'systemctl --failed',
                                'docker ps',
                              ])
                                PillChip(
                                  label: sample,
                                  dense: true,
                                  onTap: _running
                                      ? null
                                      : () => setState(
                                          () => _command.text = sample,
                                        ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          PrimaryButton(
                            label: _running
                                ? 'Running…'
                                : 'Run on ${_selected.length} host${_selected.length == 1 ? '' : 's'}',
                            icon: Icons.bolt_rounded,
                            height: 48,
                            onPressed: _running || _selected.isEmpty
                                ? null
                                : _run,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(child: SectionLabel('Targets')),
                        TextButton(
                          onPressed: _running
                              ? null
                              : () => setState(() {
                                  if (_selected.length == hosts.length) {
                                    _selected.clear();
                                  } else {
                                    _selected
                                      ..clear()
                                      ..addAll(hosts.map((host) => host.id));
                                  }
                                }),
                          child: Text(
                            _selected.length == hosts.length
                                ? 'Clear'
                                : 'Select all',
                          ),
                        ),
                      ],
                    ),
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (
                            var index = 0;
                            index < hosts.length;
                            index++
                          ) ...[
                            _HostCheckRow(
                              host: hosts[index],
                              selected: _selected.contains(hosts[index].id),
                              enabled: !_running,
                              onChanged: (value) => setState(() {
                                if (value) {
                                  _selected.add(hosts[index].id);
                                } else {
                                  _selected.remove(hosts[index].id);
                                }
                              }),
                            ),
                            if (index != hosts.length - 1)
                              const AppDivider(indent: 62),
                          ],
                        ],
                      ),
                    ),
                    if (_results.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const SectionLabel('Output'),
                      for (final entry in _results.entries) ...[
                        _ResultCard(
                          host:
                              hosts
                                  .where((host) => host.id == entry.key)
                                  .firstOrNull ??
                              SessionManager.demoHost,
                          result: entry.value,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                    const SizedBox(height: 16),
                    InfoBanner(
                      text: hasPro(context)
                          ? 'Multi-exec is a Pro tool. Commands run through a separate SSH channel, so your interactive terminal stays untouched.'
                          : 'Multi-exec is part of SSHLink Pro.',
                      icon: Icons.dynamic_feed_outlined,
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

class _HostCheckRow extends StatelessWidget {
  const _HostCheckRow({
    required this.host,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final Host host;
  final bool selected;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: enabled ? () => onChanged(!selected) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
        child: Row(
          children: [
            HostAvatar(
              iconKey: host.iconKey,
              colorIndex: host.colorIndex,
              size: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    host.displayName,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.primaryText,
                    ),
                  ),
                  Text(
                    host.connectionLine,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11.5,
                      color: c.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Checkbox(
              value: selected,
              onChanged: enabled ? (value) => onChanged(value ?? false) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.host, required this.result});

  final Host host;
  final _MultiExecResult result;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HostAvatar(
                iconKey: host.iconKey,
                colorIndex: host.colorIndex,
                size: 30,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  host.displayName,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.primaryText,
                  ),
                ),
              ),
              if (result.running)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.brand,
                  ),
                )
              else
                Text(
                  result.failed
                      ? 'Failed'
                      : '${result.duration?.inMilliseconds ?? 0} ms',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: result.failed ? c.danger : c.success,
                  ),
                ),
            ],
          ),
          if (!result.running) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: c.primaryText.withValues(alpha: 0.07),
                ),
              ),
              child: SelectableText(
                result.failed ? result.error! : (result.output ?? ''),
                style: TextStyle(
                  fontFamily: 'Menlo',
                  fontSize: 11,
                  height: 1.45,
                  color: result.failed ? c.danger : c.primaryText,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
