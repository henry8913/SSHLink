import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/snippet.dart';
import '../../ssh/terminal_session.dart';
import '../snippets/snippet_editor_screen.dart';

String renderSnippetForSession(TerminalSession session, Snippet snippet) {
  return snippet.render(
    hostLabel: session.host.displayName,
    hostname: session.host.address,
    username: session.host.username,
    port: session.host.port,
    environment: session.host.environment,
  );
}

/// Combined snippet/history picker opened from the `{}` key in the terminal.
Future<void> showQuickCommands(BuildContext context, TerminalSession session) {
  return showAppSheet<void>(
    context,
    expand: true,
    builder: (_) => _QuickCommandsSheet(session: session),
  );
}

Future<void> showQuickSnippetActions(BuildContext context, TerminalSession session, Snippet snippet) async {
  final app = context.read<AppState>();
  await showActionSheet(
    context,
    title: snippet.name,
    subtitle: snippet.description.isEmpty ? null : snippet.description,
    actions: [
      ActionSheetItem(
        label: 'Run now',
        subtitle: 'Execute on ${session.host.displayName}',
        icon: Icons.play_arrow_rounded,
        onTap: () {
          session.sendCommand(renderSnippetForSession(session, snippet));
          showToast(context, 'Command sent', icon: Icons.arrow_upward_rounded);
        },
      ),
      ActionSheetItem(
        label: 'Paste without running',
        subtitle: 'Insert the command at the prompt',
        icon: Icons.content_paste_rounded,
        onTap: () {
          session.sendText(renderSnippetForSession(session, snippet));
          showToast(context, 'Command inserted', icon: Icons.content_paste_rounded);
        },
      ),
      ActionSheetItem(
        label: snippet.favorite ? 'Unpin from quick bar' : 'Pin to quick bar',
        icon: snippet.favorite ? Icons.push_pin_outlined : Icons.push_pin_rounded,
        onTap: () => app.updateSnippet(snippet.copyWith(favorite: !snippet.favorite)),
      ),
      ActionSheetItem(
        label: 'Edit command',
        icon: Icons.edit_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SnippetEditorScreen(snippet: snippet)),
        ),
      ),
    ],
    cancelLabel: 'Close',
  );
}

class _QuickCommandsSheet extends StatefulWidget {
  const _QuickCommandsSheet({required this.session});
  final TerminalSession session;

  @override
  State<_QuickCommandsSheet> createState() => _QuickCommandsSheetState();
}

class _QuickCommandsSheetState extends State<_QuickCommandsSheet> {
  final TextEditingController _search = TextEditingController();
  int _tab = 0;
  String _tag = 'all';
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addSnippet() async {
    final created = await showAppSheet<Snippet>(
      context,
      builder: (_) => const _QuickSnippetForm(),
    );
    if (created == null || !mounted) return;
    setState(() {
      _tab = 0;
      _tag = 'all';
      _query = created.name;
      _search.text = created.name;
    });
  }

  void _runSnippet(Snippet snippet) {
    final command = renderSnippetForSession(widget.session, snippet);
    showToast(context, 'Sent to ${widget.session.host.displayName}', icon: Icons.arrow_upward_rounded);
    Navigator.pop(context);
    widget.session.sendCommand(command);
  }

  void _pasteSnippet(Snippet snippet) {
    final command = renderSnippetForSession(widget.session, snippet);
    showToast(context, 'Command inserted', icon: Icons.content_paste_rounded);
    Navigator.pop(context);
    widget.session.sendText(command);
  }

  void _runHistory(String command) {
    showToast(context, 'Sent to ${widget.session.host.displayName}', icon: Icons.arrow_upward_rounded);
    Navigator.pop(context);
    widget.session.sendCommand(command, recordHistory: false);
  }

  void _pasteHistory(String command) {
    showToast(context, 'Command inserted', icon: Icons.content_paste_rounded);
    Navigator.pop(context);
    widget.session.sendText(command);
  }

