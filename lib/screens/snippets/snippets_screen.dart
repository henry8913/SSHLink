import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/snippet.dart';
import '../../ssh/session_manager.dart';
import '../../ssh/terminal_session.dart';
import '../terminal/terminal_screen.dart';
import 'snippet_editor_screen.dart';

class SnippetsScreen extends StatefulWidget {
  const SnippetsScreen({super.key});

  @override
  State<SnippetsScreen> createState() => _SnippetsScreenState();
}

class _SnippetsScreenState extends State<SnippetsScreen> {
  final TextEditingController _search = TextEditingController();
  String _tag = 'all';
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _runSnippet(Snippet snippet, {TerminalSession? session}) async {
    final manager = context.read<SessionManager>();
    final target = session ?? manager.active;
    if (target == null || !target.isConnected) {
      final connected = manager.sessions.where((s) => s.isConnected).toList();
      if (connected.isEmpty) {
        showToast(context, 'Open a session before running a snippet', icon: Icons.info_outline_rounded, error: true);
        return;
      }
      final selected = await showOptionSheet<TerminalSession>(
        context,
        title: 'Run on…',
        options: [
          for (final item in connected)
            (
              value: item,
              label: item.host.displayName,
              subtitle: item.statusLabel,
              icon: Icons.terminal_rounded,
            ),
        ],
      );
      if (selected == null) return;
      final command = snippet.render(
        hostLabel: selected.host.displayName,
        hostname: selected.host.address,
        username: selected.host.username,
        port: selected.host.port,
        environment: selected.host.environment,
      );
      selected.sendCommand(command);
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: selected)));
      return;
    }
    final command = snippet.render(
      hostLabel: target.host.displayName,
      hostname: target.host.address,
      username: target.host.username,
      port: target.host.port,
      environment: target.host.environment,
    );
    target.sendCommand(command);
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: target)));
  }

  Future<void> _actions(Snippet snippet) async {
    final manager = context.read<SessionManager>();
    final app = context.read<AppState>();
    final active = manager.active;
    await showActionSheet(
      context,
      title: snippet.name,
      subtitle: snippet.description.isEmpty ? null : snippet.description,
      actions: [
        ActionSheetItem(
          label: 'Run on ${active?.host.displayName ?? 'a session'}',
          subtitle: active?.isConnected == true ? 'Execute now' : 'Choose a connected session',
          icon: Icons.play_arrow_rounded,
          onTap: () => _runSnippet(snippet),
        ),
        ActionSheetItem(
          label: 'Copy command',
          icon: Icons.copy_rounded,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: snippet.command));
            if (!mounted) return;
            showToast(context, 'Snippet copied');
          },
        ),
        ActionSheetItem(
          label: 'Edit snippet',
          keepOpen: true,
          icon: Icons.edit_outlined,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SnippetEditorScreen(snippet: snippet))),
        ),
        ActionSheetItem(
          label: snippet.favorite ? 'Remove from favorites' : 'Add to favorites',
          icon: snippet.favorite ? Icons.star_border_rounded : Icons.star_rounded,
          onTap: () => app.updateSnippet(snippet.copyWith(favorite: !snippet.favorite)),
        ),
      ],
      cancelLabel: 'Close',
    );
  }

  Future<void> _delete(Snippet snippet) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete snippet?',
      message: '"${snippet.name}" will be removed from this device.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.read<AppState>().deleteSnippet(snippet.id);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final all = app.snippets;
    final tags = app.snippetTags;
    final filtered = all.where((snippet) {
      if (_tag != 'all' && !snippet.tags.contains(_tag)) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return snippet.name.toLowerCase().contains(q) ||
          snippet.command.toLowerCase().contains(q) ||
          snippet.description.toLowerCase().contains(q) ||
          snippet.tags.any((t) => t.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) {
        if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return Column(
      children: [
        AppTopBar(
          title: 'Snippets',
          hideTitleOnNarrow: true,
          actions: [
            CircleIconButton(
              icon: Icons.add_rounded,
              size: 40,
              tooltip: 'New snippet',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SnippetEditorScreen())),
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
                  title: 'Snippets',
                  subtitle: all.isEmpty ? 'Reusable commands, one tap away' : '${all.length} saved • tap to run',
                ),
                TextField(
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Search snippets…',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                if (tags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          PillChip(label: 'All', selected: _tag == 'all', onTap: () => setState(() => _tag = 'all')),
                          for (final tag in tags) ...[
                            const SizedBox(width: 7),
                            PillChip(label: tag, selected: _tag == tag, onTap: () => setState(() => _tag = tag)),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: EmptyState(
                      icon: Icons.bolt_outlined,
                      title: all.isEmpty ? 'Save your first command' : 'Nothing here',
                      description: all.isEmpty
                          ? 'Store long or error-prone commands with variables like {{host}} and run them from any session.'
                          : 'No snippets match this search or tag filter.',
                      action: SizedBox(
                        width: 250,
                        child: PrimaryButton(
                          label: 'New snippet',
                          icon: Icons.add_rounded,
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SnippetEditorScreen())),
                        ),
                      ),
                    ),
                  )
                else
                  for (final snippet in filtered) ...[
                    _SnippetCard(
                      snippet: snippet,
                      onRun: () => _runSnippet(snippet),
                      onMore: () => _actions(snippet),
                      onDelete: () => _delete(snippet),
                    ),
                    const SizedBox(height: 9),
                  ],
                const SizedBox(height: 24),
                if (filtered.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.tips_and_updates_outlined, size: 17, color: c.secondaryText),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Variables available: {{host}}, {{hostname}}, {{username}}, {{port}}, {{timestamp}} and {{env:NAME}} from the host environment.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.45, color: c.secondaryText),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SnippetCard extends StatelessWidget {
  const _SnippetCard({
    required this.snippet,
    required this.onRun,
    required this.onMore,
    required this.onDelete,
  });

  final Snippet snippet;
  final VoidCallback onRun;
  final VoidCallback onMore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
      onTap: onRun,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(icon: Icons.code_rounded, size: 36, radius: 11, background: c.brand.withValues(alpha: 0.3), foreground: c.onBrand),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            snippet.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (snippet.favorite) ...[
                          const SizedBox(width: 5),
                          Icon(Icons.star_rounded, size: 13, color: c.warning),
                        ],
                      ],
                    ),
                    if (snippet.description.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        snippet.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, fontSize: 11.5),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, size: 19, color: c.tertiaryText),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onMore();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit / actions')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(10)),
            child: Text(
              snippet.command,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, height: 1.45, color: c.primaryText),
            ),
          ),
          if (snippet.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: Row(
                children: [
                  for (final tag in snippet.tags.take(3)) ...[
                    Container(
                      margin: const EdgeInsets.only(right: 5),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        tag,
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, fontWeight: FontWeight.w600, color: c.secondaryText),
                      ),
                    ),
                  ],
                  const Spacer(),
                  TextButton(
                    onPressed: onRun,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: const Size(0, 28),
                      backgroundColor: c.primaryText,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded, size: 13, color: c.background),
                        const SizedBox(width: 3),
                        Text('Run', style: TextStyle(fontFamily: 'Manrope', fontSize: 11, fontWeight: FontWeight.w700, color: c.background)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onRun,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: const Size(0, 28),
                  backgroundColor: c.primaryText,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.play_arrow_rounded, size: 13, color: c.background),
                    const SizedBox(width: 3),
                    Text('Run', style: TextStyle(fontFamily: 'Manrope', fontSize: 11, fontWeight: FontWeight.w700, color: c.background)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
