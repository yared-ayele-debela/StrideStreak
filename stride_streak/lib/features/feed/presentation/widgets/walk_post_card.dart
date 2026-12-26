import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import 'post_action_bar.dart';
import 'post_header.dart';
import 'route_map_thumbnail.dart';

/// Walk post variant showcasing a static route map thumbnail, distance, time,
/// and step summary.
class WalkPostCard extends StatelessWidget {
  const WalkPostCard({
    super.key,
    required this.post,
    required this.heroTag,
    required this.onTap,
    required this.onLike,
    required this.onComment,
    required this.onCheer,
    required this.onShare,
  });

  final FeedPost post;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onCheer;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final distanceKm = post.walkDistanceKm ?? 5.0;
    final durationMinutes = post.walkDurationMinutes ?? 48;
    final formattedSteps = NumberFormat.decimalPattern().format(
      post.walkSteps ?? 6500,
    );

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.cardBorderRadius,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PostHeader(
                post: post,
                badgeLabel: 'WALK',
                badgeColor: colors.primary,
              ),
              const SizedBox(height: AppSpacing.sm),
              RouteMapThumbnail(
                distanceKm: distanceKm,
                durationMinutes: durationMinutes,
                routeName: post.walkRouteName,
                heroTag: heroTag,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _WalkStatChip(
                      icon: Icons.straighten_rounded,
                      color: colors.skyBlue,
                      value: '${distanceKm.toStringAsFixed(1)} km',
                      label: 'Distance',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _WalkStatChip(
                      icon: Icons.timer_rounded,
                      color: colors.primary,
                      value: '$durationMinutes min',
                      label: 'Time',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _WalkStatChip(
                      icon: Icons.directions_walk_rounded,
                      color: colors.streakOrange,
                      value: formattedSteps,
                      label: 'Steps',
                    ),
                  ),
                ],
              ),
              if (post.caption.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(post.caption, style: textTheme.bodyLarge),
              ],
              const SizedBox(height: AppSpacing.sm),
              PostActionBar(
                post: post,
                onLike: onLike,
                onComment: onComment,
                onCheer: onCheer,
                onShare: onShare,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalkStatChip extends StatelessWidget {
  const _WalkStatChip({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: AppRadius.inputBorderRadius,
        border: Border.all(color: colors.border, width: AppSizes.borderWidth),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
