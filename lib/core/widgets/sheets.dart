import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'ui.dart';

Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool dismissible = true,
  bool expand = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: dismissible,
    enableDrag: dismissible,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final c = sheetContext.colors;
      final media = MediaQuery.of(sheetContext);
      final keyboardInset = media.viewInsets.bottom;
      final availableHeight = media.size.height - keyboardInset;
      return Padding(
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: availableHeight * (expand ? 0.94 : 0.9),
          ),
          decoration: BoxDecoration(
            color: c.background,
            borderRadius: AppRadius.sheet,
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 40, offset: Offset(0, -8))],
          ),
          child: builder(sheetContext),
        ),
      );
    },
  );
}

class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onClose,
    this.trailing,
    this.showHandle = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClose;
  final Widget? trailing;
  final bool showHandle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showHandle) const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.headlineSmall),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryText)),
                    ],
                  ],
                ),
              ),
              ?trailing,
              if (onClose != null)
                IconButton(
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, color: c.secondaryText),
                  tooltip: 'Close',
                ),
            ],
          ),
        ),
        if (showHandle) AppDivider(),
      ],
    );
  }
}

class AppSheetBody extends StatelessWidget {
  const AppSheetBody({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 24)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          padding.resolve(TextDirection.ltr).left,
          padding.resolve(TextDirection.ltr).top,
          padding.resolve(TextDirection.ltr).right,
          padding.resolve(TextDirection.ltr).bottom + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: child,
      ),
    );
  }
}

class ActionSheetItem {
  const ActionSheetItem({
    required this.label,
    required this.icon,
    this.onTap,
    this.destructive = false,
    this.subtitle,
    this.trailing,
    this.keepOpen = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool destructive;
  final String? subtitle;
  final Widget? trailing;

  /// Keeps this menu underneath the screen or sheet opened by [onTap], so
  /// closing that screen returns here instead of jumping straight to the
  /// terminal. Use it for navigation actions, not for one-shot commands.
  final bool keepOpen;
}

Future<void> showActionSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<ActionSheetItem> actions,
  String cancelLabel = 'Cancel',
}) async {
  await showAppSheet<void>(
    context,
    builder: (sheetContext) {
      final c = sheetContext.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: title, subtitle: subtitle, onClose: () => Navigator.pop(sheetContext)),
          Flexible(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              children: [
                for (final action in actions)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (!action.keepOpen) Navigator.pop(sheetContext);
                        action.onTap?.call();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                        child: Row(
                          children: [
                            AppIconTile(
                              icon: action.icon,
                              size: 38,
                              radius: 12,
                              background: action.destructive
                                  ? c.danger.withValues(alpha: 0.1)
                                  : c.surfaceAlt,
                              foreground: action.destructive ? c.danger : c.primaryText,
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    action.label,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: action.destructive ? c.danger : c.primaryText,
                                    ),
                                  ),
                                  if (action.subtitle != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      action.subtitle!,
                                      style: TextStyle(fontSize: 12.5, color: c.secondaryText, fontFamily: 'Manrope'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (action.trailing != null) action.trailing!,
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 16 + MediaQuery.of(sheetContext).viewInsets.bottom),
            child: SecondaryButton(
              label: cancelLabel,
              onPressed: () => Navigator.pop(sheetContext),
              height: 48,
            ),
          ),
        ],
      );
    },
  );
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Continue',
  String cancelLabel = 'Cancel',
  bool destructive = false,
  IconData? icon,
}) async {
  final c = context.colors;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: c.surface,
      icon: icon == null
          ? null
          : Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: (destructive ? c.danger : c.primaryText).withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: destructive ? c.danger : c.primaryText, size: 23),
            ),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(message, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: cancelLabel,
                onPressed: () => Navigator.pop(dialogContext, false),
                height: 46,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(
                label: confirmLabel,
                danger: destructive,
                onPressed: () => Navigator.pop(dialogContext, true),
                height: 46,
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<String?> showInputDialog(
  BuildContext context, {
  required String title,
  String? message,
  String? hint,
  String? initialValue,
  String confirmLabel = 'Save',
  bool obscure = false,
  bool monospace = false,
  TextInputType? keyboardType,
}) async {
  final controller = TextEditingController(text: initialValue);
  final c = context.colors;
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: c.surface,
      title: Text(title, textAlign: TextAlign.center),
      content: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message != null) ...[
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: c.secondaryText, fontSize: 13.5, fontFamily: 'Manrope')),
            const SizedBox(height: 16),
          ],
          AppTextField(
            controller: controller,
            hint: hint,
            obscure: obscure,
            monospace: monospace,
            autofocus: true,
            keyboardType: keyboardType,
            onSubmitted: (value) => Navigator.pop(dialogContext, value),
          ),
        ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        Row(
          children: [
            Expanded(
              child: SecondaryButton(label: 'Cancel', onPressed: () => Navigator.pop(dialogContext), height: 46),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(label: confirmLabel, onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), height: 46),
            ),
          ],
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label, String? subtitle, IconData? icon})> options,
  T? selected,
  String? subtitle,
}) {
  return showAppSheet<T>(
    context,
    builder: (sheetContext) {
      final c = sheetContext.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: title, subtitle: subtitle, onClose: () => Navigator.pop(sheetContext)),
          Flexible(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
              children: [
                for (final option in options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: option.value == selected ? c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(sheetContext, option.value),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          child: Row(
                            children: [
                              if (option.icon != null) ...[
                                AppIconTile(icon: option.icon!, size: 36, radius: 11),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(option.label, style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 14.5)),
                                    if (option.subtitle != null) ...[
                                      const SizedBox(height: 2),
                                      Text(option.subtitle!, style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, color: c.secondaryText)),
                                    ],
                                  ],
                                ),
                              ),
                              if (option.value == selected)
                                Icon(Icons.check_circle_rounded, size: 20, color: c.primaryText),
                            ],
                          ),
                        ),
                      ),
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

void showToast(BuildContext context, String message, {IconData? icon, bool error = false}) {
  final c = context.colors;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: c.primaryText,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: error ? c.danger : c.brand),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontFamily: 'Manrope', color: c.background, fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
  );
}
