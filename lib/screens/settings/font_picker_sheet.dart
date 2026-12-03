import 'package:flutter/material.dart';

import '../../core/fonts/font_catalog.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/sheets.dart';
import '../../data/models/imported_font.dart';

Future<String?> showTerminalFontPicker(
  BuildContext context, {
  required String selectedId,
  required List<ImportedFont> imported,
  ValueChanged<ImportedFont>? onDelete,
}) {
  return showAppSheet<String>(
    context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: 'Terminal font', onClose: () => Navigator.pop(sheetContext)),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const _SheetLabel('Bundled'),
              for (final font in bundledTerminalFonts)
                _FontRow(
                  label: font.label,
                  family: font.family,
                  selected: selectedId == font.id,
                  onTap: () => Navigator.pop(sheetContext, font.id),
                ),
              if (imported.isNotEmpty) ...[
                const SizedBox(height: 14),
                const _SheetLabel('Imported'),
                for (final font in imported)
                  _FontRow(
                    label: font.label,
                    family: font.family,
                    selected: selectedId == font.id,
                    onTap: () => Navigator.pop(sheetContext, font.id),
                    onDelete: onDelete == null
                        ? null
                        : () {
                            onDelete(font);
                            Navigator.pop(sheetContext);
                          },
                  ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 9.5,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
          color: c.tertiaryText,
        ),
      ),
    );
  }
}

class _FontRow extends StatelessWidget {
  const _FontRow({
    required this.label,
    required this.family,
    required this.selected,
    required this.onTap,
    this.onDelete,
  });

  final String label;
  final String family;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: c.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? c.primaryText.withValues(alpha: 0.35) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: family,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.primaryText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Aa 0O1lI {} =>  ~/ssh',
                      style: TextStyle(fontFamily: family, fontSize: 11.5, color: c.secondaryText),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, size: 20, color: c.primaryText),
              if (onDelete != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.tertiaryText),
                  onPressed: onDelete,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
