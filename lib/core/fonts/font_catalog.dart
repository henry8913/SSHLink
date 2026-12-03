import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/imported_font.dart';

class TerminalFont {
  const TerminalFont({required this.id, required this.family, required this.label});

  final String id;
  final String family;
  final String label;
}

/// Programming fonts that ship with the app. All are licensed under the SIL
/// Open Font License; see assets/fonts/NOTICE.txt.
const bundledTerminalFonts = <TerminalFont>[
  TerminalFont(id: 'jetbrains', family: 'JetBrainsMono', label: 'JetBrains Mono'),
  TerminalFont(id: 'fira', family: 'FiraCode', label: 'Fira Code'),
  TerminalFont(id: 'plex', family: 'IBMPlexMono', label: 'IBM Plex Mono'),
  TerminalFont(id: 'source', family: 'SourceCodePro', label: 'Source Code Pro'),
  TerminalFont(id: 'cascadia', family: 'CascadiaCode', label: 'Cascadia Code'),
];

String fontFamilyFor(String? id, Iterable<ImportedFont> imported) {
  for (final font in imported) {
    if (font.id == id) return font.family;
  }
  for (final font in bundledTerminalFonts) {
    if (font.id == id) return font.family;
  }
  return bundledTerminalFonts.first.family;
}

String fontLabelFor(String? id, Iterable<ImportedFont> imported) {
  for (final font in imported) {
    if (font.id == id) return font.label;
  }
  for (final font in bundledTerminalFonts) {
    if (font.id == id) return font.label;
  }
  return bundledTerminalFonts.first.label;
}

/// Loads user-imported fonts at runtime. Bundled fonts are declared in
/// pubspec.yaml; imported files live in the app support directory.
class FontManager {
  const FontManager._();

  static final _loaded = <String>{};

  static Future<void> loadAll(Iterable<ImportedFont> fonts) async {
    for (final font in fonts) {
      try {
        final file = File(font.path);
        if (await file.exists()) {
          await _load(font.family, await file.readAsBytes());
        }
      } catch (_) {
        // A broken or removed file must never block the app.
      }
    }
  }

  static Future<ImportedFont?> importFromPicker() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['ttf', 'otf'],
    );
    if (files.isEmpty) return null;
    final file = files.first;
    final bytes = file.path != null
        ? await File(file.path!).readAsBytes()
        : await file.readAsBytes();
    if (bytes.length < 1024) {
      throw const FormatException('This file is not a valid font.');
    }
    final id = const Uuid().v4().substring(0, 8);
    final family = 'SSHLinkFont_$id';
    final directory = await getApplicationSupportDirectory();
    final folder = Directory('${directory.path}/fonts');
    await folder.create(recursive: true);
    final destination = File('${folder.path}/$id.ttf');
    await destination.writeAsBytes(bytes, flush: true);
    await _load(family, bytes);
    final name = file.name.replaceAll(RegExp(r'\.(ttf|otf)$', caseSensitive: false), '');
    return ImportedFont(id: id, label: name, family: family, path: destination.path);
  }

  static Future<void> _load(String family, Uint8List bytes) async {
    if (!_loaded.add(family)) return;
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}
