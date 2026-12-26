import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../feed/domain/feed_models.dart';
import '../../../search/presentation/providers/social_graph_controller.dart';
import '../widgets/badge_detail_sheet.dart';

/// Badges grid displaying earned badges in full color and locked badges in
/// greyscale with progress bars; tapping any badge opens [BadgeDetailSheet].
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key});

  Color _tierColor(BadgeTier tier, AppColorsExtension colors) {
    switch (tier) {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final badges = ref.watch(socialGraphProvider).badges;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Badges'),
        actions: [
          IconButton(
            tooltip: 'Preview badge unlock',
            onPressed: () => context.push(AppRoutes.badgeUnlock),
            icon: Icon(Icons.auto_awesome_rounded, color: colors.goldLip),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: GridView.builder(
              padding: AppSpacing.screenPadding,
              itemCount: badges.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (context, index) {
                final badge = badges[index];
                final color = badge.isEarned
                    ? _tierColor(badge.tier, colors)
                    : colors.textMuted;

                return Card(
                  child: InkWell(
                    borderRadius: AppRadius.cardBorderRadius,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      showBadgeDetailSheet(context, badge: badge);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ColorFiltered(
                            colorFilter: badge.isEarned
                                ? const ColorFilter.mode(
                                    Colors.transparent,
                                    BlendMode.dst,
                                  )
                                : const ColorFilter.matrix(<double>[
                                    0.2126, 0.7152, 0.0722, 0, 0, //
                                    0.2126, 0.7152, 0.0722, 0, 0, //
                                    0.2126, 0.7152, 0.0722, 0, 0, //
                                    0, 0, 0, 0.65, 0, //
                                  ]),
                            child: Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                                border: Border.all(color: color, width: 2.5),
                              ),
                              child: Icon(badge.icon, size: 34, color: color),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            badge.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium?.copyWith(
                              color: badge.isEarned
                                  ? colors.textPrimary
                                  : colors.textMuted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          if (badge.isEarned)
                            Text(
                              'Unlocked',
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          else ...[
                            ProgressBar(
                              progress: badge.progress,
                              height: 10,
                              fillColor: colors.skyBlue,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${(badge.progress * 100).round()}%',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                )
                    .animate(delay: (index * 45).ms)
                    .fadeIn(duration: 260.ms)
                    .scale(
                      begin: const Offset(0.92, 0.92),
                      end: const Offset(1, 1),
                    );
              },
            ),
          ),
        ),
      ),
    );
  }
}
