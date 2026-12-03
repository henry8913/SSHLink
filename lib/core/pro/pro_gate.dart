import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../screens/pro/pro_paywall_screen.dart';

bool hasPro(BuildContext context) => context.read<AppState>().settings.proActive;

/// Returns true when the user already has Pro, otherwise opens the paywall and
/// reports whether the subscription became active.
Future<bool> requirePro(BuildContext context, {String? feature}) async {
  if (hasPro(context)) return true;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ProPaywallScreen(feature: feature)),
  );
  if (!context.mounted) return false;
  return context.read<AppState>().settings.proActive;
}
