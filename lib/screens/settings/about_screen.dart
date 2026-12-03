import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/logo.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import 'settings_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'About', leading: BackButtonCircle()),
            Expanded(
              child: ResponsivePage(
                maxWidth: 620,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          const AppLogo(size: 84),
                          const SizedBox(height: 18),
                          Text('SSHLink', style: Theme.of(context).textTheme.displaySmall),
                          const SizedBox(height: 4),
                          Text(
                            'Version 1.0.0 · build 1',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.secondaryText),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'A private SSH workspace with one codebase for iOS, Android, macOS, Windows and Linux.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 13, height: 1.5, color: c.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: const [
                          _AboutRow(icon: Icons.terminal_rounded, title: 'Real terminal', body: 'xterm-256color with scrollback, selection, touch keys and themes.'),
                          _AboutRow(icon: Icons.lock_outline_rounded, title: 'Local vault', body: 'AES-256-GCM encryption. No account, no cloud, no telemetry.'),
                          _AboutRow(icon: Icons.devices_rounded, title: 'Five platforms', body: 'Same Flutter codebase on phone, tablet and desktop.'),
                          _AboutRow(icon: Icons.folder_open_rounded, title: 'SSH, SFTP and tunnels', body: 'Everything needed for day-to-day server work.'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                      child: Column(
                        children: [
                          AppSelectRow<String>(
                            title: 'Open source licences',
                            subtitle: 'Flutter, DartSSH2, xterm.dart, Manrope and JetBrains Mono',
                            valueLabel: '',
                            icon: Icons.description_outlined,
                            onTap: () => showLicensePage(
                              context: context,
                              applicationName: 'SSHLink',
                              applicationVersion: '1.0.0',
                              applicationIcon: const AppLogo(size: 54),
                            ),
                          ),
                          AppSelectRow<String>(
                            title: 'Keyboard shortcuts',
                            subtitle: 'Desktop and hardware keyboard',
                            valueLabel: '',
                            icon: Icons.keyboard_command_key_rounded,
                            onTap: () => showKeyboardShortcuts(context),
                          ),
                          AppSelectRow<String>(
                            title: 'Privacy',
                            subtitle: 'No data collection. Nothing leaves the device.',
                            valueLabel: '',
                            icon: Icons.privacy_tip_outlined,
                            onTap: () => showAppSheet<void>(
                              context,
                              builder: (sheetContext) {
                                final sc = sheetContext.colors;
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SheetHeader(title: 'Privacy', onClose: () => Navigator.pop(sheetContext)),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                                      child: Text(
                                        'SSHLink has no account system and makes no analytics or advertising requests. Hosts, snippets, keys and passwords are stored on this device. Credentials are encrypted with AES-256-GCM; the vault key lives in the platform keychain where available.\n\nNetwork requests are made only to the SSH servers you configure. Backups are created only when you request them.',
                                        style: TextStyle(fontFamily: 'Manrope', fontSize: 13, height: 1.55, color: sc.secondaryText),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: OutlinedButton.icon(
                                          onPressed: () => launchUrl(
                                            Uri.parse(AppLinks.privacyPolicy),
                                            mode: LaunchMode.externalApplication,
                                          ),
                                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                          label: const Text('Open the full privacy policy'),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            divider: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(AppRadius.md)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Independent project',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12, fontWeight: FontWeight.w700, color: c.primaryText),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'SSHLink is an original, independent implementation. It is not affiliated with, endorsed by, or derived from any other SSH client.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.45, color: c.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Column(
                        children: [
                          const AppGlyph(size: 22),
                          const SizedBox(height: 6),
                          Text(
                            'Built for people who live in the terminal.',
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.tertiaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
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

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconTile(icon: icon, size: 36, radius: 11),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(body, style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.4, color: c.secondaryText)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
