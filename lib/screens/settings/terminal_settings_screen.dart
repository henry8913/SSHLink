import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../core/fonts/font_catalog.dart';
import '../../data/app_state.dart';
import '../../data/models/app_settings.dart';
import '../../ssh/session_manager.dart';
import 'custom_theme_screen.dart';
import 'font_picker_sheet.dart';
import 'theme_apply_sheet.dart';

const _extraKeys = <String>[
  'q',
  'delete',
  'colon',
  'ctrl-c',
  'ctrl-d',
  'ctrl-z',
  'ctrl-l',
  'f1',
  'f2',
  'f3',
  'f4',
  'f5',
  'f6',
  'f7',
  'f8',
  'f9',
  'f10',
  'f11',
  'f12',
];

const _keyLabels = <String, String>{
  'esc': 'Esc',
  'tab': 'Tab',
  'ctrl': '⌃',
  'alt': '⌥',
  'shift': '⇧',
  'meta': '⌘',
  'up': '↑',
  'down': '↓',
  'left': '←',
  'right': '→',
  'home': 'Home',
  'end': 'End',
  'pgup': 'PgUp',
  'pgdn': 'PgDn',
  'q': 'q',
  'slash': '/',
  'dash': '-',
  'pipe': '|',
  'tilde': '~',
  'colon': ':',
  'insert': 'Ins',
  'delete': 'Del',
  'ctrl-c': '⌃C',
  'enter': '↵',
  'ctrl-d': '⌃D',
  'ctrl-z': '⌃Z',
  'ctrl-l': '⌃L',
  'f1': 'F1',
  'f2': 'F2',
  'f3': 'F3',
  'f4': 'F4',
  'f5': 'F5',
  'f6': 'F6',
  'f7': 'F7',
  'f8': 'F8',
  'f9': 'F9',
  'f10': 'F10',
  'f11': 'F11',
  'f12': 'F12',
};

class TerminalSettingsScreen extends StatelessWidget {
  const TerminalSettingsScreen({super.key});

