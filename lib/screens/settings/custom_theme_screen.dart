import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:provider/provider.dart';

import '../../core/fonts/font_catalog.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/custom_theme_codec.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../ssh/session_manager.dart';
import 'theme_apply_sheet.dart';

class CustomThemeScreen extends StatefulWidget {
  const CustomThemeScreen({
    super.key,
    this.initialColors,
    this.initialName,
    this.basePaletteId = TerminalPalette.customId,
  });

  /// When opened from a preset, the editor starts with its colours so the user
  /// can tweak one value instead of building a theme from scratch.
  final Map<String, int>? initialColors;
  final String? initialName;
  final String basePaletteId;

  @override
  State<CustomThemeScreen> createState() => _CustomThemeScreenState();
}

class _CustomThemeScreenState extends State<CustomThemeScreen> {
  Map<String, int>? _colors;

  void _syncSessionsToCustom() {
    for (final session in context.read<SessionManager>().sessions) {
      if (session.paletteId == widget.basePaletteId || session.paletteId == TerminalPalette.customId) {
        session.updateAppearance(palette: TerminalPalette.customId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final settings = app.settings;
    _colors ??= widget.initialColors ?? settings.customTerminalColors;
    final colors = _colors!;
    final palette = TerminalPalette.customPalette(colors);
    final fontFamily = fontFamilyFor(settings.terminalFontId, settings.importedFonts);

    Color current(String key) {
      final value = colors[key];
      if (value != null) return Color(value);
      final base = TerminalPalette.byId('graphite').theme;
      return switch (key) {
        'background' => base.background,
        'foreground' => base.foreground,
        'cursor' => base.cursor,
        'selection' => base.selection,
        'black' => base.black,
        'red' => base.red,
        'green' => base.green,
        'yellow' => base.yellow,
        'blue' => base.blue,
        'magenta' => base.magenta,
        'cyan' => base.cyan,
        'white' => base.white,
        'brightBlack' => base.brightBlack,
        'brightRed' => base.brightRed,
        'brightGreen' => base.brightGreen,
        'brightYellow' => base.brightYellow,
        'brightBlue' => base.brightBlue,
        'brightMagenta' => base.brightMagenta,
        'brightCyan' => base.brightCyan,
        _ => base.brightWhite,
      };
    }

    Future<void> edit(String key) async {
      final picked = await _pickColor(context, current(key));
      if (picked == null || !context.mounted) return;
      final next = {...colors, key: picked.toARGB32()};
      setState(() => _colors = next);
      await app.updateSettings(settings.copyWith(
        terminalPaletteId: TerminalPalette.customId,
        customTerminalColors: next,
      ));
      if (mounted) _syncSessionsToCustom();
    }

    Future<void> importTheme() async {
      try {
        final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['json']);
        if (files.isEmpty) return;
        final file = files.first;
        final text = file.path != null
            ? await File(file.path!).readAsString()
            : String.fromCharCodes(await file.readAsBytes());
        final imported = parseCustomThemeJson(text);
        if (imported == null) {
          if (context.mounted) {
            showToast(context, 'This file is not a supported colour scheme', icon: Icons.error_outline_rounded, error: true);
          }
          return;
        }
        final merged = {...colors, ...imported};
        setState(() => _colors = merged);
        await app.updateSettings(settings.copyWith(
          terminalPaletteId: TerminalPalette.customId,
          customTerminalColors: merged,
        ));
        if (mounted) _syncSessionsToCustom();
        if (context.mounted) showToast(context, 'Theme imported', icon: Icons.check_circle_outline_rounded);
      } catch (error) {
        if (context.mounted) showToast(context, 'Cannot import theme: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }

    Future<void> applyTheme() async {
      final choice = await showThemeApplySheet(context, paletteName: 'Custom theme', hosts: app.hosts);
      if (choice == null || !context.mounted) return;
      await app.updateSettings(settings.copyWith(customTerminalColors: colors));
      await app.applyTerminalTheme(
        TerminalPalette.customId,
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
        if (applies) session.updateAppearance(palette: TerminalPalette.customId);
      }
      if (context.mounted) {
        showToast(context, 'Custom theme applied', icon: Icons.check_circle_outline_rounded);
      }
    }

    Future<void> resetTheme() async {
      setState(() => _colors = const {});
      await app.updateSettings(settings.copyWith(
        customTerminalColors: const {},
        terminalPaletteId: 'graphite',
      ));
      if (!context.mounted) return;
      for (final session in context.read<SessionManager>().sessions) {
        if (session.host.terminalPaletteId == null) {
          session.updateAppearance(palette: 'graphite');
        }
      }
    }

    Future<void> exportTheme() async {
      final json = encodeCustomThemeJson(settings.customTerminalColors);
      try {
        final uri = await FilePicker.saveFile(
          dialogTitle: 'Save SSHLink theme',
          fileName: 'sshlink-theme.json',
          bytes: Uint8List.fromList(utf8.encode(json)),
          mimeType: 'application/json',
        );
        if (!context.mounted) return;
        showToast(
          context,
          uri == null ? 'Export cancelled' : 'Theme exported',
          icon: uri == null ? Icons.info_outline_rounded : Icons.check_rounded,
        );
      } catch (error) {
        if (context.mounted) showToast(context, 'Export failed: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'Custom theme', leading: BackButtonCircle()),
            Expanded(
              child: ResponsivePage(
                maxWidth: 700,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: ListView(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.theme.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.theme.foreground.withValues(alpha: 0.12)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              style: TextStyle(fontFamily: fontFamily, fontSize: 12.5, height: 1.45),
                              children: [
                                TextSpan(text: 'pi@raspberrypi', style: TextStyle(color: palette.theme.green)),
                                TextSpan(text: ':', style: TextStyle(color: palette.theme.foreground)),
                                TextSpan(text: '~', style: TextStyle(color: palette.theme.blue)),
                                TextSpan(text: r'$ ', style: TextStyle(color: palette.theme.yellow)),
                                TextSpan(text: 'ls -la', style: TextStyle(color: palette.theme.foreground)),
                                TextSpan(text: '▌', style: TextStyle(color: palette.theme.cursor)),
                              ],
                            ),
                          ),
                          Text(
                            'drwxr-xr-x  4 pi  pi   4096  .',
                            style: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.5, color: palette.theme.brightBlack),
                          ),
                          Text(
                            '-rw-r--r--  1 pi  pi    812  notes.txt',
                            style: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.5, color: palette.theme.foreground),
                          ),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                color: palette.theme.selection,
                                child: Text(
                                  'selected text',
                                  style: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.5, color: palette.theme.foreground),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'bash: warning: disk almost full',
                            style: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.5, color: palette.theme.yellow),
                          ),
                          Text(
                            'error: permission denied',
                            style: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.5, color: palette.theme.red),
                          ),
                          Text(
                            'done.',
                            style: TextStyle(fontFamily: fontFamily, fontSize: 12, height: 1.5, color: palette.theme.green),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final key in customThemeKeys.skip(4))
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: current(key),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (widget.initialName != null) ...[
                      const SizedBox(height: 10),
                      InfoBanner(
                        text: 'Started from ${widget.initialName}. Change any colour to make it Custom.',
                        icon: Icons.palette_outlined,
                      ),
                    ],
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: 'Use this theme',
                      icon: Icons.check_rounded,
                      onPressed: applyTheme,
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Interface'),
                    AppCard(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          for (final key in const ['background', 'foreground', 'cursor', 'selection'])
                            _ColorRow(
                              label: customThemeLabels[key]!,
                              color: current(key),
                              onTap: () => edit(key),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('Terminal colours'),
                    AppCard(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          for (final key in customThemeKeys.skip(4))
                            _ColorRow(
                              label: customThemeLabels[key]!,
                              color: current(key),
                              onTap: () => edit(key),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: importTheme,
                            icon: const Icon(Icons.file_open_outlined, size: 18),
                            label: const Text('Import'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: exportTheme,
                            icon: const Icon(Icons.save_alt_rounded, size: 18),
                            label: const Text('Export'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: resetTheme,
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('Reset to Graphite'),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'You can switch back to any preset theme at any time in Terminal settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.tertiaryText),
                      ),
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

Future<Color?> _pickColor(BuildContext context, Color initial) {
  var picked = initial;
  return showDialog<Color>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Pick a colour'),
      content: SingleChildScrollView(
        child: ColorPicker(
          pickerColor: initial,
          onColorChanged: (value) => picked = value,
          enableAlpha: true,
          displayThumbColor: true,
          labelTypes: const [],
          pickerAreaHeightPercent: 0.6,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, picked), child: const Text('Use')),
      ],
    ),
  );
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hex = color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase();
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.primaryText.withValues(alpha: 0.15)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: c.primaryText)),
            ),
            Text('#${hex.substring(2)}', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: c.tertiaryText)),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: c.tertiaryText),
          ],
        ),
      ),
    );
  }
}
