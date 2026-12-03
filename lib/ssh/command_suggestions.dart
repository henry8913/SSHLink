import 'dart:convert';

/// One completion shown while the user types a command in the terminal.
class CommandSuggestion {
  const CommandSuggestion({
    required this.command,
    this.description = '',
    this.source = 'library',
  });

  final String command;
  final String description;

  /// Where the suggestion came from: history, snippet or library.
  final String source;

  bool get isHistory => source == 'history';
}

/// Returns command completions for [input], ranked so the shortest and most
/// personal (history) commands come first.
///
/// Only prefix completions are returned: accepting a suggestion always appends
/// the missing characters instead of replacing what the user already typed.
List<CommandSuggestion> suggestCommands(
  String input,
  Iterable<CommandSuggestion> pool, {
  int limit = 6,
}) {
  final query = input.trimLeft().toLowerCase();
  if (query.length < 2) return const [];

  final seen = <String>{};
  final matches = <CommandSuggestion>[];

  for (final item in pool) {
    final command = item.command.trim();
    if (command.isEmpty || command.contains('\n')) continue;
    final lower = command.toLowerCase();
    if (lower == query || !lower.startsWith(query)) continue;
    if (!seen.add(lower)) continue;
    matches.add(item);
  }

  int rank(CommandSuggestion item) => item.isHistory ? 0 : item.source == 'snippet' ? 1 : 2;
  matches.sort((a, b) {
    final byLength = a.command.length.compareTo(b.command.length);
    if (byLength != 0) return byLength;
    final bySource = rank(a).compareTo(rank(b));
    if (bySource != 0) return bySource;
    return a.command.toLowerCase().compareTo(b.command.toLowerCase());
  });

  return matches.take(limit).toList();
}


/// Extracts the command after the shell prompt from a visible terminal line.
///
/// The terminal is a canvas, so the composer can read the current line from the
/// buffer instead of relying only on the keystroke tracker. This keeps
/// suggestions working with tmux, wrapped prompts and edited lines.
String commandFromPromptLine(String line) {
  final text = line.trimRight();
  if (text.isEmpty) return '';

  // Windows PowerShell and cmd prompts end with a path and `>`.
  final windows = RegExp(r'^(?:PS\s.*|[A-Za-z]:\\.*)>\s*(.*)$').firstMatch(text);
  if (windows != null) return windows.group(1)!.trimLeft();

  final marker = RegExp(r'(?:^|[\s:/~])(?:\$|#|%|❯|➜|λ)\s+(.*)$').firstMatch(text);
  final value = marker?.group(1) ?? text;
  return value.trimLeft();
}


/// Reads the command names printed by `compgen -c` (or a PATH scan) and keeps
/// the ones that are safe to show as completions.
List<String> parseRemoteCommands(String output) {
  final seen = <String>{};
  final result = <String>[];
  for (final raw in const LineSplitter().convert(output)) {
    final line = raw.trim();
    if (line.isEmpty || line.length > 80) continue;
    if (!RegExp(r'^[A-Za-z0-9_./+:@%-]+$').hasMatch(line)) continue;
    if (!seen.add(line)) continue;
    result.add(line);
    if (result.length >= 4000) break;
  }
  result.sort();
  return result;
}