  Future<void> _historyActions(String command) async {
    await showActionSheet(
      context,
      title: 'Command',
      subtitle: command,
      actions: [
        ActionSheetItem(label: 'Run now', icon: Icons.play_arrow_rounded, onTap: () => _runHistory(command)),
        ActionSheetItem(label: 'Paste without running', icon: Icons.content_paste_rounded, onTap: () => _pasteHistory(command)),
        ActionSheetItem(
          label: 'Copy',
          icon: Icons.copy_rounded,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: command));
            if (mounted) showToast(context, 'Command copied');
          },
        ),
      ],
      cancelLabel: 'Close',
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final q = _query.toLowerCase();
    final tags = app.snippetTags;
    final snippets = app.snippets.where((snippet) {
      if (_tag == 'favorites' && !snippet.favorite) return false;
      if (_tag != 'all' && _tag != 'favorites' && !snippet.tags.contains(_tag)) return false;
      if (q.isEmpty) return true;
      return snippet.name.toLowerCase().contains(q) ||
          snippet.command.toLowerCase().contains(q) ||
          snippet.description.toLowerCase().contains(q) ||
          snippet.tags.any((tag) => tag.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) {
        if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final history = app.history.where((entry) {
      if (q.isEmpty) return true;
      return entry.command.toLowerCase().contains(q) || entry.hostLabel.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        SheetHeader(
          title: 'Quick commands',
          subtitle: widget.session.host.displayName,
          onClose: () => Navigator.pop(context),
          trailing: IconButton(
            tooltip: 'New command',
            icon: const Icon(Icons.add_rounded),
            onPressed: _addSnippet,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: AppSegmented<int>(
            values: const [0, 1],
            selected: _tab,
            labelBuilder: (value) => value == 0 ? 'Snippets' : 'History',
            onChanged: (value) => setState(() => _tab = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: _tab == 0 ? 'Search commands…' : 'Search history…',
              prefixIcon: const Icon(Icons.search_rounded, size: 19),
              isDense: true,
            ),
          ),
        ),
        if (_tab == 0 && tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  PillChip(label: 'All', selected: _tag == 'all', onTap: () => setState(() => _tag = 'all')),
                  const SizedBox(width: 7),
                  PillChip(label: 'Favorites', selected: _tag == 'favorites', onTap: () => setState(() => _tag = 'favorites')),
                  for (final tag in tags) ...[
                    const SizedBox(width: 7),
                    PillChip(label: tag, selected: _tag == tag, onTap: () => setState(() => _tag = tag)),
                  ],
                ],
              ),
            ),
          ),
        Expanded(
          child: _tab == 0
              ? (snippets.isEmpty
                  ? EmptyState(
                      icon: Icons.bolt_outlined,
                      title: app.snippets.isEmpty ? 'No quick commands' : 'Nothing found',
                      description: app.snippets.isEmpty
                          ? 'Save the commands you use every day and run them here with one tap.'
                          : 'Try another search term or filter.',
                      action: SizedBox(
                        width: 230,
                        child: PrimaryButton(
                          label: 'New command',
                          icon: Icons.add_rounded,
                          onPressed: () {
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            navigator.push(MaterialPageRoute(builder: (_) => const SnippetEditorScreen()));
                          },
                        ),
                      ),
                      compact: true,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: snippets.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final snippet = snippets[index];
                        return AppCard(
                          padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
                          radius: 16,
                          shadow: false,
                          border: true,
                          onTap: () => _runSnippet(snippet),
                          onLongPress: () => showQuickSnippetActions(context, widget.session, snippet),
                          child: Row(
                            children: [
                              AppIconTile(
                                icon: Icons.code_rounded,
                                size: 36,
                                radius: 11,
                                background: snippet.favorite ? c.brand.withValues(alpha: 0.4) : c.surfaceAlt,
                                foreground: snippet.favorite ? c.onBrand : c.secondaryText,
                              ),
                              const SizedBox(width: 10),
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
                                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14),
                                          ),
                                        ),
                                        if (snippet.favorite) ...[
                                          const SizedBox(width: 4),
                                          Icon(Icons.push_pin_rounded, size: 12, color: c.warning),
                                        ],
                                      ],
                                    ),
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
                              IconButton(
                                tooltip: 'Paste',
                                onPressed: () => _pasteSnippet(snippet),
                                icon: Icon(Icons.content_paste_rounded, size: 17, color: c.tertiaryText),
                              ),
                              IconButton(
                                tooltip: 'Run',
                                onPressed: () => _runSnippet(snippet),
                                style: IconButton.styleFrom(
                                  backgroundColor: c.primaryText,
                                  foregroundColor: c.background,
                                ),
                                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              ),
                            ],
                          ),
                        );
                      },
                    ))
              : (history.isEmpty
                  ? const EmptyState(
                      icon: Icons.history_rounded,
                      title: 'No commands yet',
                      description: 'Commands you type in a session are collected here. Tap one to run it again.',
                      compact: true,
                    )
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                          child: Row(
                            children: [
                              Text('${history.length} commands', style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.tertiaryText)),
                              const Spacer(),
                              TextButton(
                                onPressed: () async {
                                  final confirmed = await showConfirmDialog(
                                    context,
                                    title: 'Clear history?',
                                    message: 'All stored commands will be removed from this device.',
                                    confirmLabel: 'Clear',
                                    destructive: true,
                                  );
                                  if (confirmed) await app.clearHistory();
                                },
                                child: Text('Clear', style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText)),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: history.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final entry = history[index];
                              return AppCard(
                                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                                radius: 14,
                                shadow: false,
                                border: true,
                                onTap: () => _runHistory(entry.command),
                                onLongPress: () => _historyActions(entry.command),
                                child: Row(
                                  children: [
                                    Icon(Icons.chevron_right_rounded, size: 16, color: c.tertiaryText),
                                    const SizedBox(width: 5),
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
                                    IconButton(
                                      tooltip: 'Paste',
                                      onPressed: () => _pasteHistory(entry.command),
                                      icon: Icon(Icons.content_paste_rounded, size: 17, color: c.tertiaryText),
                                    ),
                                    IconButton(
                                      tooltip: 'Run',
                                      onPressed: () => _runHistory(entry.command),
                                      style: IconButton.styleFrom(
                                        backgroundColor: c.primaryText,
                                        foregroundColor: c.background,
                                      ),
                                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    )),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
          child: Text(
            _tab == 0 ? 'Tap to run · long-press for paste, pin or edit' : 'Tap to run · long-press for more options',
            style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.tertiaryText),
          ),
        ),
      ],
    );
  }

  static String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _QuickSnippetForm extends StatefulWidget {
  const _QuickSnippetForm();

  @override
  State<_QuickSnippetForm> createState() => _QuickSnippetFormState();
}

