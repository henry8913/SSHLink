import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/snippet.dart';

class SnippetEditorScreen extends StatefulWidget {
  const SnippetEditorScreen({super.key, this.snippet, this.draft});
  final Snippet? snippet;
  final Snippet? draft;

  @override
  State<SnippetEditorScreen> createState() => _SnippetEditorScreenState();
}

class _SnippetEditorScreenState extends State<SnippetEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _command;
  late final TextEditingController _description;
  late final TextEditingController _tags;
  final FocusNode _commandFocus = FocusNode();
  bool _favorite = false;
  bool _saving = false;

  bool get _isEditing => widget.snippet != null;

  @override
  void initState() {
    super.initState();
    final seed = widget.snippet ?? widget.draft;
    _name = TextEditingController(text: seed?.name ?? '');
    _command = TextEditingController(text: seed?.command ?? '');
    _description = TextEditingController(text: seed?.description ?? '');
    _tags = TextEditingController(text: seed?.tags.join(', ') ?? '');
    _favorite = seed?.favorite ?? false;
    _command.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _command.dispose();
    _description.dispose();
    _tags.dispose();
    _commandFocus.dispose();
    super.dispose();
  }

  void _insert(String token) {
    final selection = _command.selection;
    final text = _command.text;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    _command.value = TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    _commandFocus.requestFocus();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _command.text.trim().isEmpty) {
      showToast(context, 'Give the snippet a name and a command', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    setState(() => _saving = true);
    final app = context.read<AppState>();
    final tags = _tags.text.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toSet().toList();
    try {
      Snippet? saved;
      if (_isEditing) {
        saved = widget.snippet!.copyWith(
          name: _name.text.trim(),
          command: _command.text,
          description: _description.text.trim(),
          tags: tags,
          favorite: _favorite,
        );
        await app.updateSnippet(saved);
      } else {
        saved = await app.addSnippet(Snippet(
          id: '',
          name: _name.text.trim(),
          command: _command.text,
          description: _description.text.trim(),
          tags: tags,
          favorite: _favorite,
          createdAt: DateTime.now(),
        ));
      }
      if (mounted) Navigator.of(context).pop(saved);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showToast(context, 'Could not save snippet: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final preview = _command.text
        .replaceAll('{{host}}', 'prod-api-01')
        .replaceAll('{{hostname}}', '10.0.0.42')
        .replaceAll('{{username}}', 'deploy')
        .replaceAll('{{port}}', '22')
        .replaceAll('{{timestamp}}', '1730000000');
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: _isEditing ? 'Edit snippet' : 'New snippet',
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
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            controller: _name,
                            label: 'Name',
                            hint: 'Restart API service',
                            autofocus: !_isEditing,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _description,
                            label: 'Description',
                            hint: 'What this command does',
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 12),
                          AppTextArea(
                            controller: _command,
                            label: 'Command or script',
                            hint: 'sudo systemctl restart {{env:SERVICE}}',
                            minLines: 5,
                            maxLines: 14,
                            helper: 'Use variables to adapt the command to the active host.',
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final token in const ['{{host}}', '{{hostname}}', '{{username}}', '{{port}}', '{{timestamp}}'])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ActionChip(
                                      onPressed: () => _insert(token),
                                      backgroundColor: c.surfaceAlt,
                                      side: BorderSide.none,
                                      label: Text(
                                        token,
                                        style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10.5, color: c.secondaryText),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionLabel('Preview'),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF121316),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(color: Color(0xFF6BD68F), shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'deploy@prod-api-01 · ~',
                                style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 10, color: Colors.white.withValues(alpha: 0.5)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            preview.trim().isEmpty ? 'Your command will appear here' : preview,
                            style: TextStyle(
                              fontFamily: AppTheme.monoFamily,
                              fontSize: 12,
                              height: 1.5,
                              color: preview.trim().isEmpty ? Colors.white.withValues(alpha: 0.35) : const Color(0xFFC9F45B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionLabel('Organise'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            controller: _tags,
                            label: 'Tags',
                            hint: 'deploy, docker, logs',
                            helper: 'Separate tags with commas.',
                          ),
                          const SizedBox(height: 6),
                          AppSwitchRow(
                            title: 'Favorite',
                            subtitle: 'Keep this snippet at the top of the list',
                            value: _favorite,
                            onChanged: (value) => setState(() => _favorite = value),
                            divider: false,
                          ),
                        ],
                      ),
                    ),
                    if (_isEditing) ...[
                      const SizedBox(height: 20),
                      SecondaryButton(
                        label: 'Delete snippet',
                        icon: Icons.delete_outline_rounded,
                        onPressed: () async {
                          final confirmed = await showConfirmDialog(
                            context,
                            title: 'Delete snippet?',
                            message: 'This command will be removed from your vault.',
                            confirmLabel: 'Delete',
                            destructive: true,
                          );
                          if (!confirmed || !context.mounted) return;
                          await context.read<AppState>().deleteSnippet(widget.snippet!.id);
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                    const SizedBox(height: 24),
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
