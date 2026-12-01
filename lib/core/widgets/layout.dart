import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'logo.dart';
import 'ui.dart';

class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
    this.subtitle,
    this.hideTitleOnNarrow = false,
  });

  final String title;
  final Widget? leading;
  final List<Widget> actions;
  final String? subtitle;
  final bool hideTitleOnNarrow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final showTitle = !hideTitleOnNarrow || MediaQuery.sizeOf(context).width >= 700;
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!showTitle)
            const SizedBox.shrink()
          else if (subtitle == null)
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: c.primaryText,
                  ),
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: c.tertiaryText)),
              ],
            ),
          Positioned(
            left: 12,
            child: leading ?? const SizedBox.shrink(),
          ),
          Positioned(
            right: 12,
            child: Row(mainAxisSize: MainAxisSize.min, children: actions),
          ),
        ],
      ),
    );
  }
}

class BackButtonCircle extends StatelessWidget {
  const BackButtonCircle({super.key, this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return CircleIconButton(
      icon: Icons.arrow_back_ios_new_rounded,
      iconSize: 16,
      size: 40,
      tooltip: 'Back',
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}

class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 760, this.padding = const EdgeInsets.symmetric(horizontal: 20)});
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class ResponsivePage extends StatelessWidget {
  const ResponsivePage({
    super.key,
    required this.child,
    this.maxWidth = 760,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 24),
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onSettings,
    required this.items,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onSettings;
  final List<NavItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 66,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: context.isDark ? 0.32 : 0.07),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavTab(
                        item: items[i],
                        selected: selectedIndex == i,
                        onTap: () => onSelect(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: c.surface,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: context.isDark ? 0.32 : 0.07),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: IconButton(
              onPressed: onSettings,
              tooltip: 'Settings',
              icon: Icon(
                selectedIndex == items.length ? Icons.settings_rounded : Icons.settings_outlined,
                size: 23,
                color: selectedIndex == items.length ? c.primaryText : c.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({required this.item, required this.selected, required this.onTap});
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
        height: 54,
        decoration: BoxDecoration(
          color: selected ? c.surfaceAlt : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? item.selectedIcon : item.icon,
              size: 21,
              color: selected ? c.primaryText : c.tertiaryText,
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: -0.1,
                color: selected ? c.primaryText : c.tertiaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NavItem {
  const NavItem({required this.label, required this.icon, required this.selectedIcon});
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class SideNav extends StatelessWidget {
  const SideNav({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.items,
    required this.footer,
    this.onNew,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<NavItem> items;
  final Widget footer;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 250,
      decoration: BoxDecoration(
        color: c.background,
        border: Border(right: BorderSide(color: c.separator)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    const AppLogo(size: 34, showWordmark: true, wordmarkSize: 19),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Private SSH workspace',
                  style: TextStyle(fontSize: 11.5, color: c.tertiaryText, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 24),
              if (onNew != null) ...[
                PrimaryButton(label: 'New host', icon: Icons.add_rounded, onPressed: onNew, height: 46),
                const SizedBox(height: 18),
              ],
              for (var i = 0; i < items.length; i++) ...[
                _SideNavItem(
                  item: items[i],
                  selected: selectedIndex == i,
                  onTap: () => onSelect(i),
                ),
                const SizedBox(height: 4),
              ],
              const Spacer(),
              footer,
            ],
          ),
        ),
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({required this.item, required this.selected, required this.onTap});
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: context.isDark ? 0.25 : 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                selected ? item.selectedIcon : item.icon,
                size: 20,
                color: selected ? c.primaryText : c.tertiaryText,
              ),
              const SizedBox(width: 11),
              Text(
                item.label,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? c.primaryText : c.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
