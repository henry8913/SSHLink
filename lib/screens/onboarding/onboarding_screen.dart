import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/logo.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  final TextEditingController _username = TextEditingController();
  int _page = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _finish({bool demo = false}) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final state = context.read<AppState>();
    if (_username.text.trim().isNotEmpty) {
      await state.updateSettings(state.settings.copyWith(defaultUsername: _username.text.trim()));
    }
    await state.seedStarterContent();
    state.pendingDemo = demo;
    await state.completeOnboarding();
    if (mounted) setState(() => _finishing = false);
  }

  void _next() {
    if (_page < 2) {
      _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 980 : 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 14, 0),
                  child: Row(
                    children: [
                      const AppLogo(size: 34, showWordmark: true, wordmarkSize: 18),
                      const Spacer(),
                      TextButton(
                        onPressed: _finishing ? null : () => _finish(),
                        child: Text(
                          'Skip',
                          style: TextStyle(color: c.secondaryText, fontWeight: FontWeight.w600, fontFamily: 'Manrope'),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (value) => setState(() => _page = value),
                    children: [
                      _WelcomeSlide(isWide: isWide),
                      _TerminalSlide(isWide: isWide),
                      _VaultSlide(isWide: isWide, usernameController: _username),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (index) {
                          final selected = index == _page;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: selected ? 22 : 7,
                            height: 7,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: selected ? c.primaryText : c.separator,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 20),
                      PrimaryButton(
                        label: _page == 2 ? 'Start using SSHLink' : 'Continue',
                        icon: _page == 2 ? Icons.arrow_forward_rounded : null,
                        loading: _finishing,
                        onPressed: _next,
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _finishing ? null : () => _finish(demo: true),
                        child: Text(
                          'Explore with a demo session',
                          style: TextStyle(color: c.secondaryText, fontWeight: FontWeight.w600, fontFamily: 'Manrope', fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeSlide extends StatelessWidget {
  const _WelcomeSlide({required this.isWide});
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(26, 18, 26, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppLogo(size: 86),
                    const SizedBox(height: 30),
                    Text('Your servers.\nOne tap away.', style: text.displayLarge?.copyWith(fontSize: isWide ? 52 : 42)),
                    const SizedBox(height: 14),
                    Text(
                      'A fast, private SSH client with a real terminal, SFTP and tunnels — on every device you own.',
                      style: text.bodyLarge?.copyWith(color: c.secondaryText, fontSize: 15.5, height: 1.5),
                    ),
                  ],
                ),
              ),
              if (isWide) const SizedBox(width: 20),
              if (isWide) const _HeroTerminalPreview(),
            ],
          ),
          const SizedBox(height: 28),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              PillChip(label: 'No account', icon: Icons.person_off_outlined, dense: true),
              PillChip(label: 'No cloud', icon: Icons.cloud_off_rounded, dense: true),
              PillChip(label: '5 platforms', icon: Icons.devices_rounded, dense: true),
              PillChip(label: 'Local vault', icon: Icons.lock_outline_rounded, dense: true),
            ],
          ),
          const SizedBox(height: 28),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AppIconTile(icon: Icons.bolt_rounded, size: 42, background: c.brand.withValues(alpha: 0.35), foreground: c.onBrand),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Built for the terminal', style: text.titleMedium),
                      const SizedBox(height: 3),
                      Text(
                        'xterm-256color, touch key bar, themes and gestures tuned for mobile.',
                        style: text.bodySmall?.copyWith(color: c.secondaryText, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroTerminalPreview extends StatelessWidget {
  const _HeroTerminalPreview();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Transform.rotate(
      angle: 0.035,
      child: Container(
        width: 330,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF121316),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 32, offset: const Offset(0, 18)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: c.brand.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(7)),
                  child: Icon(Icons.terminal_rounded, size: 13, color: c.brand),
                ),
                const SizedBox(width: 8),
                const Text(
                  'prod-api-01',
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
                ),
                const Spacer(),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: const Color(0xFF6BD68F), shape: BoxShape.circle),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _line('demo@prod-api-01', ' ~ ', '❯ ', 'uptime'),
            _out(' 09:41:02 up 41 days,  load average: 0.08'),
            const SizedBox(height: 8),
            _line('demo@prod-api-01', ' ~ ', '❯ ', 'docker compose ps'),
            _out(' NAME          STATUS          PORTS'),
            _out(' api           running         0.0.0.0:8080'),
            _out(' postgres      healthy         5432/tcp'),
            _out(' redis         healthy         6379/tcp'),
            const SizedBox(height: 8),
            _line('demo@prod-api-01', ' ~ ', '❯ ', ''),
            const SizedBox(height: 12),
            Row(
              children: [
                _keycap('esc'),
                _keycap('ctrl'),
                _keycap('tab'),
                _keycap('↑'),
                _keycap('↓'),
                const Spacer(),
                Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.white.withValues(alpha: 0.4)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String user, String path, String prompt, String command) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: user, style: const TextStyle(color: Color(0xFF9ED262), fontFamily: 'JetBrainsMono', fontSize: 10.5)),
          TextSpan(text: path, style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontFamily: 'JetBrainsMono', fontSize: 10.5)),
          TextSpan(text: prompt, style: const TextStyle(color: Color(0xFFC9F45B), fontFamily: 'JetBrainsMono', fontSize: 10.5)),
          TextSpan(text: command, style: const TextStyle(color: Colors.white, fontFamily: 'JetBrainsMono', fontSize: 10.5)),
        ]),
      ),
    );
  }

  Widget _out(String text) {
    return Text(
      text,
      style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontFamily: 'JetBrainsMono', fontSize: 10, height: 1.5),
    );
  }

  Widget _keycap(String label) {
    return Container(
      margin: const EdgeInsets.only(right: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontFamily: 'JetBrainsMono', fontSize: 9)),
    );
  }
}

