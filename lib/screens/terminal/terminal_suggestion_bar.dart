import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart' show TerminalTheme;

import '../../data/app_state.dart';
import '../../data/starter_commands.dart';
import '../../ssh/command_dictionary.dart';
import '../../ssh/command_suggestions.dart';
import '../../ssh/terminal_session.dart';

/// Inline autocomplete for the command being typed in the terminal, similar to
/// an editor's suggestion strip. Suggestions come from the user's history,
/// snippets and the bundled command library; accepting one only appends the
/// missing characters and never runs anything.
class TerminalSuggestionBar extends StatefulWidget {
  const TerminalSuggestionBar({
    super.key,
    required this.session,
    required this.theme,
    this.onCompleted,
  });

  final TerminalSession session;
  final TerminalTheme theme;
  final VoidCallback? onCompleted;

  @override
  State<TerminalSuggestionBar> createState() => _TerminalSuggestionBarState();
}

class _TerminalSuggestionBarState extends State<TerminalSuggestionBar> {
  String _dismissedFor = '';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.session,
      builder: (context, _) {
        final app = context.watch<AppState>();
        final session = widget.session;
        if (!app.settings.commandSuggestions) return const SizedBox.shrink();
        if (!session.isConnected || session.isSensitiveInput) return const SizedBox.shrink();
        final typed = session.currentInputLine.isNotEmpty ? session.currentInputLine : session.typedLine;
        if (typed.trim().length < 2 || typed == _dismissedFor) return const SizedBox.shrink();

        final suggestions = suggestCommands(typed, _pool(app, session));
        if (suggestions.isEmpty) return const SizedBox.shrink();

        final theme = widget.theme;
        return Container(
          height: 58,
          decoration: BoxDecoration(
            color: theme.background,
            border: Border(top: BorderSide(color: theme.foreground.withValues(alpha: 0.08))),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12, right: 4),
                child: Icon(Icons.auto_awesome_rounded, size: 14, color: theme.foreground.withValues(alpha: 0.35)),
              ),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  itemCount: suggestions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final suggestion = suggestions[index];
                    return _SuggestionChip(
                      suggestion: suggestion,
                      typed: typed,
                      theme: theme,
                      onTap: () {
                        if (app.settings.hapticsEnabled) HapticFeedback.selectionClick();
                        session.completeTypedLine(suggestion.command);
                        widget.onCompleted?.call();
                      },
                    );
                  },
                ),
              ),
              InkWell(
                onTap: () => setState(() => _dismissedFor = typed),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                  child: Icon(Icons.close_rounded, size: 16, color: theme.foreground.withValues(alpha: 0.4)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<CommandSuggestion> _pool(AppState app, TerminalSession session) {
    return [
      for (final entry in app.history.take(300))
        CommandSuggestion(
          command: entry.command,
          description: entry.hostLabel.isEmpty ? 'History' : entry.hostLabel,
          source: 'history',
        ),
      for (final snippet in app.snippets)
        if (!snippet.command.contains('{{'))
          CommandSuggestion(command: snippet.command, description: snippet.name, source: 'snippet'),
      for (final command in starterCommands)
        CommandSuggestion(command: command.command, description: command.description),
      for (final command in commonCommands) CommandSuggestion(command: command),
      for (final command in session.remoteCommands)
        CommandSuggestion(command: command, description: 'shell'),
    ];
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({
    required this.suggestion,
    required this.typed,
    required this.theme,
    required this.onTap,
  });

  final CommandSuggestion suggestion;
  final String typed;
  final TerminalTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final command = suggestion.command;
    final prefix = command.substring(0, typed.length.clamp(0, command.length));
    final rest = command.substring(prefix.length);
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: theme.foreground.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: theme.foreground.withValues(alpha: 0.1)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: prefix, style: TextStyle(color: theme.foreground.withValues(alpha: 0.55))),
                  TextSpan(
                    text: rest,
                    style: TextStyle(color: theme.cursor, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11.5),
            ),
            if (suggestion.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  suggestion.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 9.5,
                    color: theme.foreground.withValues(alpha: 0.4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
