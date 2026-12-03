import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/models/host.dart';

enum ThemeApplyScope { allHosts, defaultOnly, selectedHosts }

class ThemeApplyChoice {
  const ThemeApplyChoice({required this.scope, this.hostIds = const {}});

  final ThemeApplyScope scope;
  final Set<String> hostIds;
}

Future<ThemeApplyChoice?> showThemeApplySheet(
  BuildContext context, {
  required String paletteName,
  required List<Host> hosts,
}) async {
  final scope = await showAppSheet<ThemeApplyScope>(
    context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Apply $paletteName',
          subtitle: 'Choose where this theme should be used',
          onClose: () => Navigator.pop(sheetContext),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            children: [
              _ScopeRow(
                icon: Icons.select_all_rounded,
                title: 'All hosts',
                subtitle: 'Replace individual host themes',
                onTap: () => Navigator.pop(sheetContext, ThemeApplyScope.allHosts),
              ),
              _ScopeRow(
                icon: Icons.public_rounded,
                title: 'Default for new sessions',
                subtitle: 'Keep existing per-host choices',
                onTap: () => Navigator.pop(sheetContext, ThemeApplyScope.defaultOnly),
              ),
              _ScopeRow(
                icon: Icons.checklist_rounded,
                title: 'Choose hosts',
                subtitle: 'Apply only to selected servers',
                onTap: () => Navigator.pop(sheetContext, ThemeApplyScope.selectedHosts),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  if (scope == null) return null;
  if (!context.mounted) return null;
  if (scope != ThemeApplyScope.selectedHosts) {
    return ThemeApplyChoice(scope: scope);
  }
  if (hosts.isEmpty) return null;

  final selected = hosts.map((host) => host.id).toSet();
  final result = await showAppSheet<Set<String>>(
    context,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            title: 'Apply to hosts',
            subtitle: '${selected.length} of ${hosts.length} selected',
            onClose: () => Navigator.pop(sheetContext),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              itemCount: hosts.length,
              itemBuilder: (context, index) {
                final host = hosts[index];
                final checked = selected.contains(host.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() {
                      if (checked) {
                        selected.remove(host.id);
                      } else {
                        selected.add(host.id);
                      }
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: sheetContext.colors.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            checked ? Icons.check_circle_rounded : Icons.circle_outlined,
                            size: 20,
                            color: checked ? sheetContext.colors.primaryText : sheetContext.colors.tertiaryText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(host.displayName, style: TextStyle(fontFamily: 'Manrope', fontSize: 13, fontWeight: FontWeight.w600, color: sheetContext.colors.primaryText)),
                                Text('${host.username}@${host.address}', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: sheetContext.colors.secondaryText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: PrimaryButton(
              label: 'Apply to ${selected.length} host${selected.length == 1 ? '' : 's'}',
              icon: Icons.check_rounded,
              onPressed: selected.isEmpty ? null : () => Navigator.pop(sheetContext, selected),
              height: 48,
            ),
          ),
        ],
      ),
    ),
  );
  if (result == null) return null;
  return ThemeApplyChoice(scope: ThemeApplyScope.selectedHosts, hostIds: result);
}

class _ScopeRow extends StatelessWidget {
  const _ScopeRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Icon(icon, size: 20, color: c.primaryText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontFamily: 'Manrope', fontSize: 13, fontWeight: FontWeight.w600, color: c.primaryText)),
                    Text(subtitle, style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: c.secondaryText)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: c.tertiaryText),
            ],
          ),
        ),
      ),
    );
  }
}
