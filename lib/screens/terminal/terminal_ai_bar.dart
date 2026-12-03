import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart' show TerminalTheme;

import '../../data/app_state.dart';
import '../../ssh/terminal_session.dart';
import '../settings/ai_settings_screen.dart';
import 'ai_command_sheet.dart';

/// Compact AI prompt above the keyboard, like a command palette. It only
/// prepares a command: nothing is executed automatically.
class TerminalAiBar extends StatefulWidget {
  const TerminalAiBar({
    super.key,
    required this.session,
    required this.theme,
    this.onCompleted,
  });

  final TerminalSession session;
  final TerminalTheme theme;
  final VoidCallback? onCompleted;

  @override
  State<TerminalAiBar> createState() => _TerminalAiBarState();
}

class _TerminalAiBarState extends State<TerminalAiBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    _focus.requestFocus();
  }

  Future<void> _ask() async {
    final app = context.read<AppState>();
    if (!app.settings.aiEnabled) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiSettingsScreen()));
      if (mounted) setState(() {});
      return;
    }
    final prompt = _controller.text.trim();
    if (prompt.isEmpty) {
      _focus.requestFocus();
      return;
    }
    await showAiCommandSheet(
      context,
      widget.session,
      initialPrompt: prompt,
      autoGenerate: true,
    );
    if (mounted) widget.onCompleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.settings.aiQuickBar) return const SizedBox.shrink();
    final enabled = app.settings.aiEnabled;
    final theme = widget.theme;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: theme.background,
        border: Border(top: BorderSide(color: theme.foreground.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Icon(Icons.auto_awesome_rounded, size: 16, color: theme.foreground.withValues(alpha: enabled ? 0.55 : 0.3)),
          const SizedBox(width: 7),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              enabled: enabled,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _ask(),
              style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: theme.foreground),
              cursorColor: theme.cursor,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: enabled ? 'Ask AI to generate a command' : 'Set up AI to generate commands',
                hintStyle: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 12.5,
                  color: theme.foreground.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
          if (enabled)
            TextButton(
              onPressed: _paste,
              child: Text(
                'Paste',
                style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, fontWeight: FontWeight.w600, color: theme.foreground.withValues(alpha: 0.55)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _ask,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                backgroundColor: theme.foreground.withValues(alpha: 0.1),
                foregroundColor: theme.foreground,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
              child: Text(
                enabled ? 'AI' : 'Set up',
                style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
