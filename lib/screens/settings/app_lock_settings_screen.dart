import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';

class AppLockSettingsScreen extends StatefulWidget {
  const AppLockSettingsScreen({super.key});

  @override
  State<AppLockSettingsScreen> createState() => _AppLockSettingsScreenState();
}

class _AppLockSettingsScreenState extends State<AppLockSettingsScreen> {
  bool _busy = false;

  String get _timeoutLabel {
    final seconds = context.read<AppState>().settings.appLockTimeoutSeconds;
    return switch (seconds) {
      60 => 'After 1 minute',
      300 => 'After 5 minutes',
      900 => 'After 15 minutes',
      _ => 'Immediately',
    };
  }

  Future<String?> _askPin(String title, String message) async {
    final pin = await showInputDialog(
      context,
      title: title,
      message: message,
      hint: '4–6 digits',
      obscure: true,
      keyboardType: TextInputType.number,
      confirmLabel: 'Continue',
    );
    if (pin == null) return null;
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      if (mounted) showToast(context, 'Use a PIN of 4 to 6 digits', icon: Icons.info_outline_rounded, error: true);
      return null;
    }
    return pin;
  }

  Future<void> _enable() async {
    final app = context.read<AppState>();
    final pin = await _askPin('Set app PIN', 'This PIN unlocks SSHLink when Face ID or the device passcode are not available.');
    if (pin == null || !mounted) return;
    final confirm = await _askPin('Confirm app PIN', 'Enter the same PIN again.');
    if (confirm == null || !mounted) return;
    if (pin != confirm) {
      showToast(context, 'The two PINs do not match', icon: Icons.error_outline_rounded, error: true);
      return;
    }
    setState(() => _busy = true);
    await app.setAppLockPin(pin);
    await app.updateSettings(app.settings.copyWith(appLockEnabled: true));
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, 'App lock enabled', icon: Icons.lock_rounded);
  }

  Future<void> _disable() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Disable app lock?',
      message: 'The app PIN will be removed. Face ID or the device passcode will no longer be requested when opening SSHLink.',
      confirmLabel: 'Disable',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final app = context.read<AppState>();
    await app.updateSettings(app.settings.copyWith(appLockEnabled: false));
    await app.clearAppLockPin();
    if (mounted) showToast(context, 'App lock disabled');
  }

  Future<void> _changePin() async {
    final app = context.read<AppState>();
    final current = await _askPin('Current app PIN', 'Confirm the current PIN before changing it.');
    if (current == null || !mounted) return;
    if (!await app.verifyAppLockPin(current)) {
      if (mounted) showToast(context, 'Wrong PIN', icon: Icons.error_outline_rounded, error: true);
      return;
    }
    if (!mounted) return;
    final pin = await _askPin('New app PIN', 'Choose a new PIN of 4 to 6 digits.');
    if (pin == null || !mounted) return;
    final confirm = await _askPin('Confirm new PIN', 'Enter the new PIN again.');
    if (confirm == null || !mounted) return;
    if (pin != confirm) {
      showToast(context, 'The two PINs do not match', icon: Icons.error_outline_rounded, error: true);
      return;
    }
    await app.setAppLockPin(pin);
    if (mounted) showToast(context, 'PIN updated', icon: Icons.check_circle_outline_rounded);
  }

  Future<void> _testBiometrics() async {
    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        if (mounted) showToast(context, 'Face ID or device authentication is not available. The PIN still works.', icon: Icons.info_outline_rounded);
        return;
      }
      final ok = await auth.authenticate(
        localizedReason: 'Test Face ID for SSHLink',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      if (mounted) {
        showToast(
          context,
          ok ? 'Authentication successful' : 'Authentication cancelled',
          icon: ok ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
          error: !ok,
        );
      }
    } catch (error) {
      if (mounted) showToast(context, 'Authentication unavailable: $error', icon: Icons.error_outline_rounded, error: true);
    }
  }

  Future<void> _chooseTimeout() async {
    final app = context.read<AppState>();
    final value = await showOptionSheet<int>(
      context,
      title: 'Auto-lock',
      subtitle: 'How long SSHLink can stay unlocked in the background',
      selected: app.settings.appLockTimeoutSeconds,
      options: const [
        (value: 0, label: 'Immediately', subtitle: 'Lock as soon as the app leaves the foreground', icon: Icons.lock_clock_rounded),
        (value: 60, label: 'After 1 minute', subtitle: 'Convenient for short switches', icon: Icons.timer_outlined),
        (value: 300, label: 'After 5 minutes', subtitle: 'Balance between security and convenience', icon: Icons.timer_outlined),
        (value: 900, label: 'After 15 minutes', subtitle: 'Only lock after a longer break', icon: Icons.timer_outlined),
      ],
    );
    if (value == null || !mounted) return;
    await app.updateSettings(app.settings.copyWith(appLockTimeoutSeconds: value));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final enabled = app.settings.appLockEnabled;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'App lock', leading: BackButtonCircle()),
            Expanded(
              child: ResponsivePage(
                maxWidth: 700,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const AppPageHeader(
                      title: 'App lock',
                      subtitle: 'Require Face ID, Touch ID or a PIN to open SSHLink',
                      compact: true,
                    ),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                      child: Column(
                        children: [
                          AppSwitchRow(
                            title: 'Lock SSHLink',
                            subtitle: 'Even if the phone is unlocked, the app stays protected',
                            value: enabled,
                            onChanged: _busy ? (_) {} : (value) => value ? _enable() : _disable(),
                            icon: Icons.lock_rounded,
                            divider: enabled,
                          ),
                          if (enabled) ...[
                            AppSelectRow<String>(
                              title: 'Auto-lock',
                              subtitle: 'When the app is in the background',
                              valueLabel: _timeoutLabel,
                              icon: Icons.lock_clock_rounded,
                              onTap: _chooseTimeout,
                            ),
                            AppSelectRow<String>(
                              title: 'Change app PIN',
                              subtitle: 'The PIN always works, even without biometrics',
                              valueLabel: 'Change',
                              icon: Icons.pin_outlined,
                              divider: false,
                              onTap: _changePin,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (enabled) ...[
                      const SizedBox(height: 14),
                      SecondaryButton(
                        label: 'Test Face ID / Touch ID',
                        icon: Icons.fingerprint_rounded,
                        height: 46,
                        onPressed: _testBiometrics,
                      ),
                    ],
                    const SizedBox(height: 14),
                    const InfoBanner(
                      text: 'SSHLink tries Face ID or Touch ID first, then the device passcode. The app PIN is the fallback. To see the lock screen, close and reopen SSHLink or send it to the background.',
                      icon: Icons.fingerprint_rounded,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The PIN is stored as a salted hash in the encrypted vault. It is never written in plain text.',
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, height: 1.45, color: c.tertiaryText),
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
