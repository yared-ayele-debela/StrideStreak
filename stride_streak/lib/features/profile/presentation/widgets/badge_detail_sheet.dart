import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../feed/domain/feed_models.dart';
import '../../domain/badge_models.dart';

/// Bottom sheet displaying a badge's full emblem, description, earned date or
/// lock progress bar, and a share button.
Future<void> showBadgeDetailSheet(
  BuildContext context, {
  required ProfileBadge badge,
  VoidCallback? onShare,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.appColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (sheetContext) {
      return BadgeDetailSheet(
        badge: badge,
        onShare: () {
          Navigator.of(sheetContext).pop();
          if (onShare != null) {
            onShare();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Shared "${badge.title}" badge!')),
            );
          }
        },
      );
    },
  );
}

class BadgeDetailSheet extends StatelessWidget {
  const BadgeDetailSheet({
    super.key,
    required this.badge,
    required this.onShare,
  });

  final ProfileBadge badge;
  final VoidCallback onShare;

  Color _tierColor(AppColorsExtension colors) {
    if (!badge.isEarned) return colors.textMuted;
    switch (badge.tier) {
      case BadgeTier.gold:
        return colors.gold;
      case BadgeTier.skyBlue:
        return colors.skyBlue;
      case BadgeTier.primary:
        return colors.primary;
      case BadgeTier.streakOrange:
        return colors.streakOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = _tierColor(colors);
    final dateText = badge.earnedDate != null
        ? 'Earned ${DateFormat.yMMMd().format(badge.earnedDate!)}'
        : 'Locked • ${NumberFormat.decimalPattern().format(badge.progressCurrent)} / ${NumberFormat.decimalPattern().format(badge.progressTarget)}';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderLip,
                  borderRadius: AppRadius.fullBorderRadius,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: badge.isEarned ? 0.2 : 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 3),
                ),
                child: Icon(badge.icon, size: 48, color: accent),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              badge.title,
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              badge.description,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              dateText,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(
                color: badge.isEarned ? colors.primary : colors.textMuted,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (!badge.isEarned) ...[
              const SizedBox(height: AppSpacing.sm),
              ProgressBar(progress: badge.progress, fillColor: colors.skyBlue),
            ],
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: badge.isEarned ? 'Share Badge' : 'Keep Walking',
              icon: Icon(
                badge.isEarned
                    ? Icons.ios_share_rounded
                    : Icons.directions_walk_rounded,
                color: colors.onBrand,
                size: AppSizes.iconSm,
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                onShare();
              },
            ),
          ],
        ),
      ),
    );
  }
}
