import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../ai/command_generator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _key;
  bool _enabled = false;
  bool _obscure = true;
  bool _saving = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _enabled = app.settings.aiEnabled;
    _baseUrl = TextEditingController(text: app.settings.aiBaseUrl);
    _model = TextEditingController(text: app.settings.aiModel);
    _key = TextEditingController(text: app.aiApiKey ?? '');
  }

  @override
  void dispose() {
    _baseUrl.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  void _preset(String baseUrl, String model) {
    setState(() {
      _baseUrl.text = baseUrl;
      _model.text = model;
      _enabled = true;
    });
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    setState(() => _saving = true);
    await app.updateSettings(app.settings.copyWith(
      aiEnabled: _enabled,
      aiBaseUrl: _baseUrl.text.trim().isEmpty ? 'https://api.openai.com/v1' : _baseUrl.text.trim(),
      aiModel: _model.text.trim().isEmpty ? 'gpt-4o-mini' : _model.text.trim(),
    ));
    await app.setAiApiKey(_key.text);
    if (!mounted) return;
    setState(() => _saving = false);
    showToast(context, 'AI settings saved', icon: Icons.check_circle_outline_rounded);
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    try {
      final result = await AiCommandGenerator.generate(
        prompt: 'Print the current working directory',
        os: 'linux',
        baseUrl: _baseUrl.text,
        model: _model.text,
        apiKey: _key.text,
      );
      if (!mounted) return;
      showToast(context, 'Connection OK: ${result.command}', icon: Icons.check_circle_outline_rounded);
    } catch (error) {
      if (!mounted) return;
      showToast(context, '$error', icon: Icons.error_outline_rounded, error: true);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'AI commands',
              leading: const BackButtonCircle(),
              actions: [CompactButton(label: _saving ? 'Saving…' : 'Save', onPressed: _saving ? null : _save)],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 700,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const AppPageHeader(
                      title: 'AI commands',
                      subtitle: 'Optional. Your key, your provider, no SSHLink server.',
                      compact: true,
                    ),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppSwitchRow(
                            title: 'Enable AI command generator',
                            subtitle: 'Generate commands from a description, then copy or insert them',
                            value: _enabled,
                            onChanged: (value) => setState(() => _enabled = value),
                            icon: Icons.auto_awesome_rounded,
                            divider: false,
                          ),
                          const SizedBox(height: 14),
                          const SectionLabel('Presets'),
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: [
                              PillChip(
                                label: 'OpenAI',
                                selected: _baseUrl.text.contains('openai.com'),
                                onTap: () => _preset('https://api.openai.com/v1', 'gpt-4o-mini'),
                              ),
                              PillChip(
                                label: 'OpenRouter',
                                selected: _baseUrl.text.contains('openrouter.ai'),
                                onTap: () => _preset('https://openrouter.ai/api/v1', 'openai/gpt-4o-mini'),
                              ),
                              PillChip(
                                label: 'Ollama',
                                selected: _baseUrl.text.contains('localhost') || _baseUrl.text.contains('127.0.0.1'),
                                onTap: () => _preset('http://localhost:11434/v1', 'llama3.2'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            controller: _baseUrl,
                            label: 'Base URL',
                            hint: 'https://api.openai.com/v1',
                            prefixIcon: Icons.link_rounded,
                            helper: 'Any OpenAI-compatible endpoint. Local URLs work without a key on desktop.',
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _model,
                            label: 'Model',
                            hint: 'gpt-4o-mini',
                            prefixIcon: Icons.memory_rounded,
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _key,
                            label: 'API key',
                            hint: 'sk-…',
                            obscure: _obscure,
                            prefixIcon: Icons.key_rounded,
                            suffix: IconButton(
                              icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 19),
                              onPressed: () => setState(() => _obscure = !_obscure),
                            ),
                            helper: 'Stored in the encrypted vault on this device.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SecondaryButton(
                      label: _testing ? 'Testing…' : 'Test connection',
                      icon: Icons.network_check_rounded,
                      onPressed: _testing ? null : _test,
                      height: 46,
                    ),
                    const SizedBox(height: 14),
                    const InfoBanner(
                      text: 'Only your request and the chosen OS are sent to the provider. Terminal output, hostnames, IPs and keys are never sent. Generated commands are never executed automatically.',
                      icon: Icons.privacy_tip_outlined,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The AI feature is optional. If you leave it disabled, SSHLink never contacts an AI provider.',
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.45, color: c.tertiaryText),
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
