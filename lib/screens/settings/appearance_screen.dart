import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/app_settings.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final settings = app.settings;
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'Appearance', leading: BackButtonCircle()),
            Expanded(
              child: ResponsivePage(
                maxWidth: 680,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const AppPageHeader(title: 'Appearance', subtitle: 'Make it feel like yours', compact: true),
                    const SectionLabel('Theme'),
                    Row(
                      children: [
                        for (final mode in AppThemeMode.values) ...[
                          Expanded(
                            child: _ThemePreview(
                              mode: mode,
                              selected: settings.themeMode == mode,
                              onTap: () => app.setThemeMode(mode),
                            ),
                          ),
                          if (mode != AppThemeMode.values.last) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 24),
                    const SectionLabel('Accent'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final preset in AccentPreset.all)
                                GestureDetector(
                                  onTap: () => app.setAccent(preset.name),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: preset.color,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: settings.accentName == preset.name ? c.primaryText : c.separator,
                                            width: settings.accentName == preset.name ? 2.2 : 1,
                                          ),
                                        ),
                                        child: settings.accentName == preset.name
                                            ? Icon(Icons.check_rounded, size: 18, color: preset.foreground)
                                            : null,
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        preset.name,
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 10.5,
                                          fontWeight: settings.accentName == preset.name ? FontWeight.w700 : FontWeight.w500,
                                          color: settings.accentName == preset.name ? c.primaryText : c.secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'The accent is used for the send action, the terminal cursor and focus rings. The interface stays neutral.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.45, color: c.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionLabel('Preview'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              HostAvatar(iconKey: 'server', colorIndex: 1, size: 44),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('prod-api-01', style: Theme.of(context).textTheme.titleMedium),
                                    Text(
                                      'deploy@10.0.0.42:22',
                                      style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: c.secondaryText),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(99)),
                                child: Text(
                                  'Connect',
                                  style: TextStyle(fontFamily: 'Manrope', fontSize: 11, fontWeight: FontWeight.w700, color: c.onAccent),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              '● online   ·   up 41 days   ·   2 sessions',
                              style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    InfoBanner(
                      text: 'SSHLink follows the system appearance by default. Per-host terminal themes override the global terminal palette.',
                      icon: Icons.contrast_rounded,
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

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.mode, required this.selected, required this.onTap});
  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDarkPreview = mode == AppThemeMode.dark;
    final isLightPreview = mode == AppThemeMode.light;
    final cardColor = isDarkPreview
        ? const Color(0xFF1B1D21)
        : isLightPreview
            ? Colors.white
            : (context.isDark ? const Color(0xFF26282C) : Colors.white);
    final ink = isDarkPreview ? Colors.white : const Color(0xFF1A1A1A);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? c.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? c.primaryText : c.separator, width: selected ? 1.6 : 1),
        ),
        child: Column(
          children: [
            Container(
              height: 74,
              decoration: BoxDecoration(
                color: isDarkPreview ? const Color(0xFF101114) : const Color(0xFFF5F4F2),
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(width: 32, height: 5, decoration: BoxDecoration(color: ink.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(3))),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    height: 20,
                    decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(6)),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    child: Row(
                      children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Container(width: 34, height: 4, decoration: BoxDecoration(color: ink.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2))),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(width: 26, height: 4, decoration: BoxDecoration(color: ink.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(2))),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(Icons.check_circle_rounded, size: 13, color: c.primaryText),
                  const SizedBox(width: 4),
                ],
                Text(
                  mode.label,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? c.primaryText : c.secondaryText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
