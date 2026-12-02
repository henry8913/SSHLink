import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/logo.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';

class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _unlocked = false;
  bool _cover = false;
  bool _busy = false;
  bool _authenticating = false;
  bool? _lastEnabled;
  DateTime? _backgroundedAt;
  String? _error;
  final _pin = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = context.read<AppState>().settings.appLockEnabled;
    if (_lastEnabled == null) {
      _lastEnabled = enabled;
      _unlocked = !enabled;
    } else if (_lastEnabled != enabled) {
      _lastEnabled = enabled;
      // Enabling the lock from settings should not cover the settings screen.
      // The app locks on the next background or cold start.
      _unlocked = true;
      _cover = false;
      _error = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pin.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_authenticating) return;
    final settings = context.read<AppState>().settings;
    if (!settings.appLockEnabled) return;
    final timeout = settings.appLockTimeoutSeconds;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _backgroundedAt ??= DateTime.now();
        if (timeout <= 0) {
          if (mounted) setState(() => _unlocked = false);
        } else {
          if (mounted) setState(() => _cover = true);
        }
      case AppLifecycleState.resumed:
        final since = _backgroundedAt;
        _backgroundedAt = null;
        // A resume without a preceding background event is caused by the
        // biometric prompt closing. Do not lock again in that case.
        if (since == null) return;
        if (timeout <= 0) {
          if (mounted) setState(() => _unlocked = false);
        } else if (DateTime.now().difference(since).inSeconds < timeout) {
          if (mounted) setState(() => _cover = false);
        } else {
          if (mounted) {
            setState(() {
              _unlocked = false;
              _cover = false;
            });
          }
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  void _unlockedNow() {
    _pin.clear();
    setState(() {
      _unlocked = true;
      _cover = false;
      _error = null;
      _backgroundedAt = null;
    });
  }

  Future<void> _deviceAuth() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _authenticating = true;
      _error = null;
    });
    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        setState(() => _error = 'Device authentication is not available. Use your PIN.');
        return;
      }
      final ok = await auth.authenticate(
        localizedReason: 'Unlock SSHLink',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      if (ok) {
        _unlockedNow();
      } else {
        setState(() => _error = 'Authentication cancelled. Use your PIN.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Authentication unavailable. Use your PIN.');
    } finally {
      _authenticating = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pinAuth() async {
    final code = _pin.text.trim();
    if (code.isEmpty) return;
    setState(() => _busy = true);
    final ok = await context.read<AppState>().verifyAppLockPin(code);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _unlockedNow();
    } else {
      setState(() => _error = 'Wrong PIN. Try again.');
      _pin.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final enabled = app.settings.appLockEnabled;
    if (!enabled) return widget.child;
    if (_unlocked && !_cover) return widget.child;
    if (_unlocked && _cover) return const _PrivacyCover();
    final c = context.colors;
    return Material(
      color: c.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppGlyph(size: 54)),
                  const SizedBox(height: 18),
                  Text(
                    'SSHLink is locked',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Unlock to access your hosts, keys and sessions.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.secondaryText),
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: _busy ? 'Unlocking…' : 'Unlock with Face ID',
                    icon: Icons.fingerprint_rounded,
                    loading: _busy,
                    onPressed: _busy ? null : _deviceAuth,
                  ),
                  if (app.appLockHasPin) ...[
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _pin,
                      label: 'App PIN',
                      hint: '4–6 digits',
                      obscure: true,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _busy ? null : _pinAuth(),
                      prefixIcon: Icons.pin_outlined,
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: 'Unlock with PIN',
                      icon: Icons.lock_open_rounded,
                      height: 46,
                      onPressed: _busy ? null : _pinAuth,
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    InfoBanner(
                      text: _error!,
                      icon: Icons.error_outline_rounded,
                      tone: BannerTone.danger,
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: c.tertiaryText),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Your vault stays encrypted on this device.',
                          style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.tertiaryText),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyCover extends StatelessWidget {
  const _PrivacyCover();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.background,
      child: const SafeArea(
        child: Center(child: AppGlyph(size: 48)),
      ),
    );
  }
}