  Future<void> _selectPalette(BuildContext context, String id) async {
    final app = context.read<AppState>();
    final palette = TerminalPalette.resolve(id, Theme.of(context).brightness);
    final choice = await showThemeApplySheet(context, paletteName: palette.name, hosts: app.hosts);
    if (choice == null) return;
    await app.applyTerminalTheme(
      id,
      allHosts: choice.scope == ThemeApplyScope.allHosts,
      asDefault: choice.scope == ThemeApplyScope.defaultOnly,
      hostIds: choice.hostIds,
    );
    if (!context.mounted) return;
    for (final session in context.read<SessionManager>().sessions) {
      final host = app.hostById(session.host.id);
      final applies = switch (choice.scope) {
        ThemeApplyScope.allHosts => true,
        ThemeApplyScope.defaultOnly => host?.terminalPaletteId == null,
        ThemeApplyScope.selectedHosts => choice.hostIds.contains(session.host.id),
      };
      if (applies) session.updateAppearance(palette: id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final settings = app.settings;
    final palette = TerminalPalette.resolve(settings.terminalPaletteId, Theme.of(context).brightness);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'Terminal', leading: BackButtonCircle()),
            Expanded(
              child: ResponsivePage(
                maxWidth: 700,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const AppPageHeader(title: 'Terminal', subtitle: 'Defaults for every new session', compact: true),
                    const SectionLabel('Theme'),
                    for (final item in TerminalPalette.choices(Theme.of(context).brightness))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PaletteRow(
                          palette: item,
                          selected: settings.terminalPaletteId == item.id,
                          onTap: () => _selectPalette(context, item.id),
                        ),
                      ),
                    const SizedBox(height: 8),
                    AppSelectRow<String>(
                      title: 'Customize current theme',
                      subtitle: 'Start from ${TerminalPalette.resolve(settings.terminalPaletteId, Theme.of(context).brightness).name} and change only what you want',
                      valueLabel: 'Edit',
                      icon: Icons.tune_rounded,
                      onTap: () {
                        final base = TerminalPalette.resolve(settings.terminalPaletteId, Theme.of(context).brightness);
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => CustomThemeScreen(
                            initialColors: themeToColors(base.theme),
                            initialName: base.name,
                            basePaletteId: base.id,
                          ),
                        ));
                      },
                    ),
                    AppSelectRow<String>(
                      title: 'Custom theme',
                      subtitle: 'Choose every terminal colour, import or share a scheme',
                      valueLabel: settings.terminalPaletteId == TerminalPalette.customId ? 'Active' : 'Edit',
                      icon: Icons.palette_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CustomThemeScreen()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Column(
                        children: [
                          AppSelectRow<String>(
                            title: 'Terminal font',
                            subtitle: 'Programming fonts bundled with SSHLink',
                            valueLabel: fontLabelFor(settings.terminalFontId, settings.importedFonts),
                            icon: Icons.font_download_outlined,
                            onTap: () async {
                              final id = await showTerminalFontPicker(
                                context,
                                selectedId: settings.terminalFontId,
                                imported: settings.importedFonts,
                                onDelete: (font) {
                                  final remaining = settings.importedFonts.where((item) => item.id != font.id).toList();
                                  app.updateSettings(settings.copyWith(
                                    importedFonts: remaining,
                                    terminalFontId: settings.terminalFontId == font.id ? 'jetbrains' : settings.terminalFontId,
                                  ));
                                },
                              );
                              if (id != null) {
                                app.updateSettings(settings.copyWith(terminalFontId: id));
                              }
                            },
                          ),
                          AppSelectRow<String>(
                            title: 'Import a font',
                            subtitle: 'Load a .ttf or .otf file from Files',
                            valueLabel: 'Import',
                            icon: Icons.upload_file_rounded,
                            onTap: () async {
                              try {
                                final font = await FontManager.importFromPicker();
                                if (font == null || !context.mounted) return;
                                await app.updateSettings(settings.copyWith(
                                  importedFonts: [...settings.importedFonts, font],
                                  terminalFontId: font.id,
                                ));
                                if (context.mounted) {
                                  showToast(context, 'Font imported and selected', icon: Icons.check_circle_outline_rounded);
                                }
                              } catch (error) {
                                if (context.mounted) {
                                  showToast(context, 'Cannot import font: $error', icon: Icons.error_outline_rounded, error: true);
                                }
                              }
                            },
                            divider: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text('Text size', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                              const Spacer(),
                              Text(
                                '${settings.terminalFontSize.round()} pt',
                                style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText),
                              ),
                            ],
                          ),
                          Slider(
                            value: settings.terminalFontSize,
                            min: 9,
                            max: 22,
                            divisions: 13,
                            onChanged: (value) => app.setTerminalFontSize(value),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: palette.theme.background, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              'deploy@prod-api-01:~\$ ls -la',
                              style: TextStyle(
                                fontFamily: fontFamilyFor(settings.terminalFontId, settings.importedFonts),
                                fontSize: settings.terminalFontSize,
                                height: settings.terminalLineHeight,
                                color: palette.theme.foreground,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Text('Line height', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                              const Spacer(),
                              Text(
                                settings.terminalLineHeight.toStringAsFixed(2),
                                style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText),
                              ),
                            ],
                          ),
                          Slider(
                            value: settings.terminalLineHeight,
                            min: 1.0,
                            max: 1.6,
                            divisions: 12,
                            onChanged: (value) => app.updateSettings(settings.copyWith(terminalLineHeight: value)),
                          ),
                          const SizedBox(height: 8),
                          Text('Cursor style', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14.5)),
                          const SizedBox(height: 8),
                          AppSegmented<CursorStyle>(
                            values: CursorStyle.values,
                            selected: settings.cursorStyle,
                            labelBuilder: (value) => value.label,
                            onChanged: (value) => app.updateSettings(settings.copyWith(cursorStyle: value)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Key bar'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppSwitchRow(
                            title: 'Show touch key bar',
                            subtitle: 'A row of terminal keys above the keyboard',
                            value: settings.showKeyBar,
                            onChanged: (value) => app.updateSettings(settings.copyWith(showKeyBar: value)),
                            divider: true,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final key in settings.keyBarKeys)
                                InputChip(
                                  label: Text(
                                    _keyLabels[key] ?? key,
                                    style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5),
                                  ),
                                  onDeleted: () {
                                    final next = List<String>.from(settings.keyBarKeys)..remove(key);
                                    app.updateSettings(settings.copyWith(keyBarKeys: next));
                                  },
                                  deleteIconColor: c.tertiaryText,
                                  backgroundColor: c.surfaceAlt,
                                  side: BorderSide.none,
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () async {
                                final available = _extraKeys.where((key) => !settings.keyBarKeys.contains(key)).toList();
                                if (available.isEmpty) {
                                  showToast(context, 'All extra keys are already on the bar');
                                  return;
                                }
                                final key = await showOptionSheet<String>(
                                  context,
                                  title: 'Add key',
                                  options: [
                                    for (final item in available)
                                      (value: item, label: _keyLabels[item] ?? item, subtitle: null, icon: Icons.keyboard_rounded),
                                  ],
                                );
                                if (key == null) return;
                                app.updateSettings(settings.copyWith(keyBarKeys: [...settings.keyBarKeys, key]));
                              },
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: Text('Add key', style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText, fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Sessions'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          AppSwitchRow(
                            title: 'Reconnect on return',
                            subtitle: 'Restore dropped SSH sessions when you come back to the app',
                            value: settings.resumeSessions,
                            onChanged: (value) => app.updateSettings(settings.copyWith(resumeSessions: value)),
                            icon: Icons.refresh_rounded,
                          ),
                          AppSwitchRow(
                            title: 'Keep the remote session with tmux',
                            subtitle: 'On by default: SSHLink sets up tmux automatically and reattaches after a reconnect',
                            value: settings.persistWithTmux,
                            onChanged: (value) => app.updateSettings(settings.copyWith(persistWithTmux: value)),
                            icon: Icons.layers_outlined,
                            divider: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Assistance'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          AppSwitchRow(
                            title: 'Command suggestions',
                            subtitle: 'Suggest commands from your history, snippets and library while you type',
                            value: settings.commandSuggestions,
                            onChanged: (value) => app.updateSettings(settings.copyWith(commandSuggestions: value)),
                            icon: Icons.auto_awesome_outlined,
                          ),
                          AppSwitchRow(
                            title: 'Quick AI bar',
                            subtitle: 'Show the AI prompt above the keyboard',
                            value: settings.aiQuickBar,
                            onChanged: (value) => app.updateSettings(settings.copyWith(aiQuickBar: value)),
                            icon: Icons.auto_fix_high_rounded,
                            divider: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('History'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppSwitchRow(
                            title: 'Remember commands',
                            subtitle: 'Collect commands typed in sessions',
                            value: settings.historyEnabled,
                            onChanged: (value) => app.updateSettings(settings.copyWith(historyEnabled: value)),
                            divider: true,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text('Keep last', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
                              const Spacer(),
                              Text(
                                '${settings.historyLimit}',
                                style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText),
                              ),
                            ],
                          ),
                          Slider(
                            value: settings.historyLimit.toDouble(),
                            min: 50,
                            max: 2000,
                            divisions: 39,
                            onChanged: settings.historyEnabled
                                ? (value) => app.updateSettings(settings.copyWith(historyLimit: value.round()))
                                : null,
                          ),
                          const SizedBox(height: 4),
                          SecondaryButton(
                            label: 'Clear command history',
                            icon: Icons.delete_sweep_outlined,
                            height: 46,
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
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Device discovery'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: AppSwitchRow(
                        title: 'Detect public IP',
                        subtitle: 'Runs curl ifconfig.me once per connection to show the device public address',
                        value: settings.detectPublicIp,
                        onChanged: (value) => app.updateSettings(settings.copyWith(detectPublicIp: value)),
                        icon: Icons.public_rounded,
                        divider: false,
                      ),
                    ),
                    const SizedBox(height: 20),
                    InfoBanner(
                      text: 'Per-host overrides live in the host editor. Changes here apply to sessions that do not override them.',
                      icon: Icons.info_outline_rounded,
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

class _PaletteRow extends StatelessWidget {
  const _PaletteRow({required this.palette, required this.selected, required this.onTap});
  final TerminalPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = palette.theme;
    return AppCard(
      padding: const EdgeInsets.all(11),
      radius: 16,
      shadow: false,
      border: true,
      color: selected ? c.surfaceAlt : c.surface,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 54,
            height: 40,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: theme.background, borderRadius: BorderRadius.circular(9)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 28, height: 4, decoration: BoxDecoration(color: theme.green, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 3),
                Container(width: 18, height: 4, decoration: BoxDecoration(color: theme.blue, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 3),
                Container(width: 24, height: 4, decoration: BoxDecoration(color: theme.yellow, borderRadius: BorderRadius.circular(2))),
              ],
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(palette.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5)),
          ),
          if (selected) Icon(Icons.check_circle_rounded, size: 19, color: c.primaryText),
        ],
      ),
    );
  }
}
