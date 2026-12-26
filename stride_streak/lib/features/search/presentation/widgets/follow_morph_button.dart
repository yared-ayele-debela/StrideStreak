import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/search_models.dart';

/// Animated Follow / Following / Request to follow / Requested button using
/// [AnimatedSwitcher] for a smooth tactile morph between states.
class FollowMorphButton extends StatelessWidget {
  const FollowMorphButton({
    super.key,
    required this.status,
    required this.onPressed,
    this.isPrivate = false,
    this.compact = true,
  });

  final FollowStatus status;
  final VoidCallback onPressed;
  final bool isPrivate;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final String label;
    final Color bg;
    final Color border;
    final Color fg;
    final IconData? icon;

    switch (status) {
      case FollowStatus.notFollowing:
        label = isPrivate ? 'Request to follow' : 'Follow';
        bg = colors.skyBlue;
        border = colors.skyBlueLip;
        fg = colors.onBrand;
        icon = isPrivate ? Icons.lock_open_rounded : Icons.person_add_rounded;
      case FollowStatus.following:
        label = 'Following';
        bg = colors.surface;
        border = colors.border;
        fg = colors.textPrimary;
        icon = Icons.check_rounded;
      case FollowStatus.requested:
        label = 'Requested';
        bg = colors.surface;
        border = colors.streakOrange;
        fg = colors.streakOrange;
        icon = Icons.schedule_rounded;
    }

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: Container(
            key: ValueKey('${status.name}_$isPrivate'),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.sm : AppSpacing.md,
              vertical: compact ? 8 : 11,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: AppRadius.fullBorderRadius,
              border: Border.all(
                color: border,
                width: AppSizes.borderWidthThick,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: compact ? 15 : 18, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontSize: compact ? 12 : 14,
                    fontWeight: FontWeight.w800,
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
