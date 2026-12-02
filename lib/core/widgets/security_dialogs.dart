import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../../ssh/session_prompts.dart';
import 'ui.dart';

Future<HostKeyDecision> showHostKeyDialog(BuildContext context, HostKeyPromptData data) async {
  final c = context.colors;
  var remember = true;
  final accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        backgroundColor: c.surface,
        icon: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: (data.changed ? c.danger : c.primaryText).withValues(alpha: 0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(
            data.changed ? Icons.warning_amber_rounded : Icons.verified_user_outlined,
            color: data.changed ? c.danger : c.primaryText,
            size: 26,
          ),
        ),
        title: Text(data.changed ? 'Host key changed' : 'Verify host identity'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data.changed
                  ? 'The key presented by ${data.host}:${data.port} is different from the one you trusted. This can happen after a reinstall, but it can also indicate an interception.'
                  : 'This is the first connection to ${data.host}:${data.port}. Confirm the fingerprint matches your server before trusting it.',
              style: TextStyle(fontFamily: 'Manrope', fontSize: 13.5, height: 1.45, color: c.secondaryText),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv(context, 'Algorithm', data.keyType),
                  const SizedBox(height: 6),
                  _kv(context, 'Fingerprint', data.fingerprint, mono: true),
                  if (data.changed && data.previousFingerprint != null) ...[
                    const SizedBox(height: 6),
                    _kv(context, 'Previously', data.previousFingerprint!, mono: true),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (data.changed)
              InfoBanner(
                text: 'Only accept if you know why the key changed. Otherwise close this dialog and check the server from another trusted device.',
                icon: Icons.shield_outlined,
                tone: BannerTone.danger,
              )
            else
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => remember = !remember),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: remember,
                          onChanged: (value) => setState(() => remember = value ?? true),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('Remember this host', style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: c.primaryText)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        actions: [
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.pop(dialogContext, false),
                  height: 46,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: data.changed ? 'Accept new key' : 'Trust & connect',
                  danger: data.changed,
                  onPressed: () => Navigator.pop(dialogContext, true),
                  height: 46,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return HostKeyDecision(accept: accepted ?? false, remember: remember);
}

Future<String?> showPasswordDialog(BuildContext context, PasswordPromptData data) async {
  final c = context.colors;
  final controller = TextEditingController();
  var obscure = true;
  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        backgroundColor: c.surface,
        icon: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(color: c.primaryText.withValues(alpha: 0.08), shape: BoxShape.circle),
          child: Icon(Icons.key_rounded, color: c.primaryText, size: 25),
        ),
        title: Text(data.title),
        content: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data.description,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 13.5, height: 1.45, color: c.secondaryText),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: controller,
              hint: data.purpose == PasswordPurpose.keyPassphrase ? 'Key passphrase' : 'Password',
              obscure: obscure,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (value) => Navigator.pop(dialogContext, value),
              suffix: IconButton(
                icon: Icon(obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 19),
                onPressed: () => setState(() => obscure = !obscure),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Stored encrypted on this device.',
              style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.tertiaryText),
            ),
          ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        actions: [
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.pop(dialogContext),
                  height: 46,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: 'Continue',
                  onPressed: () => Navigator.pop(dialogContext, controller.text),
                  height: 46,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  if (result == null || result.isEmpty) return null;
  return result;
}

Widget _kv(BuildContext context, String key, String value, {bool mono = false}) {
  final c = context.colors;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        key.toUpperCase(),
        style: TextStyle(fontFamily: 'Manrope', fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.tertiaryText),
      ),
      const SizedBox(height: 2),
      SelectableText(
        value,
        style: TextStyle(
          fontFamily: mono ? AppTheme.monoFamily : AppTheme.fontFamily,
          fontSize: mono ? 11 : 12.5,
          height: 1.35,
          color: c.primaryText,
        ),
      ),
    ],
  );
}
