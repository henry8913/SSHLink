import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/layout.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../platform/system_settings.dart';
import '../../core/pro/pro_config.dart';
import '../../core/pro/pro_gate.dart';
import '../../ssh/terminal_session.dart';
import '../dashboard/dashboard_screen.dart';
import '../tools/multi_exec_screen.dart';
import '../../data/app_state.dart';
import '../../ssh/session_manager.dart';
import '../keychain/keychain_screen.dart';
import '../pro/pro_paywall_screen.dart';
import '../terminal/terminal_screen.dart';
import '../terminal/terminal_tips_sheet.dart';
import 'about_screen.dart';
import 'ai_settings_screen.dart';
import 'app_lock_settings_screen.dart';
import 'appearance_screen.dart';
import 'data_settings_screen.dart';
import 'terminal_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.showBack = false});

  /// When opened as a route from a terminal, show a back button and a scaffold.
  final bool showBack;

  /// Explains why SSHLink asks for notification access before the system
  /// prompt appears, and returns false when the user declines.
  Future<bool> _showPermissionRationale(BuildContext context) async {
    final agreed = await showConfirmDialog(
      context,
      title: 'Allow session notifications?',
      message: 'SSHLink shows a local reminder when an SSH session stays open in the background, '
          'so you do not forget it. Notifications are created on this device and nothing is sent to SSHLink.',
      confirmLabel: 'Continue',
      icon: Icons.notifications_active_outlined,
    );
    if (!agreed) return false;
    return NotificationService.requestPermissions();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final settings = app.settings;
    final palette = TerminalPalette.resolve(settings.terminalPaletteId, Theme.of(context).brightness);
    final content = Column(
      children: [
        AppTopBar(
          title: 'Settings',
          leading: showBack ? const BackButtonCircle() : null,
          hideTitleOnNarrow: true,
          actions: [
            CircleIconButton(
              icon: Icons.info_outline_rounded,
              size: 40,
              tooltip: 'About SSHLink',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
            ),
          ],
        ),
        Expanded(
          child: ResponsivePage(
            maxWidth: 780,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                AppPageHeader(
                  title: 'Settings',
                  subtitle: 'Local vault · no account',
                  compact: true,
                ),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: AppSelectRow<String>(
                    title: 'SSHLink Pro',
                    subtitle: app.settings.proActive
                        ? (proPreview
                            ? 'Active · preview build · plans 4,99 €/month or 44,99 €/year'
                            : 'Active · plans 4,99 €/month or 44,99 €/year')
                        : 'Compare Free and Pro · 4,99 €/month or 44,99 €/year',
                    valueLabel: app.settings.proActive ? 'Plans' : 'Upgrade',
                    icon: Icons.workspace_premium_outlined,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProPaywallScreen()),
                    ),
                    divider: false,
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  radius: AppRadius.xl,
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: c.brand.withValues(alpha: 0.32),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(Icons.shield_rounded, size: 25, color: c.onBrand),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 7,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('Local vault', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 17)),
                                AppBadge(label: 'ENCRYPTED', color: c.success.withValues(alpha: 0.12), foreground: c.success),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${app.hosts.length} hosts · ${app.keys.length} keys · ${app.snippets.length} snippets',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText),
                            ),
                          ],
                        ),
                      ),
                      CircleIconButton(
                        icon: Icons.chevron_right_rounded,
                        size: 36,
                        background: c.surfaceAlt,
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeychainScreen())),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('Security'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Keychain',
                        subtitle: '${app.keys.length} keys · ${app.knownHosts.length} known hosts',
                        valueLabel: 'Manage',
                        icon: Icons.key_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KeychainScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'Command history',
                        subtitle: settings.historyEnabled ? 'Keeping the last ${settings.historyLimit} commands' : 'Disabled',
                        valueLabel: settings.historyEnabled ? 'On' : 'Off',
                        icon: Icons.history_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TerminalSettingsScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'App lock',
                        subtitle: settings.appLockEnabled
                            ? 'Face ID/Touch ID or app PIN · ${settings.appLockTimeoutSeconds == 0 ? 'immediate' : 'after ${settings.appLockTimeoutSeconds ~/ 60} min'}'
                            : 'Require Face ID/Touch ID or a PIN to open',
                        valueLabel: settings.appLockEnabled ? 'On' : 'Off',
                        icon: Icons.lock_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppLockSettingsScreen())),
                      ),
                      AppSwitchRow(
                        title: 'Session notifications',
                        subtitle: 'Show a notification when SSH sessions are open in the background',
                        value: settings.sessionNotifications,
                        onChanged: (value) async {
                          if (value) {
                            var granted = await NotificationService.notificationsEnabled();
                            if (!granted && context.mounted) {
                              granted = await _showPermissionRationale(context);
                            }
                            if (!granted) {
                              if (context.mounted) {
                                showToast(
                                  context,
                                  'Notifications are off for SSHLink. Enable them in system settings.',
                                  icon: Icons.notifications_off_outlined,
                                  error: true,
                                );
                              }
                              return;
                            }
                          }
                          if (context.mounted) {
                            await context.read<AppState>().updateSettings(settings.copyWith(sessionNotifications: value));
                          }
                        },
                        icon: Icons.notifications_active_outlined,
                      ),
                      if (settings.sessionNotifications) const _NotificationPermissionRow(),
                      AppSelectRow<String>(
                        title: 'Test notification',
                        subtitle: 'Check permissions and lock-screen delivery',
                        valueLabel: 'Send',
                        icon: Icons.notification_add_outlined,
                        onTap: () async {
                          final granted = await NotificationService.requestPermissions();
                          if (!granted) {
                            if (context.mounted) {
                              showToast(context, 'Enable notifications for SSHLink in system settings', icon: Icons.notifications_off_outlined, error: true);
                            }
                            return;
                          }
                          final sent = await NotificationService.showTest();
                          if (context.mounted) {
                            showToast(
                              context,
                              sent ? 'Test notification sent' : 'Cannot send notifications. Check system settings.',
                              icon: sent ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                              error: !sent,
                            );
                          }
                        },
                      ),
                      AppSwitchRow(
                        title: 'Confirm before closing a tab',
                        subtitle: 'Avoid dropping a session by accident',
                        value: settings.confirmOnClose,
                        onChanged: (value) => app.updateSettings(settings.copyWith(confirmOnClose: value)),
                        icon: Icons.tab_unselected_rounded,
                        divider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const SectionLabel('Appearance'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Theme',
                        subtitle: 'Light, dark or follow the system',
                        valueLabel: settings.themeMode.label,
                        icon: Icons.contrast_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppearanceScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'Accent colour',
                        subtitle: 'Buttons, highlights and the terminal cursor accent',
                        valueLabel: settings.accentName,
                        icon: Icons.palette_outlined,
                        divider: false,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppearanceScreen())),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('Terminal'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Terminal theme',
                        subtitle: palette.isLight ? 'Light palette' : 'Dark palette',
                        valueLabel: palette.name,
                        icon: Icons.terminal_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TerminalSettingsScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'Text size',
                        subtitle: 'Monospace font size in sessions',
                        valueLabel: '${settings.terminalFontSize.round()} pt',
                        icon: Icons.text_fields_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TerminalSettingsScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'Cursor',
                        subtitle: 'Block, underline or bar',
                        valueLabel: settings.cursorStyle.label,
                        icon: Icons.vertical_align_center_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TerminalSettingsScreen())),
                      ),
                      AppSwitchRow(
                        title: 'Touch key bar',
                        subtitle: 'Esc, Ctrl, Tab, arrows and symbols above the keyboard',
                        value: settings.showKeyBar,
                        onChanged: (value) => app.updateSettings(settings.copyWith(showKeyBar: value)),
                        icon: Icons.keyboard_rounded,
                        divider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('AI'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: AppSelectRow<String>(
                    title: 'AI commands',
                    subtitle: settings.aiEnabled
                        ? '${settings.aiModel} · ${app.aiApiKey == null || app.aiApiKey!.isEmpty ? 'no key' : 'key saved'}'
                        : 'Optional: generate commands with your own API key',
                    valueLabel: settings.aiEnabled ? 'On' : 'Off',
                    icon: Icons.auto_awesome_rounded,
                    divider: false,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiSettingsScreen())),
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('Data'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Backup & restore',
                        subtitle: 'Move your vault to another device',
                        valueLabel: 'Export / Import',
                        icon: Icons.import_export_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DataSettingsScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'Demo session',
                        subtitle: 'Try the terminal without a server',
                        valueLabel: 'Open',
                        icon: Icons.terminal_rounded,
                        divider: false,
                        onTap: () {
                          final session = context.read<SessionManager>().openDemo();
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('Pro tools'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Server dashboard',
                        subtitle: 'CPU, memory, disk, services and Docker',
                        valueLabel: 'Open',
                        icon: Icons.monitor_heart_outlined,
                        onTap: () async {
                          final unlocked = await requirePro(context, feature: 'server dashboard');
                          if (!unlocked || !context.mounted) return;
                          final value = await showOptionSheet<String>(
                            context,
                            title: 'Server dashboard',
                            subtitle: 'Choose a host',
                            options: [
                              for (final host in app.hosts)
                                (value: host.id, label: host.displayName, subtitle: host.connectionLine, icon: HostAvatar.iconFor(host.iconKey)),
                              (value: 'demo', label: 'Demo sandbox', subtitle: 'Simulated metrics', icon: Icons.science_outlined),
                            ],
                          );
                          if (value == null || !context.mounted) return;
                          final manager = context.read<SessionManager>();
                          TerminalSession session;
                          if (value == 'demo') {
                            session = manager.openDemo();
                          } else {
                            final host = app.hostById(value);
                            if (host == null) return;
                            try {
                              session = await manager.ensureConnected(host);
                            } catch (error) {
                              if (context.mounted) showToast(context, '$error', icon: Icons.error_outline_rounded, error: true);
                              return;
                            }
                          }
                          if (!context.mounted) return;
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashboardScreen(session: session)));
                        },
                      ),
                      AppSelectRow<String>(
                        title: 'Multi-exec',
                        subtitle: 'Run one command on several hosts',
                        valueLabel: 'Open',
                        icon: Icons.dynamic_feed_outlined,
                        onTap: () async {
                          final unlocked = await requirePro(context, feature: 'multi-exec');
                          if (!unlocked || !context.mounted) return;
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MultiExecScreen()));
                        },
                      ),
                      AppSelectRow<String>(
                        title: 'Session recording',
                        subtitle: 'Start and export from any terminal menu',
                        valueLabel: 'Info',
                        icon: Icons.fiber_manual_record_outlined,
                        divider: false,
                        onTap: () => showToast(
                          context,
                          'Open a terminal, tap … → Record session. Stop to share the transcript.',
                          icon: Icons.fiber_manual_record_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('Help'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'Terminal tips',
                        subtitle: 'Gestures, selection, AI, sessions and files',
                        valueLabel: 'Open',
                        icon: Icons.help_outline_rounded,
                        onTap: () => showTerminalTips(context),
                      ),
                      AppSelectRow<String>(
                        title: 'Keyboard shortcuts',
                        subtitle: 'Hardware keyboard on desktop and iPad',
                        valueLabel: 'View',
                        icon: Icons.keyboard_outlined,
                        divider: false,
                        onTap: () => showKeyboardShortcuts(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('About'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(
                    children: [
                      AppSelectRow<String>(
                        title: 'About SSHLink',
                        subtitle: 'Version 1.0.0 · build 1',
                        valueLabel: '',
                        icon: Icons.info_outline_rounded,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
                      ),
                      AppSelectRow<String>(
                        title: 'Open source licences',
                        subtitle: 'Flutter, DartSSH2, xterm.dart and fonts',
                        valueLabel: '',
                        icon: Icons.description_outlined,
                        divider: false,
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: 'SSHLink',
                          applicationVersion: '1.0.0',
                          applicationIcon: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(Icons.terminal_rounded, size: 40),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                Center(
                  child: Column(
                    children: [
                      Text(
                        'SSHLink  ·  1.0.0',
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.tertiaryText),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'No account. No cloud. Your keys stay with you.',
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
    );
    if (!showBack) return content;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(bottom: false, child: content),
    );
  }
}

Future<void> showKeyboardShortcuts(BuildContext context) {
  return showAppSheet<void>(
    context,
    builder: (sheetContext) {
      final c = sheetContext.colors;
      final items = <({String keys, String action})>[
        (keys: '⌘ / Ctrl + N', action: 'New host'),
        (keys: '⌘ / Ctrl + 1…4', action: 'Switch main tab'),
        (keys: 'Shift + PgUp / PgDn', action: 'Scroll terminal history'),
        (keys: 'Double tap', action: 'Select a word in the terminal'),
        (keys: 'Long press', action: 'Select and copy terminal text'),
        (keys: 'Ctrl / Alt key', action: 'Tap, then type the modified character'),
      ];
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: 'Keyboard shortcuts', subtitle: 'Hardware keyboard on desktop and iPad', onClose: () => Navigator.pop(sheetContext)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
            child: Column(
              children: [
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(7)),
                          child: Text(
                            item.keys,
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: c.primaryText),
                          ),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Text(
                            item.action,
                            textAlign: TextAlign.right,
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}


class _NotificationPermissionRow extends StatefulWidget {
  const _NotificationPermissionRow();

  @override
  State<_NotificationPermissionRow> createState() => _NotificationPermissionRowState();
}

class _NotificationPermissionRowState extends State<_NotificationPermissionRow> {
  bool? _enabled;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final value = await NotificationService.notificationsEnabled();
    if (mounted) setState(() => _enabled = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    return AppSelectRow<String>(
      title: 'Notification permission',
      subtitle: enabled == null
          ? 'Checking…'
          : enabled
              ? 'Allowed by the system'
              : 'Tap to allow, or open iOS Settings if it was already denied.',
      valueLabel: enabled == null ? '' : enabled ? 'On' : 'Allow',
      icon: enabled == false ? Icons.notifications_off_outlined : Icons.verified_outlined,
      onTap: () async {
        if (enabled == false) {
          final granted = await NotificationService.requestPermissions();
          if (!granted) {
            final opened = await NotificationService.openSettings();
            if (!opened) await SystemSettings.openAppSettings();
          }
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
        if (mounted) await _check();
      },
    );
  }
}
