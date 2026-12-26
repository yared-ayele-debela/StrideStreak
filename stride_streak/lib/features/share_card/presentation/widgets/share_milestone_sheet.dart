import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';

/// Bottom sheet celebrating 7, 30, or 100-day streak milestones and prompting
/// the user to share their custom streak card.
Future<void> showShareMilestoneSheet(
  BuildContext context, {
  required int milestoneDays,
  required VoidCallback onShareNow,
}) {
  HapticFeedback.heavyImpact();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.appColors.background,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (sheetContext) {
      return ShareMilestoneSheet(
        milestoneDays: milestoneDays,
        onShareNow: () {
          Navigator.of(sheetContext).pop();
          onShareNow();
        },
      );
    },
  );
}

class ShareMilestoneSheet extends StatelessWidget {
  const ShareMilestoneSheet({
    super.key,
    required this.milestoneDays,
    required this.onShareNow,
  });

  final int milestoneDays;
  final VoidCallback onShareNow;

  String _tagline() {
    if (milestoneDays >= 100) {
      return 'Triple digits! Celebrate your 100-day legend status.';
    }
    if (milestoneDays >= 30) {
      return 'A full month of showing up every single day!';
    }
    return 'One full week of unbroken daily walks!';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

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
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colors.streakOrange, colors.gold],
                  ),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const FlameVector(size: 74),
              )
                  .animate()
                  .scale(
                    begin: const Offset(0.7, 0.7),
                    end: const Offset(1, 1),
                    duration: 420.ms,
                    curve: Curves.elasticOut,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Share your milestone!',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '$milestoneDays DAY STREAK — ${_tagline()}',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Share $milestoneDays-Day Card',
              backgroundColor: colors.streakOrange,
              lipColor: colors.streakOrangeLip,
              icon: Icon(
                Icons.ios_share_rounded,
                color: colors.onBrand,
                size: AppSizes.iconSm,
              ),
              onPressed: onShareNow,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Maybe later',
                style: textTheme.titleMedium?.copyWith(color: colors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
