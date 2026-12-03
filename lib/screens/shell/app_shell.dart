import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../ssh/session_manager.dart';
import '../terminal/terminal_screen.dart';
import '../hosts/host_editor_screen.dart';
import '../hosts/hosts_screen.dart';
import '../sessions/sessions_screen.dart';
import '../settings/settings_screen.dart';
import '../snippets/snippets_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  /// Lets deep links and App Intents jump to a tab from outside the widget.
  static final ValueNotifier<int> requestedTab = ValueNotifier<int>(-1);

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = const int.fromEnvironment('SSHLINK_START_TAB');
  static const _demoOnLaunch = bool.fromEnvironment('SSHLINK_DEMO_ON_LAUNCH');

  @override
  void initState() {
    super.initState();
    AppShell.requestedTab.addListener(_onRequestedTab);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final state = context.read<AppState>();
      if (_demoOnLaunch || state.pendingDemo) {
        state.pendingDemo = false;
        final session = context.read<SessionManager>().openDemo();
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
        return;
      }
      final restored = await context.read<SessionManager>().restoreOpenSessions();
      if (restored != null && mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminalScreen(session: restored)));
      }
    });
  }

  void _onRequestedTab() {
    final value = AppShell.requestedTab.value;
    if (value < 0) return;
    AppShell.requestedTab.value = -1;
    if (mounted && value != _index) setState(() => _index = value);
  }

  @override
  void dispose() {
    AppShell.requestedTab.removeListener(_onRequestedTab);
    super.dispose();
  }

  static const _items = <NavItem>[
    NavItem(label: 'Hosts', icon: Icons.dns_outlined, selectedIcon: Icons.dns_rounded),
    NavItem(label: 'Sessions', icon: Icons.terminal_outlined, selectedIcon: Icons.terminal_rounded),
    NavItem(label: 'Snippets', icon: Icons.bolt_outlined, selectedIcon: Icons.bolt_rounded),
  ];

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  Future<void> _newHost() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostEditorScreen()));
  }

  List<Widget> get _screens => [
        HostsScreen(),
        SessionsScreen(onBrowseHosts: () => _select(0)),
        const SnippetsScreen(),
        const SettingsScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;
    final appIndex = _index.clamp(0, 3);

    final content = IndexedStack(
      index: appIndex,
      children: _screens,
    );

    const desktopItems = <NavItem>[
      ..._items,
      NavItem(label: 'Settings', icon: Icons.settings_outlined, selectedIcon: Icons.settings_rounded),
    ];

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () => _select(0),
      const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () => _select(1),
      const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () => _select(2),
      const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () => _select(3),
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => _select(0),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => _select(1),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => _select(2),
      const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => _select(3),
      const SingleActivator(LogicalKeyboardKey.keyN, meta: true): _newHost,
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): _newHost,
    };

    final overlayStyle = context.isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    if (!wide) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
        ),
        child: CallbackShortcuts(
        bindings: shortcuts,
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: c.background,
            resizeToAvoidBottomInset: true,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Expanded(child: content),
                  SafeArea(
                    top: false,
                    child: Builder(
                      builder: (context) {
                        // The settings tab uses index 3, which the floating bar
                        // renders as a highlighted circular action.
                        return FloatingNavBar(
                          selectedIndex: appIndex,
                          items: _items,
                          onSelect: _select,
                          onSettings: () => _select(3),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: c.background,
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SideNav(
                  selectedIndex: appIndex,
                  onSelect: _select,
                  items: desktopItems,
                  onNew: _newHost,
                  footer: _VaultFooter(
                    hosts: app.hosts.length,
                    keys: app.keys.length,
                    onTap: () => _select(3),
                  ),
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _VaultFooter extends StatelessWidget {
  const _VaultFooter({required this.hosts, required this.keys, required this.onTap});
  final int hosts;
  final int keys;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(13),
      radius: 16,
      shadow: false,
      border: true,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: c.brand.withValues(alpha: 0.32), borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.shield_rounded, size: 17, color: c.onBrand),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Local vault', style: TextStyle(fontFamily: 'Manrope', fontSize: 12, fontWeight: FontWeight.w700, color: c.primaryText)),
                Text(
                  '$hosts hosts · $keys keys',
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 10, color: c.tertiaryText),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 16, color: c.tertiaryText),
        ],
      ),
    );
  }
}
