import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/fonts/font_catalog.dart';
import 'core/pro/pro_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/logo.dart';
import 'core/notifications/session_notifications.dart';
import 'core/widgets/security_dialogs.dart';
import 'data/app_state.dart';
import 'data/models/app_settings.dart';
import 'data/store.dart';
import 'platform/deep_links.dart';
import 'screens/lock/app_lock_gate.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/shell/app_shell.dart';
import 'screens/terminal/terminal_screen.dart';
import 'ssh/session_manager.dart';
import 'ssh/session_prompts.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class SshLinkApp extends StatefulWidget {
  const SshLinkApp({super.key});

  @override
  State<SshLinkApp> createState() => _SshLinkAppState();
}

class _SshLinkAppState extends State<SshLinkApp> {
  late final Future<void> _bootstrap;
  AppState? _appState;
  SessionManager? _sessions;
  Object? _error;
  Uri? _pendingDeepLink;

  @override
  void initState() {
    super.initState();
    _bootstrap = _initialize();
    unawaited(DeepLinks.listen(_onDeepLink));
  }

  @override
  void dispose() {
    _appState?.removeListener(_drainDeepLinks);
    DeepLinks.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final store = await LocalStore.open();
      final state = AppState(store: store);
      await state.load();
      if (state.lastError != null) {
        throw StateError(state.lastError!);
      }
      await state.ensureSessionDefaults();
      await state.ensureCommandLibrary();
      await FontManager.loadAll(state.settings.importedFonts);
      unawaited(ProService.instance.init(state));
      _appState = state;
      _sessions = SessionManager(state);
      _installPromptHandlers(state);
      state.addListener(_drainDeepLinks);
      if (mounted) setState(() {});
      _drainDeepLinks();
    } catch (error, stack) {
      debugPrint('SSHLink bootstrap failed: $error\n$stack');
      _error = error;
    }
  }

  void _onDeepLink(Uri link) {
    _pendingDeepLink = link;
    _drainDeepLinks();
  }

  /// Routes a queued `sshlink://` link once the app is ready.
  void _drainDeepLinks() {
    final link = _pendingDeepLink;
    final state = _appState;
    final sessions = _sessions;
    if (link == null || state == null || sessions == null) return;
    // Keep the link queued until onboarding has been completed.
    if (!state.onboardingComplete) return;
    _pendingDeepLink = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _routeDeepLink(link, sessions);
    });
  }

  void _routeDeepLink(Uri link, SessionManager sessions) {
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return;
    final target = link.host.isNotEmpty ? link.host.toLowerCase() : link.path.toLowerCase();
    switch (target) {
      case 'demo':
      case '/demo':
        final session = sessions.openDemo();
        navigator.push(MaterialPageRoute(builder: (_) => TerminalScreen(session: session)));
        break;
      case 'hosts':
      case '/hosts':
        AppShell.requestedTab.value = 0;
        navigator.popUntil((route) => route.isFirst);
        break;
    }
  }

  void _installPromptHandlers(AppState state) {
    SessionPrompts.hostKeyHandler = (data) async {
      final context = rootNavigatorKey.currentContext;
      if (context == null) return const HostKeyDecision.reject();
      return showHostKeyDialog(context, data);
    };
    SessionPrompts.passwordHandler = (data) async {
      final context = rootNavigatorKey.currentContext;
      if (context == null) return null;
      return showPasswordDialog(context, data);
    };
    SessionPrompts.keyPassphraseHandler = (key) async {
      final context = rootNavigatorKey.currentContext;
      if (context == null) return null;
      return showPasswordDialog(
        context,
        PasswordPromptData(
          host: key.name,
          username: '',
          purpose: PasswordPurpose.keyPassphrase,
          keyName: key.name,
        ),
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _bootstrap,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done && _appState != null;
        if (!ready) {
          return _BootScreen(error: _error, done: snapshot.connectionState == ConnectionState.done);
        }
        return MultiProvider(
          providers: [
            ChangeNotifierProvider<AppState>.value(value: _appState!),
            ChangeNotifierProvider<SessionManager>.value(value: _sessions!),
          ],
          child: const _ThemedApp(),
        );
      },
    );
  }
}

class _ThemedApp extends StatelessWidget {
  const _ThemedApp();

  @override
  Widget build(BuildContext context) {
    final settings = context.select<AppState, AppSettings>((s) => s.settings);
    final accent = AccentPreset.byName(settings.accentName);
    final themeMode = switch (settings.themeMode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };
    return MaterialApp(
      title: 'SSHLink',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      theme: AppTheme.build(brightness: Brightness.light, accent: accent.color, onAccent: accent.foreground),
      darkTheme: AppTheme.build(
        brightness: Brightness.dark,
        accent: accent.color == const Color(0xFF1A1A1A) ? const Color(0xFFF5F4F2) : accent.color,
        onAccent: accent.color == const Color(0xFF1A1A1A) ? const Color(0xFF161719) : accent.foreground,
      ),
      themeMode: themeMode,
      scrollBehavior: const _AppScrollBehavior(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.25),
            padding: media.padding,
            viewPadding: media.viewPadding,
          ),
          child: SessionNotifications(child: AppLockGate(child: child ?? const SizedBox.shrink())),
        );
      },
      home: const _RootGate(),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final onboarding = context.select<AppState, bool>((s) => s.onboardingComplete);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: onboarding
          ? const AppShell(key: ValueKey('shell'))
          : const OnboardingScreen(key: ValueKey('onboarding')),
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => const BouncingScrollPhysics(),
      _ => const ClampingScrollPhysics(),
    };
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen({this.error, this.done = false});
  final Object? error;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.light;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: colors.background,
        body: Center(
          child: error == null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppLogo(size: 74),
                    const SizedBox(height: 22),
                    Text(
                      'SSHLink',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: colors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      done ? 'Preparing your workspace' : 'Loading your vault',
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: colors.secondaryText),
                    ),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: colors.primaryText),
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 34, color: Color(0xFFD03A3A)),
                      const SizedBox(height: 14),
                      Text(
                        'Could not start SSHLink',
                        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 17, color: colors.primaryText),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$error',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: colors.secondaryText),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
