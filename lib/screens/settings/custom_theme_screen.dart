import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fonts/font_catalog.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/custom_theme_codec.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';

class CustomThemeScreen extends StatelessWidget {
  const CustomThemeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final settings = app.settings;
    final palette = TerminalPalette.customPalette(settings.customTerminalColors);
    final fontFamily = fontFamilyFor(settings.terminalFontId, settings.importedFonts);

    Color current(String key) {
      final value = settings.customTerminalColors[key];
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
      await app.updateSettings(settings.copyWith(
        terminalPaletteId: TerminalPalette.customId,
        customTerminalColors: {...settings.customTerminalColors, key: picked.toARGB32()},
      ));
    }

    Future<void> importTheme() async {
      try {
        final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['json']);
        if (files.isEmpty) return;
        final file = files.first;
        final text = file.path != null
            ? await File(file.path!).readAsString()
            : String.fromCharCodes(await file.readAsBytes());
        final colors = parseCustomThemeJson(text);
        if (colors == null) {
          if (context.mounted) {
            showToast(context, 'This file is not a supported colour scheme', icon: Icons.error_outline_rounded, error: true);
          }
          return;
        }
        await app.updateSettings(settings.copyWith(
          terminalPaletteId: TerminalPalette.customId,
          customTerminalColors: {...settings.customTerminalColors, ...colors},
        ));
        if (context.mounted) showToast(context, 'Theme imported', icon: Icons.check_circle_outline_rounded);
      } catch (error) {
        if (context.mounted) showToast(context, 'Cannot import theme: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }

    Future<void> shareTheme() async {
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        text: encodeCustomThemeJson(settings.customTerminalColors),
        subject: 'SSHLink theme',
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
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
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.theme.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.theme.foreground.withValues(alpha: 0.12)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r'deploy@prod-api-01:~$ ls -la',
                            style: TextStyle(fontFamily: fontFamily, fontSize: 13, color: palette.theme.foreground),
                          ),
                          const SizedBox(height: 8),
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
                            onPressed: shareTheme,
                            icon: const Icon(Icons.ios_share_rounded, size: 18),
                            label: const Text('Share'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () => app.updateSettings(settings.copyWith(customTerminalColors: const {})),
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('Reset custom colours'),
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
