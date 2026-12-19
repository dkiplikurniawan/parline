import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

@immutable
class NavItem {
  const NavItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.badge = 0,
    this.emphasized = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;

  /// Count shown on the icon (outbox queue, drafts to review); hidden at 0.
  final int badge;

  /// The centre action (Scan): a gradient button that opens a screen instead of a tab.
  final bool emphasized;
}

/// White bottom bar: the active tab gets a brand top indicator, filled icon and brand label;
/// the emphasised centre item is a gradient button. Every item is a labelled 48 dp+ target.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      boxShadow: Shadows.raised,
      border: Border(top: BorderSide(color: AppColors.borderSubtle)),
    ),
    child: Material(
      color: AppColors.bgPrimary,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, item) in items.indexed)
                Expanded(
                  child: _NavButton(
                    item: item,
                    selected: index == selectedIndex && !item.emphasized,
                    onTap: () => onSelected(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final animate = !MediaQuery.disableAnimationsOf(context);
    final color = selected ? AppColors.brandSolid : AppColors.textSecondary;
    final Widget icon;
    if (item.emphasized) {
      icon = Container(
        width: 52,
        height: 40,
        decoration: BoxDecoration(
          gradient: AppGradients.brand,
          borderRadius: BorderRadius.circular(Radii.md),
          boxShadow: Shadows.brand,
        ),
        child: Icon(item.icon, size: 24, color: AppColors.textOnBrand),
      );
    } else {
      icon = Badge(
        isLabelVisible: item.badge > 0,
        backgroundColor: AppColors.brandSolid,
        textColor: AppColors.textOnBrand,
        label: Text(item.badge > 99 ? '99+' : '${item.badge}'),
        child: Icon(
          selected ? item.selectedIcon ?? item.icon : item.icon,
          size: 24,
          color: selected ? AppColors.brandSolid : AppColors.textTertiary,
        ),
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: item.badge > 0 ? '${item.label}, ${l10n.navBadge(item.badge)}' : item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(Radii.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
                height: 3,
                width: selected ? 28 : 0,
                decoration: const BoxDecoration(
                  color: AppColors.brandSolid,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(height: 40, child: Center(child: icon)),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: Space.s2),
            ],
          ),
        ),
      ),
    );
  }
}
