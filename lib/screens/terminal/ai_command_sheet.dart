import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../ai/command_generator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/snippet.dart';
import '../../ssh/terminal_session.dart';
import '../settings/ai_settings_screen.dart';
import '../snippets/snippet_editor_screen.dart';

Future<void> showAiCommandSheet(
  BuildContext context,
  TerminalSession session, {
  String? initialPrompt,
  bool autoGenerate = false,
}) {
  return showAppSheet<void>(
    context,
    expand: true,
    builder: (_) => _AiCommandSheet(
      session: session,
      initialPrompt: initialPrompt,
      autoGenerate: autoGenerate,
    ),
  );
}

class _AiCommandSheet extends StatefulWidget {
  const _AiCommandSheet({
    required this.session,
    this.initialPrompt,
    this.autoGenerate = false,
  });
  final TerminalSession session;
  final String? initialPrompt;
  final bool autoGenerate;

  @override
  State<_AiCommandSheet> createState() => _AiCommandSheetState();
}

class _AiCommandSheetState extends State<_AiCommandSheet> {
  final _prompt = TextEditingController();
  String _os = 'linux';
  AiCommandResult? _result;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPrompt?.trim();
    if (initial != null && initial.isNotEmpty) {
      _prompt.text = initial;
      if (widget.autoGenerate) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _generate();
        });
      }
    }
  }

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiSettingsScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _generate() async {
    final app = context.read<AppState>();
    if (!app.settings.aiConsentAccepted) {
      final provider = AiProvider.parse(app.settings.aiProvider).label;
      final agreed = await showConfirmDialog(
        context,
        title: 'Send this request to $provider?',
        message: 'SSHLink sends only the prompt you wrote, the selected operating system and the model name. '
            'Terminal output, files, hosts and credentials never leave this device.',
        confirmLabel: 'Continue',
        icon: Icons.privacy_tip_outlined,
      );
      if (!agreed || !mounted) return;
      await app.updateSettings(app.settings.copyWith(aiConsentAccepted: true));
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await AiCommandGenerator.generate(
        prompt: _prompt.text,
        os: _os,
        baseUrl: app.settings.aiBaseUrl,
        model: app.settings.aiModel,
        provider: AiProvider.parse(app.settings.aiProvider),
        apiKey: app.aiApiKey,
      );
      if (!mounted) return;
      setState(() => _result = result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _insert() {
    final result = _result;
    if (result == null) return;
    showToast(context, 'Command inserted at the prompt', icon: Icons.content_paste_rounded);
    Navigator.pop(context);
    widget.session.sendText(result.command);
  }

  Future<void> _copy() async {
    final result = _result;
    if (result == null) return;
    await Clipboard.setData(ClipboardData(text: result.command));
    if (mounted) showToast(context, 'Command copied');
  }

  Future<void> _saveSnippet() async {
    final result = _result;
    if (result == null) return;
    final rawName = _prompt.text.trim().isEmpty ? 'AI command' : _prompt.text.trim();
    final draft = Snippet(
      id: '',
      name: rawName.length > 60 ? rawName.substring(0, 60) : rawName,
      command: result.command,
      description: result.explanation,
      tags: ['ai', _os],
      createdAt: DateTime.now(),
    );
    final saved = await Navigator.of(context).push<Snippet>(
      MaterialPageRoute(builder: (_) => SnippetEditorScreen(draft: draft)),
    );
    if (saved == null || !mounted) return;
    showToast(context, 'Saved to snippets', icon: Icons.check_circle_outline_rounded);
    Navigator.pop(context);
  }

  Color _riskColor(BuildContext context) {
    final c = context.colors;
    return switch (_result?.risk) {
      AiRisk.danger => c.danger,
      AiRisk.caution => c.warning,
      _ => c.success,
    };
  }

  String _riskLabel() {
    return switch (_result?.risk) {
      AiRisk.danger => 'DANGER',
      AiRisk.caution => 'CAUTION',
      _ => 'SAFE',
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final configured = app.aiConfigured;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Ask AI',
          subtitle: 'Describe the command. Nothing runs automatically.',
          onClose: () => Navigator.pop(context),
        ),
        Flexible(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            children: [
              if (!configured) ...[
                const InfoBanner(
                  text: 'Add your own API key to generate commands. SSHLink does not run a server and never sends terminal output.',
                  icon: Icons.auto_awesome_rounded,
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Open AI settings',
                  icon: Icons.settings_outlined,
                  onPressed: _openSettings,
                ),
              ] else ...[
                AppSegmented<String>(
                  values: const ['linux', 'macos', 'windows'],
                  selected: _os,
                  labelBuilder: (value) => switch (value) {
                    'macos' => 'macOS',
                    'windows' => 'Windows',
                    _ => 'Linux',
                  },
                  onChanged: (value) => setState(() {
                    _os = value;
                    _result = null;
                  }),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _prompt,
                  label: 'What do you need?',
                  hint: 'Find the largest folders on disk',
                  maxLines: 3,
                  minLines: 1,
                  autofocus: !_busy,
                  prefixIcon: Icons.chat_bubble_outline_rounded,
                  onSubmitted: (_) => _busy ? null : _generate(),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: _busy ? 'Generating…' : 'Generate command',
                  icon: Icons.auto_awesome_rounded,
                  loading: _busy,
                  onPressed: _busy ? null : _generate,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  InfoBanner(
                    text: _error!,
                    icon: Icons.error_outline_rounded,
                    tone: BannerTone.danger,
                  ),
                ],
                if (_result != null) ...[
                  const SizedBox(height: 16),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    shadow: false,
                    border: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'COMMAND',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 9.5,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w700,
                                color: c.tertiaryText,
                              ),
                            ),
                            const Spacer(),
                            AppBadge(
                              label: _riskLabel(),
                              color: _riskColor(context).withValues(alpha: 0.12),
                              foreground: _riskColor(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          _result!.command,
                          style: TextStyle(
                            fontFamily: AppTheme.monoFamily,
                            fontSize: 12.5,
                            height: 1.5,
                            color: c.primaryText,
                          ),
                        ),
                        if (_result!.explanation.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            _result!.explanation,
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12, height: 1.45, color: c.secondaryText),
                          ),
                        ],
                        if (_result!.risk == AiRisk.danger) ...[
                          const SizedBox(height: 10),
                          InfoBanner(
                            text: 'This command can delete data or change the system. Review it carefully before using it.',
                            icon: Icons.warning_amber_rounded,
                            tone: BannerTone.danger,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Insert at prompt',
                    icon: Icons.content_paste_rounded,
                    onPressed: _insert,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: 'Copy',
                          icon: Icons.copy_rounded,
                          height: 44,
                          onPressed: _copy,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SecondaryButton(
                          label: 'Save as snippet…',
                          icon: Icons.bookmark_add_outlined,
                          height: 44,
                          onPressed: _saveSnippet,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                const InfoBanner(
                  text: 'Only your request and the chosen OS are sent to the provider. Terminal output, hostnames, IPs and keys are never sent. The command is never executed automatically.',
                  icon: Icons.privacy_tip_outlined,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
