import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../feed/domain/feed_models.dart';
import '../../domain/walk_models.dart';
import '../providers/walk_controller.dart';
import '../widgets/mini_route_thumbnail.dart';

/// Walk History list displaying past walks with small route thumbnails,
/// distance, duration, pace, and tap-to-replay summary detail.
class WalkHistoryScreen extends ConsumerWidget {
  const WalkHistoryScreen({super.key});

  static final NumberFormat _numFmt = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final walks = ref.watch(walkHistoryProvider);
    final totalKm = walks.fold<double>(0, (sum, w) => sum + w.distanceKm);
    final totalSteps = walks.fold<int>(0, (sum, w) => sum + w.steps);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Walk History'),
        actions: [
          IconButton(
            tooltip: 'Start a new walk',
            onPressed: () {
              HapticFeedback.selectionClick();
              context.push(AppRoutes.startWalk);
            },
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: colors.primary,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: walks.isEmpty
                ? Padding(
                    padding: AppSpacing.screenPadding,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.directions_walk_rounded,
                                size: AppSizes.iconXl,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'No walks recorded yet',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Record your first walk to see your route map thumbnails and pace history here.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            PrimaryButton(
                              label: 'Start a Walk',
                              onPressed: () => context.push(AppRoutes.startWalk),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: AppSpacing.screenPadding,
                    itemCount: walks.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          key: const ValueKey('walk_history_summary'),
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _HistoryHeaderStat(
                                      value: '${walks.length}',
                                      label: 'Walks',
                                      accent: colors.primary,
                                    ),
                                  ),
                                  Container(
                                    width: 1.5,
                                    height: 34,
                                    color: colors.border,
                                  ),
                                  Expanded(
                                    child: _HistoryHeaderStat(
                                      value: '${totalKm.toStringAsFixed(1)} km',
                                      label: 'Distance',
                                      accent: colors.skyBlue,
                                    ),
                                  ),
                                  Container(
                                    width: 1.5,
                                    height: 34,
                                    color: colors.border,
                                  ),
                                  Expanded(
                                    child: _HistoryHeaderStat(
                                      value: _numFmt.format(totalSteps),
                                      label: 'Steps',
                                      accent: colors.streakOrange,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      final walkIndex = index - 1;
                      final walk = walks[walkIndex];
                      return Padding(
                        key: ValueKey('walk_${walk.id}'),
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _WalkHistoryCard(
                          session: walk,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            context.push(
                              AppRoutes.walkSummaryPath(walkId: walk.id),
                            );
                          },
                        )
                            .animate(delay: ((walkIndex % 6) * 50).ms)
                            .fadeIn(duration: 280.ms)
                            .slideY(begin: 0.06, end: 0),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _HistoryHeaderStat extends StatelessWidget {
  const _HistoryHeaderStat({
    required this.value,
    required this.label,
    required this.accent,
  });

  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: textTheme.titleLarge?.copyWith(
                color: accent,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _WalkHistoryCard extends StatelessWidget {
  const _WalkHistoryCard({
    required this.session,
    required this.onTap,
  });

  final WalkSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorderRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              MiniRouteThumbnail(
                points: session.latLngPoints,
                size: 76,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            session.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          formatRelativeTime(session.endedAt),
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 4,
                      children: [
                        _WalkStatPill(
                          icon: Icons.straighten_rounded,
                          color: colors.primary,
                          text: '${session.distanceKm.toStringAsFixed(2)} km',
                        ),
                        _WalkStatPill(
                          icon: Icons.timer_outlined,
                          color: colors.skyBlue,
                          text: session.formattedDuration,
                        ),
                        _WalkStatPill(
                          icon: Icons.speed_rounded,
                          color: colors.streakOrange,
                          text: '${session.formattedPace}/km',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalkStatPill extends StatelessWidget {
  const _WalkStatPill({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: AppRadius.fullBorderRadius,
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 11,
              color: colors.textPrimary,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
