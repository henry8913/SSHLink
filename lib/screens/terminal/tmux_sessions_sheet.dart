import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../ssh/terminal_session.dart';

Future<void> showTmuxSessions(BuildContext context, TerminalSession session) {
  return showAppSheet<void>(
    context,
    expand: true,
    builder: (_) => _TmuxSessionsSheet(session: session),
  );
}

class _TmuxSessionsSheet extends StatefulWidget {
  const _TmuxSessionsSheet({required this.session});

  final TerminalSession session;

  @override
  State<_TmuxSessionsSheet> createState() => _TmuxSessionsSheetState();
}

class _TmuxSessionsSheetState extends State<_TmuxSessionsSheet> {
  List<TmuxSessionInfo> _sessions = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sessions = await widget.session.tmuxSessions();
      if (!mounted) return;
      setState(() => _sessions = sessions);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _newSession() async {
    final name = await showInputDialog(
      context,
      title: 'New tmux session',
      message: 'Letters, numbers, dashes and underscores.',
      hint: 'work',
      confirmLabel: 'Create',
    );
    if (name == null || name.trim().isEmpty) return;
    final clean = name.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
    await widget.session.newTmuxSession(clean);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _kill(TmuxSessionInfo session) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Kill ${session.name}?',
      message: 'Every process running in this tmux session will be terminated.',
      confirmLabel: 'Kill session',
      destructive: true,
    );
    if (!confirmed) return;
    await widget.session.killTmuxSession(session.name);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'tmux sessions',
          subtitle: widget.session.host.displayName,
          onClose: () => Navigator.pop(context),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: InfoBanner(text: 'Could not read tmux sessions: $_error', icon: Icons.error_outline_rounded),
          )
        else if (_sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: InfoBanner(
              text: widget.session.isDemoSession
                  ? 'tmux sessions are available on a real SSH host.'
                  : 'No tmux sessions yet. Create one to keep work alive across reconnects.',
              icon: Icons.layers_outlined,
            ),
          )
        else
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              itemCount: _sessions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final session = _sessions[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    await widget.session.attachTmuxSession(session.name);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.layers_rounded, size: 18, color: c.primaryText),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                session.name,
                                style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12.5, fontWeight: FontWeight.w600, color: c.primaryText),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${session.windows} window${session.windows == 1 ? '' : 's'}'
                                '${session.attached ? ' · attached' : ''}'
                                '${session.created != null ? ' · since ${_time(session.created!)}' : ''}',
                                style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.secondaryText),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Kill session',
                          icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.tertiaryText),
                          onPressed: () => _kill(session),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          child: Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Refresh',
                  icon: Icons.refresh_rounded,
                  onPressed: _loading ? null : _load,
                  height: 46,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: 'New session',
                  icon: Icons.add_rounded,
                  onPressed: _newSession,
                  height: 46,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _time(int epochSeconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(epochSeconds * 1000);
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    return '${diff.inMinutes}m';
  }
}