class _TerminalSlide extends StatelessWidget {
  const _TerminalSlide({required this.isWide});
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppIconTile(icon: Icons.terminal_rounded, size: 60, radius: 18),
          const SizedBox(height: 24),
          Text('A terminal that\nfeels native.', style: text.displayMedium?.copyWith(fontSize: isWide ? 40 : 34)),
          const SizedBox(height: 12),
          Text(
            'Full xterm emulation with scrollback, copy & paste, pinch to zoom and a touch key bar for the keys your phone does not have.',
            style: text.bodyLarge?.copyWith(color: c.secondaryText, height: 1.5),
          ),
          const SizedBox(height: 24),
          const _FeatureRow(icon: Icons.grid_view_rounded, title: 'Multiple sessions', body: 'Switch between servers in tabs, each with its own theme.'),
          const _FeatureRow(icon: Icons.folder_open_rounded, title: 'Built-in SFTP', body: 'Browse, upload, download and preview files without leaving the session.'),
          const _FeatureRow(icon: Icons.alt_route_rounded, title: 'Port forwarding', body: 'Local, remote and dynamic SOCKS5 tunnels in a couple of taps.'),
          const _FeatureRow(icon: Icons.history_rounded, title: 'Snippets & history', body: 'Run saved commands with variables, or reuse anything you typed.'),
        ],
      ),
    );
  }
}

class _VaultSlide extends StatelessWidget {
  const _VaultSlide({required this.isWide, required this.usernameController});
  final bool isWide;
  final TextEditingController usernameController;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppIconTile(icon: Icons.shield_rounded, size: 60, radius: 18),
          const SizedBox(height: 24),
          Text('Private by design.', style: text.displayMedium?.copyWith(fontSize: isWide ? 40 : 34)),
          const SizedBox(height: 12),
          Text(
            'Passwords, private keys and known hosts are encrypted with AES-256-GCM and kept on this device. No account, no analytics, no cloud.',
            style: text.bodyLarge?.copyWith(color: c.secondaryText, height: 1.5),
          ),
          const SizedBox(height: 22),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    AppIconTile(icon: Icons.key_rounded, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Encrypted vault', style: text.titleMedium),
                          const SizedBox(height: 2),
                          Text('Stored in the system keychain', style: text.bodySmall?.copyWith(color: c.secondaryText)),
                        ],
                      ),
                    ),
                    AppBadge(label: 'ON DEVICE', color: c.brand.withValues(alpha: 0.4), foreground: c.onBrand),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Icon(Icons.fingerprint_rounded, size: 20, color: c.secondaryText),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'SHA256:fG7k…9Qp2  •  ed25519',
                          style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 11.5, color: c.secondaryText),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          AppTextField(
            controller: usernameController,
            label: 'Default username (optional)',
            hint: 'e.g. deploy',
            prefixIcon: Icons.person_outline_rounded,
            helper: 'Used as a starting point when you add a new host.',
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconTile(icon: icon, size: 38, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(body, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
