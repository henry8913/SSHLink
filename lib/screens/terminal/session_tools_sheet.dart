import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/snippet.dart';
import '../../ssh/terminal_session.dart';

Future<void> showSessionTools(BuildContext context, TerminalSession session) {
  return showAppSheet<void>(
    context,
    expand: true,
    builder: (_) => _SessionTools(session: session),
  );
}

class _SessionTools extends StatefulWidget {
  const _SessionTools({required this.session});
  final TerminalSession session;

  @override
  State<_SessionTools> createState() => _SessionToolsState();
}

class _SessionToolsState extends State<_SessionTools> {
  int _tab = 0;
  String _query = '';
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  TerminalSession get session => widget.session;

  void _send(String command) {
    session.sendCommand(command);
    Navigator.of(context).pop();
    showToast(context, 'Sent to ${session.host.displayName}', icon: Icons.arrow_upward_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Column(
      children: [
        SheetHeader(
          title: 'Session tools',
          subtitle: session.host.connectionLine,
          onClose: () => Navigator.pop(context),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: AppSegmented<int>(
            values: const [0, 1, 2],
            selected: _tab,
            labelBuilder: (value) => switch (value) {
              0 => 'Snippets',
              1 => 'History',
              _ => 'Theme',
            },
            onChanged: (value) => setState(() => _tab = value),
          ),
        ),
        if (_tab != 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: _tab == 0 ? 'Search snippets…' : 'Search history…',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ),
        Expanded(
          child: switch (_tab) {
            0 => _buildSnippets(app),
            1 => _buildHistory(app),
            _ => _buildTheme(app),
          },
        ),
      ],
    );
  }

  Widget _buildSnippets(AppState app) {
    final c = context.colors;
    final q = _query.toLowerCase();
    final snippets = app.snippets.where((s) {
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) || s.command.toLowerCase().contains(q) || s.tags.any((t) => t.contains(q));
    }).toList()
      ..sort((a, b) => (b.favorite ? 1 : 0).compareTo(a.favorite ? 1 : 0));
    if (snippets.isEmpty) {
      return const EmptyState(
        icon: Icons.bolt_outlined,
        title: 'No snippets',
        description: 'Save commands from the Snippets tab and run them here with one tap.',
        compact: true,
      );
    }
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: snippets.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final Snippet snippet = snippets[index];
        return AppCard(
          padding: const EdgeInsets.all(12),
          radius: 16,
          shadow: false,
          border: true,
          onTap: () => _send(snippet.render(
            hostLabel: session.host.displayName,
            hostname: session.host.address,
            username: session.host.username,
            port: session.host.port,
            environment: session.host.environment,
          )),
          child: Row(
            children: [
              AppIconTile(icon: Icons.code_rounded, size: 34, radius: 10, background: c.brand.withValues(alpha: 0.3), foreground: c.onBrand),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(snippet.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5)),
                    const SizedBox(height: 2),
                    Text(
                      snippet.command,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, color: c.secondaryText),
                    ),
                  ],
                ),
              ),
              Icon(Icons.play_arrow_rounded, size: 18, color: c.primaryText),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistory(AppState app) {
    final c = context.colors;
    final q = _query.toLowerCase();
    final entries = app.history.where((entry) {
      if (q.isEmpty) return true;
      return entry.command.toLowerCase().contains(q);
    }).take(100).toList();
    if (entries.isEmpty) {
      return const EmptyState(
        icon: Icons.history_rounded,
        title: 'No history yet',
        description: 'Commands you type are collected here. Tap one to run it again.',
        compact: true,
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
          child: Row(
            children: [
              Text(
                '${entries.length} commands',
                style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.tertiaryText),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => app.clearHistory(),
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                child: Text('Clear', style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final own = entry.hostId == session.host.id;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _send(entry.command),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.separator),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: own ? c.success : c.tertiaryText,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.command,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, height: 1.4, color: c.primaryText),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${entry.hostLabel.isEmpty ? 'local' : entry.hostLabel} · ${_timeAgo(entry.at)}',
                              style: TextStyle(fontFamily: 'Manrope', fontSize: 10, color: c.tertiaryText),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.play_arrow_rounded, size: 16, color: c.tertiaryText),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTheme(AppState app) {
    final c = context.colors;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const SectionLabel('Theme'),
        for (final palette in TerminalPalette.choices(Theme.of(context).brightness))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(10),
              radius: 14,
              shadow: false,
              border: true,
              color: session.paletteId == palette.id ? c.surfaceAlt : c.surface,
              onTap: () {
                session.updateAppearance(palette: palette.id);
                setState(() {});
              },
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 34,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: palette.theme.background, borderRadius: BorderRadius.circular(8)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(width: 22, height: 3.5, decoration: BoxDecoration(color: palette.theme.green, borderRadius: BorderRadius.circular(2))),
                        const SizedBox(height: 3),
                        Container(width: 15, height: 3.5, decoration: BoxDecoration(color: palette.theme.blue, borderRadius: BorderRadius.circular(2))),
                        const SizedBox(height: 3),
                        Container(width: 19, height: 3.5, decoration: BoxDecoration(color: palette.theme.yellow, borderRadius: BorderRadius.circular(2))),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(palette.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5))),
                  if (session.paletteId == palette.id) Icon(Icons.check_circle_rounded, size: 18, color: c.primaryText),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        const SectionLabel('Text size'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          shadow: false,
          border: true,
          child: Row(
            children: [
              const Text('A', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11)),
              Expanded(
                child: Slider(
                  value: session.fontSize,
                  min: 9,
                  max: 22,
                  divisions: 13,
                  label: '${session.fontSize.round()}',
                  onChanged: (value) {
                    session.updateAppearance(size: value);
                    setState(() {});
                  },
                ),
              ),
              const Text('A', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 20)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SectionLabel('Session'),
        AppCard(
          padding: const EdgeInsets.all(14),
          shadow: false,
          border: true,
          child: Column(
            children: [
              _InfoRow(label: 'Host', value: session.host.connectionLine),
              const SizedBox(height: 8),
              _InfoRow(label: 'Status', value: session.statusLabel),
              const SizedBox(height: 8),
              _InfoRow(label: 'Duration', value: session.durationLabel.isEmpty ? '—' : session.durationLabel),
              const SizedBox(height: 8),
              _InfoRow(label: 'Traffic', value: '${_bytes(session.bytesIn)} in / ${_bytes(session.bytesOut)} out'),
              if (session.isDemoSession) ...[
                const SizedBox(height: 8),
                _InfoRow(label: 'Mode', value: 'Demo sandbox'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _bytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  static String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        SizedBox(
          width: 74,
          child: Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.tertiaryText, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: c.primaryText),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
