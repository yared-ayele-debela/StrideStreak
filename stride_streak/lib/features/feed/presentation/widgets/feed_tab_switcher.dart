import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';

/// Top segmented tab switcher for toggling between Following and Discover feeds.
class FeedTabSwitcher extends StatelessWidget {
  const FeedTabSwitcher({
    super.key,
    required this.activeTab,
    required this.onChanged,
  });

  final FeedTab activeTab;
  final ValueChanged<FeedTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.fullBorderRadius,
        border: Border.all(
          color: colors.border,
          width: AppSizes.borderWidthThick,
        ),
      ),
      child: Row(
        children: [
          _TabSegment(
            label: 'Following',
            selected: activeTab == FeedTab.following,
            colors: colors,
            textTheme: textTheme,
            onTap: () {
              if (activeTab != FeedTab.following) {
                HapticFeedback.selectionClick();
                onChanged(FeedTab.following);
              }
            },
          ),
          _TabSegment(
            label: 'Discover',
            selected: activeTab == FeedTab.discover,
            colors: colors,
            textTheme: textTheme,
            onTap: () {
              if (activeTab != FeedTab.discover) {
                HapticFeedback.selectionClick();
                onChanged(FeedTab.discover);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _TabSegment extends StatelessWidget {
  const _TabSegment({
    required this.label,
    required this.selected,
    required this.colors,
    required this.textTheme,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppColorsExtension colors;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: '$label feed tab',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? colors.skyBlue : colors.surface.withValues(alpha: 0),
              borderRadius: AppRadius.fullBorderRadius,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: textTheme.titleMedium?.copyWith(
                color: selected ? colors.onBrand : colors.textMuted,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
