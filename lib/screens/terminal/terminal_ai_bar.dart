import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart' show TerminalTheme;

import '../../ai/command_generator.dart';
import '../../core/widgets/sheets.dart';
import '../../data/app_state.dart';
import '../../ssh/terminal_session.dart';
import '../../data/models/snippet.dart';
import '../settings/ai_settings_screen.dart';
import '../snippets/snippet_editor_screen.dart';

/// Compact AI prompt above the keyboard. It generates inline and only inserts
/// the command into the prompt when the user taps the send button.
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
  bool _busy = false;
  AiCommandResult? _result;
  String? _error;
  String _lastPrompt = '';

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<bool> _ensureConsent(AppState app) async {
    if (app.settings.aiConsentAccepted) return true;
    final provider = AiProvider.parse(app.settings.aiProvider).label;
    final agreed = await showConfirmDialog(
      context,
      title: 'Send this request to $provider?',
      message: 'SSHLink sends only the prompt you wrote, the selected operating system and the model name. '
          'Terminal output, files, hosts and credentials never leave this device.',
      confirmLabel: 'Continue',
      icon: Icons.privacy_tip_outlined,
    );
    if (!agreed) return false;
    await app.updateSettings(app.settings.copyWith(aiConsentAccepted: true));
    return true;
  }

  Future<void> _generate() async {
    final app = context.read<AppState>();
    if (!app.settings.aiEnabled) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiSettingsScreen()));
      if (mounted) setState(() {});
      return;
    }
    final prompt = _controller.text.trim();
    _lastPrompt = prompt;
    if (prompt.isEmpty) {
      _focus.requestFocus();
      return;
    }
    if (!await _ensureConsent(app) || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await AiCommandGenerator.generate(
        prompt: prompt,
        os: 'linux',
        baseUrl: app.settings.aiBaseUrl,
        model: app.settings.aiModel,
        provider: AiProvider.parse(app.settings.aiProvider),
        apiKey: app.aiApiKey,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _controller.text = result.command;
        _controller.selection = TextSelection.collapsed(offset: result.command.length);
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveSnippet() async {
    final result = _result;
    if (result == null) return;
    final rawName = _lastPrompt.trim().isEmpty ? 'AI command' : _lastPrompt.trim();
    final draft = Snippet(
      id: '',
      name: rawName.length > 60 ? rawName.substring(0, 60) : rawName,
      command: _controller.text.trim().isEmpty ? result.command : _controller.text.trim(),
      description: result.explanation,
      tags: const ['ai', 'linux'],
      createdAt: DateTime.now(),
    );
    final saved = await Navigator.of(context).push<Snippet>(
      MaterialPageRoute(builder: (_) => SnippetEditorScreen(draft: draft)),
    );
    if (!mounted) return;
    if (saved != null) {
      showToast(context, 'Saved to snippets', icon: Icons.check_circle_outline_rounded);
    }
  }

  void _insert() {
    final command = _controller.text.trim();
    if (command.isEmpty) return;
    widget.session.sendText(command);
    widget.onCompleted?.call();
    setState(() {
      _result = null;
      _error = null;
      _controller.clear();
    });
    showToast(context, 'Command inserted — press Return to run', icon: Icons.keyboard_return_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.settings.aiQuickBar) return const SizedBox.shrink();
    final enabled = app.settings.aiEnabled;
    final theme = widget.theme;
    final foreground = theme.foreground;
    final hasResult = _result != null;

    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: theme.background,
        border: Border(top: BorderSide(color: foreground.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              if (_result != null) {
                setState(() {
                  _result = null;
                  _error = null;
                  _controller.clear();
                });
                _focus.requestFocus();
              } else {
                _generate();
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: _busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 1.8, color: foreground.withValues(alpha: 0.6)),
                    )
                  : Icon(Icons.auto_awesome_rounded, size: 18, color: foreground.withValues(alpha: enabled ? 0.7 : 0.3)),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 32,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: foreground.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(9),
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: enabled && !_busy,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => hasResult ? _insert() : _generate(),
                style: TextStyle(
                  fontFamily: hasResult ? 'JetBrainsMono' : 'Manrope',
                  fontSize: hasResult ? 11.5 : 12,
                  color: foreground,
                ),
                cursorColor: theme.cursor,
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: _error ??
                      (enabled
                          ? (hasResult ? 'Generated command' : 'Ask AI to generate a command')
                          : 'Set up AI to generate commands'),
                  hintStyle: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12,
                    color: _error != null
                        ? theme.red
                        : foreground.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          ),
          if (hasResult)
            IconButton(
              tooltip: 'Save as snippet',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 32, height: 34),
              onPressed: _saveSnippet,
              icon: Icon(Icons.bookmark_add_outlined, size: 18, color: foreground.withValues(alpha: 0.7)),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: hasResult
                ? IconButton(
                    tooltip: 'Insert command',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                    onPressed: _insert,
                    icon: Icon(Icons.keyboard_return_rounded, size: 19, color: theme.green),
                  )
                : FilledButton(
                    onPressed: enabled && !_busy ? _generate : _generate,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: foreground.withValues(alpha: 0.1),
                      foregroundColor: foreground,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
