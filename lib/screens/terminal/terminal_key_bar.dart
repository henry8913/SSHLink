import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import '../../core/theme/app_theme.dart';

class TerminalKeyBar extends StatelessWidget {
  const TerminalKeyBar({
    super.key,
    required this.theme,
    required this.keys,
    required this.ctrlActive,
    required this.altActive,
    required this.shiftActive,
    required this.metaActive,
    required this.keyboardOpen,
    required this.onKey,
    required this.onQuickCommands,
    required this.onExtendedKeys,
    required this.onAttach,
    required this.historyMode,
    required this.onToggleHistory,
  });

  final TerminalTheme theme;
  final List<String> keys;
  final bool ctrlActive;
  final bool altActive;
  final bool shiftActive;
  final bool metaActive;
  final bool keyboardOpen;
  final ValueChanged<String> onKey;
  final VoidCallback onQuickCommands;
  final VoidCallback onExtendedKeys;
  final VoidCallback onAttach;
  final bool historyMode;
  final VoidCallback onToggleHistory;

  static const _labels = <String, String>{
    'esc': 'esc',
    'tab': 'tab',
    'ctrl': '⌃',
    'alt': '⌥',
    'shift': '⇧',
    'meta': '⌘',
    'ctrl-c': '⌃C',
    'enter': '↵',
    'up': '↑',
    'down': '↓',
    'left': '←',
    'right': '→',
    'home': 'home',
    'end': 'end',
    'pgup': 'pg↑',
    'pgdn': 'pg↓',
    'q': 'q',
    'slash': '/',
    'dash': '-',
    'pipe': '|',
    'tilde': '~',
    'colon': ':',
    'delete': 'del',
    'ctrl-d': '⌃D',
    'ctrl-z': '⌃Z',
    'ctrl-l': '⌃L',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: theme.background,
        border: Border(top: BorderSide(color: theme.foreground.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 4),
          _BarAction(
            icon: Icons.data_object_rounded,
            tooltip: 'Quick commands',
            theme: theme,
            onTap: onQuickCommands,
          ),
          const SizedBox(width: 3),
          _BarAction(
            icon: Icons.attach_file_rounded,
            tooltip: 'Attach file',
            theme: theme,
            onTap: onAttach,
          ),
          const SizedBox(width: 3),
          _BarAction(
            icon: Icons.history_rounded,
            tooltip: historyMode ? 'History mode on' : 'History mode',
            theme: theme,
            onTap: onToggleHistory,
            highlight: historyMode,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Stack(
              children: [
                ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  itemCount: keys.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 5),
                  itemBuilder: (context, index) {
                    final key = keys[index];
                    final active = (key == 'ctrl' && ctrlActive) ||
                        (key == 'alt' && altActive) ||
                        (key == 'shift' && shiftActive) ||
                        (key == 'meta' && metaActive);
                    return Center(
                      child: _Key(
                        label: _labels[key] ?? key,
                        active: active,
                        theme: theme,
                        onTap: () => onKey(key),
                      ),
                    );
                  },
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 12,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.background.withValues(alpha: 0),
                            theme.background.withValues(alpha: 0),
                            theme.background,
                          ],
                          stops: const [0, 0.45, 1],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _BarAction(
            icon: Icons.functions_rounded,
            tooltip: 'Function keys',
            theme: theme,
            onTap: onExtendedKeys,
          ),
          const SizedBox(width: 2),
          Container(
            width: 1,
            height: 22,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            color: theme.foreground.withValues(alpha: 0.08),
          ),
          IconButton(
            onPressed: () => onKey('keyboard'),
            tooltip: keyboardOpen ? 'Hide keyboard' : 'Show keyboard',
            visualDensity: VisualDensity.compact,
            style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            constraints: const BoxConstraints.tightFor(width: 38, height: 42),
            padding: EdgeInsets.zero,
            icon: Icon(
              keyboardOpen ? Icons.keyboard_hide_rounded : Icons.keyboard_rounded,
              size: 18,
              color: theme.foreground.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.active, required this.theme, required this.onTap});
  final String label;
  final bool active;
  final TerminalTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? theme.cursor : theme.foreground.withValues(alpha: 0.075),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          constraints: const BoxConstraints(minWidth: 27),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.monoFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: active ? theme.background : theme.foreground.withValues(alpha: 0.75),
            ),
          ),
        ),
      ),
    );
  }
}


class _BarAction extends StatelessWidget {
  const _BarAction({
    required this.icon,
    required this.tooltip,
    required this.theme,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String tooltip;
  final TerminalTheme theme;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 28, height: 34),
      iconSize: 16.5,
      icon: Icon(icon, color: highlight ? theme.cursor : theme.foreground.withValues(alpha: 0.65)),
    );
  }
}
