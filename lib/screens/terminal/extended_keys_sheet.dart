import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart' show TerminalTheme;

import '../../core/theme/app_theme.dart';
import '../../core/theme/terminal_themes.dart';
import '../../ssh/terminal_session.dart';
import '../../core/widgets/sheets.dart';

/// Compact extended-key panel used by the `Fn` button.
///
/// Unlike a full-screen keyboard editor it stays around 45% of the screen and
/// keeps the terminal context visible.
Future<void> showExtendedKeys(BuildContext context, TerminalSession session) {
  final palette = TerminalPalette.resolve(session.paletteId, Theme.of(context).brightness);
  final theme = palette.theme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      return Container(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.46),
        decoration: BoxDecoration(
          color: theme.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 28, offset: Offset(0, -8))],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(top: 9, bottom: 4),
                decoration: BoxDecoration(
                  color: theme.foreground.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 10, 8),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: theme.green, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Extended keys',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: theme.foreground,
                            ),
                          ),
                          Text(
                            session.host.displayName,
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: theme.foreground.withValues(alpha: 0.45)),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      child: Text('Done', style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, color: theme.cursor)),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: theme.foreground.withValues(alpha: 0.08)),
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: _ExtendedKeysBody(session: session, theme: theme),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ExtendedKeysBody extends StatelessWidget {
  const _ExtendedKeysBody({required this.session, required this.theme});

  final TerminalSession session;
  final TerminalTheme theme;

  @override
  Widget build(BuildContext context) {
    final password = session.state.hasHostPassword(session.host.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Section(
          title: 'Function keys',
          theme: theme,
          children: [
            for (var i = 1; i <= 12; i++) _tile(theme, 'F$i', () => session.sendKeyBarKey('f$i'), width: 50),
          ],
        ),
        _Section(
          title: 'Editing',
          theme: theme,
          children: [
            _tile(theme, 'Tab', () => session.sendKeyBarKey('tab')),
            _tile(theme, 'Esc', () => session.sendKeyBarKey('esc')),
            _tile(theme, 'Ins', () => session.sendKeyBarKey('insert')),
            _tile(theme, '↵', () => session.sendKeyBarKey('enter'), width: 48),
            _tile(theme, '⏎', () => session.sendText('\n'), width: 48),
            _tile(theme, 'Del', () => session.sendKeyBarKey('delete')),
            _tile(theme, 'Home', () => session.sendKeyBarKey('home')),
            _tile(theme, 'End', () => session.sendKeyBarKey('end')),
            _tile(theme, 'PgUp', () => session.sendKeyBarKey('pgup')),
            _tile(theme, 'PgDn', () => session.sendKeyBarKey('pgdn')),
            _tile(theme, '↑', () => session.sendKeyBarKey('up')),
            _tile(theme, '↓', () => session.sendKeyBarKey('down')),
            _tile(theme, '←', () => session.sendKeyBarKey('left')),
            _tile(theme, '→', () => session.sendKeyBarKey('right')),
          ],
        ),
        _Section(
          title: 'Control',
          theme: theme,
          children: [
            _tile(theme, '⌃A', () => session.sendCtrl('a')),
            _tile(theme, '⌃C', () => session.sendCtrl('c')),
            _tile(theme, '⌃D', () => session.sendCtrl('d')),
            _tile(theme, '⌃E', () => session.sendCtrl('e')),
            _tile(theme, '⌃K', () => session.sendCtrl('k')),
            _tile(theme, '⌃L', () => session.sendCtrl('l')),
            _tile(theme, '⌃U', () => session.sendCtrl('u')),
            _tile(theme, '⌃W', () => session.sendCtrl('w')),
            _tile(theme, '⌃Z', () => session.sendCtrl('z')),
          ],
        ),
        _Section(
          title: 'Symbols',
          theme: theme,
          children: [
            for (final symbol in const ['|', '~', '/', '-', r'\', '*', '&', ';', '!', r'$', '#', '@', '"', "'", '(', ')', '[', ']', '{', '}', '<', '>', '=', '+', '%', '^', '_'])
              _tile(theme, symbol, () => session.sendText(symbol), width: 38),
          ],
        ),
        if (password) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final value = session.state.hostPassword(session.host.id);
                if (value == null) return;
                session.sendText(value);
                showToast(context, 'Password inserted', icon: Icons.password_rounded);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.foreground,
                side: BorderSide(color: theme.foreground.withValues(alpha: 0.18)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(0, 40),
              ),
              icon: Icon(Icons.password_rounded, size: 16, color: theme.cursor),
              label: Text('Insert saved password', style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: theme.foreground)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _tile(TerminalTheme theme, String label, VoidCallback onTap, {double width = 44}) {
    return SizedBox(
      width: width,
      height: 34,
      child: Material(
        color: theme.foreground.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.monoFamily,
                fontSize: 10.5,
                color: theme.foreground.withValues(alpha: 0.82),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.theme, required this.children});

  final String title;
  final TerminalTheme theme;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 7, top: 2),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 9,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
              color: theme.foreground.withValues(alpha: 0.35),
            ),
          ),
        ),
        Wrap(spacing: 6, runSpacing: 6, children: children),
        const SizedBox(height: 14),
      ],
    );
  }
}
