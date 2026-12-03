import 'dart:convert';

import 'terminal_themes.dart';

/// Reads a colour scheme from JSON. Accepts our flat format and the common
/// Windows Terminal scheme fields (`cursorColor`, `selectionBackground`, ...).
Map<String, int>? parseCustomThemeJson(String source) {
  Object? decoded;
  try {
    decoded = jsonDecode(source);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  final raw = decoded['colors'] is Map ? decoded['colors'] as Map : decoded;
  final colors = <String, int>{};
  for (final entry in raw.entries) {
    final key = normalizeThemeKey('${entry.key}');
    if (key == null) continue;
    final color = parseThemeColor(entry.value);
    if (color != null) colors[key] = color;
  }
  return colors.isEmpty ? null : colors;
}

String encodeCustomThemeJson(Map<String, int> colors) {
  final map = <String, String>{};
  for (final key in customThemeKeys) {
    final value = colors[key];
    if (value == null) continue;
    final hex = value.toRadixString(16).padLeft(8, '0').toUpperCase();
    final alpha = hex.substring(0, 2);
    map[key] = alpha == 'FF' ? '#${hex.substring(2)}' : '#$hex';
  }
  return const JsonEncoder.withIndent('  ').convert(map);
}

int? parseThemeColor(Object? value) {
  if (value is int) return value;
  if (value is! String) return null;
  var hex = value.trim().replaceFirst('#', '');
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  return int.tryParse(hex, radix: 16);
}

String? normalizeThemeKey(String key) {
  final compact = key.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
  const aliases = <String, String>{
    'background': 'background',
    'backgroundcolor': 'background',
    'foreground': 'foreground',
    'foregroundcolor': 'foreground',
    'cursor': 'cursor',
    'cursorcolor': 'cursor',
    'selection': 'selection',
    'selectionbackground': 'selection',
    'black': 'black',
    'red': 'red',
    'green': 'green',
    'yellow': 'yellow',
    'blue': 'blue',
    'magenta': 'magenta',
    'cyan': 'cyan',
    'white': 'white',
    'brightblack': 'brightBlack',
    'brightred': 'brightRed',
    'brightgreen': 'brightGreen',
    'brightyellow': 'brightYellow',
    'brightblue': 'brightBlue',
    'brightmagenta': 'brightMagenta',
    'brightcyan': 'brightCyan',
    'brightwhite': 'brightWhite',
  };
  return aliases[compact];
}