class _QuickSnippetFormState extends State<_QuickSnippetForm> {
  final _name = TextEditingController();
  final _command = TextEditingController();
  final _tags = TextEditingController();
  final _description = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _command.dispose();
    _tags.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final command = _command.text.trim();
    if (name.isEmpty || command.isEmpty) {
      showToast(context, 'Name and command are required', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    setState(() => _saving = true);
    final tags = _tags.text
        .split(',')
        .map((tag) => tag.trim().toLowerCase())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList();
    final created = await context.read<AppState>().addSnippet(Snippet(
          id: '',
          name: name,
          command: command,
          description: _description.text.trim(),
          tags: tags,
          createdAt: DateTime.now(),
        ));
    if (!mounted) return;
    showToast(context, 'Command added', icon: Icons.check_circle_outline_rounded);
    Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'New command',
          subtitle: 'Saved in your snippets',
          onClose: () => Navigator.pop(context),
        ),
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _name,
                  label: 'Name',
                  hint: 'Docker status',
                  autofocus: true,
                  prefixIcon: Icons.bolt_outlined,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _command,
                  label: 'Command',
                  hint: 'docker ps',
                  monospace: true,
                  maxLines: 4,
                  minLines: 2,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _tags,
                  label: 'Tags',
                  hint: 'linux, docker, deploy',
                  helper: 'Separate tags with commas. They become filters.',
                  prefixIcon: Icons.sell_outlined,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _description,
                  label: 'Description',
                  hint: 'Optional',
                  maxLines: 2,
                  minLines: 1,
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Save command',
                  icon: Icons.check_rounded,
                  loading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
