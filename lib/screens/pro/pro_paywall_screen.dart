import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_links.dart';
import '../../core/pro/pro_config.dart';
import '../../core/pro/pro_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';

class ProPaywallScreen extends StatefulWidget {
  const ProPaywallScreen({super.key, this.feature});

  final String? feature;

  @override
  State<ProPaywallScreen> createState() => _ProPaywallScreenState();
}

class _ProPaywallScreenState extends State<ProPaywallScreen> {
  static const _preview = proPreview;
  bool _yearly = false;
  bool _pickedInitialPlan = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final app = context.watch<AppState>();
    final pro = app.settings.proActive;
    if (!_pickedInitialPlan) {
      _pickedInitialPlan = true;
      _yearly = app.settings.proPlan == ProService.yearlyId;
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(title: 'SSHLink Pro', leading: BackButtonCircle()),
            Expanded(
              child: ListenableBuilder(
                listenable: ProService.instance,
                builder: (context, _) {
                  final service = ProService.instance;
                  final monthly = service.productFor(ProService.monthlyId);
                  final yearly = service.productFor(ProService.yearlyId);
                  final selected = _yearly ? yearly : monthly;
                  final currentPlanLabel = app.settings.proPlan == ProService.yearlyId
                      ? 'Piano attuale: Annuale'
                      : app.settings.proPlan == ProService.monthlyId
                          ? 'Piano attuale: Mensile'
                          : 'Pro attivo';
                  final selectedIsCurrent = app.settings.proPlan == (_yearly ? ProService.yearlyId : ProService.monthlyId);
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: c.surfaceAlt,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: c.primaryText.withValues(alpha: 0.08)),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: c.brand.withValues(alpha: 0.32),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Icon(Icons.workspace_premium_rounded, size: 32, color: c.onBrand),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              pro ? 'Pro attivo' : 'Fai di più con SSHLink',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 21),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              pro
                                  ? 'Grazie per sostenere lo sviluppo. Tutte le funzioni Pro sono sbloccate.'
                                  : 'Potenza per chi gestisce server ogni giorno, senza cloud e senza account.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.45, color: c.secondaryText),
                            ),
                          ],
                        ),
                      ),
                      if (widget.feature != null) ...[
                        const SizedBox(height: 14),
                        InfoBanner(
                          text: '${widget.feature} fa parte di SSHLink Pro.',
                          icon: Icons.lock_outline_rounded,
                          tone: BannerTone.info,
                        ),
                      ],
                      const SizedBox(height: 20),
                      const SectionLabel('Free e Pro a confronto'),
                      AppCard(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                        child: Column(
                          children: const [
                            _CompareHeader(),
                            _CompareRow(label: 'Host illimitati, gruppi e tag', free: true, pro: true),
                            _CompareRow(label: 'Terminale SSH, SFTP, tunnel, snippet', free: true, pro: true),
                            _CompareRow(label: 'Vault cifrato, app lock, notifiche', free: true, pro: true),
                            _CompareRow(label: 'Temi, font, AI con la tua chiave', free: true, pro: true),
                            _CompareRow(label: 'Demo sandbox completa', free: true, pro: true),
                            _CompareRow(label: 'tmux session manager', free: false, pro: true),
                            _CompareRow(label: 'Jump host e catene ProxyJump', free: false, pro: true),
                            _CompareRow(label: 'Dashboard server, multi-exec', free: false, pro: true),
                            _CompareRow(label: 'Registrazione ed export sessioni', free: false, pro: true),
                            _CompareRow(label: 'Widget, Live Activity e Shortcuts', free: false, pro: true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionLabel('Cosa sblocchi'),
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: const [
                            _Benefit(icon: Icons.layers_outlined, text: 'tmux session manager'),
                            _Benefit(icon: Icons.alt_route_rounded, text: 'Jump host e catene ProxyJump'),
                            _Benefit(icon: Icons.monitor_heart_outlined, text: 'Dashboard server: CPU, RAM, dischi, systemd, Docker'),
                            _Benefit(icon: Icons.dynamic_feed_outlined, text: 'Multi-exec su più host'),
                            _Benefit(icon: Icons.fiber_manual_record_outlined, text: 'Registrazione e export delle sessioni'),
                            _Benefit(icon: Icons.widgets_outlined, text: 'Widget (iOS/Android), Live Activity e Shortcuts'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(child: SectionLabel('Piano')),
                          if (pro)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                currentPlanLabel,
                                style: TextStyle(fontFamily: 'Manrope', fontSize: 11, fontWeight: FontWeight.w700, color: c.success),
                              ),
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _PlanCard(
                              title: 'Mensile',
                              price: monthly?.price ?? ProService.monthlyFallback,
                              suffix: '/mese',
                              selected: !_yearly,
                              current: pro && app.settings.proPlan == ProService.monthlyId,
                              onTap: () => setState(() => _yearly = false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PlanCard(
                              title: 'Annuale',
                              price: yearly?.price ?? ProService.yearlyFallback,
                              suffix: '/anno',
                              badge: '3 mesi gratis',
                              selected: _yearly,
                              current: pro && app.settings.proPlan == ProService.yearlyId,
                              onTap: () => setState(() => _yearly = true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (pro) ...[
                        if (_preview)
                          PrimaryButton(
                            label: selectedIsCurrent
                                ? 'Piano attuale (anteprima)'
                                : 'Passa a ${_yearly ? 'Annuale' : 'Mensile'} · ${selected?.price ?? (_yearly ? ProService.yearlyFallback : ProService.monthlyFallback)}${_yearly ? '/anno' : '/mese'}',
                            icon: Icons.swap_horiz_rounded,
                            height: 52,
                            onPressed: selectedIsCurrent
                                ? null
                                : () async {
                                    await app.setProActive(true, plan: _yearly ? ProService.yearlyId : ProService.monthlyId);
                                    if (context.mounted) {
                                      showToast(context, 'Piano ${_yearly ? 'annuale' : 'mensile'} selezionato (anteprima)', icon: Icons.check_rounded);
                                    }
                                  },
                          )
                        else
                          PrimaryButton(
                            label: selectedIsCurrent
                                ? 'Piano attuale'
                                : selected == null || service.loading
                                    ? 'Store non disponibile'
                                    : 'Passa a ${_yearly ? 'Annuale' : 'Mensile'} · ${selected.price}${_yearly ? '/anno' : '/mese'}',
                            icon: Icons.swap_horiz_rounded,
                            height: 52,
                            onPressed: selectedIsCurrent || selected == null || service.loading
                                ? null
                                : () async {
                                    await service.buy(selected);
                                  },
                          ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => ProService.instance.manageSubscription(),
                          icon: const Icon(Icons.settings_outlined, size: 18),
                          label: const Text('Gestisci abbonamento'),
                        ),
                      ] else
                        PrimaryButton(
                          label: service.loading
                              ? 'Caricamento…'
                              : selected == null
                                  ? 'Store non disponibile'
                                  : 'Abbonati · ${selected.price}${_yearly ? '/anno' : '/mese'}',
                          icon: Icons.workspace_premium_rounded,
                          height: 52,
                          onPressed: selected == null || service.loading
                              ? null
                              : () async {
                                  await service.buy(selected);
                                },
                        ),
                      const SizedBox(height: 10),
                      Text(
                        pro && _preview
                            ? 'Stai provando i piani nella build di anteprima: il cambio è locale e non viene addebitato.'
                            : 'L’abbonamento si rinnova automaticamente. Puoi annullarlo quando vuoi dalle impostazioni dell’App Store o di Google Play.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, height: 1.4, color: c.tertiaryText),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => service.restore(),
                        child: const Text('Ripristina acquisti'),
                      ),
                      if (service.error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            service.error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.danger),
                          ),
                        ),
                      if (!pro && (kDebugMode || _preview)) ...[
                        const SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: () async {
                            await app.setProActive(true, plan: 'debug');
                            if (context.mounted) showToast(context, 'Pro attivato in debug', icon: Icons.check_rounded);
                          },
                          icon: const Icon(Icons.build_outlined, size: 16),
                          label: Text(kDebugMode ? 'Attiva Pro (debug)' : 'Attiva Pro (anteprima)'),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 18,
                        children: [
                          TextButton(
                            onPressed: () => launchUrl(Uri.parse(AppLinks.terms), mode: LaunchMode.externalApplication),
                            child: const Text('Termini'),
                          ),
                          TextButton(
                            onPressed: () => launchUrl(Uri.parse(AppLinks.privacyPolicy), mode: LaunchMode.externalApplication),
                            child: const Text('Privacy'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareHeader extends StatelessWidget {
  const _CompareHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget label(String text, {double width = 46}) => SizedBox(
          width: width,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: c.tertiaryText),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Row(
        children: [
          const Expanded(child: SizedBox()),
          label('FREE'),
          label('PRO'),
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.label, required this.free, required this.pro});

  final String label;
  final bool free;
  final bool pro;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget mark(bool allowed) => SizedBox(
          width: 46,
          child: Icon(
            allowed ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
            size: 16,
            color: allowed ? c.success : c.tertiaryText.withValues(alpha: 0.5),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.primaryText),
            ),
          ),
          mark(free),
          mark(pro),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 16, color: c.primaryText),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(text, style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.primaryText)),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.suffix,
    required this.selected,
    required this.onTap,
    this.badge,
    this.current = false,
  });

  final String title;
  final String price;
  final String suffix;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? c.primaryText : c.primaryText.withValues(alpha: 0.1),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(title, style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primaryText)),
                const Spacer(),
                if (selected) Icon(Icons.check_circle_rounded, size: 17, color: c.primaryText),
              ],
            ),
            const SizedBox(height: 8),
            Text(price, style: TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w800, color: c.primaryText)),
            Text(suffix, style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.secondaryText)),
            if (badge != null) ...[
              const SizedBox(height: 6),
              Text(badge!, style: TextStyle(fontFamily: 'Manrope', fontSize: 10, fontWeight: FontWeight.w700, color: c.success)),
            ],
            if (current) ...[
              const SizedBox(height: 6),
              Text('PIANO ATTUALE', style: TextStyle(fontFamily: 'Manrope', fontSize: 9, fontWeight: FontWeight.w800, color: c.success)),
            ],
          ],
        ),
      ),
    );
  }
}
