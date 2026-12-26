import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/theme/theme.dart';
import '../../../cheers/domain/cheer_models.dart';
import '../../../cheers/presentation/widgets/cheer_button.dart';
import '../../domain/leaderboard_models.dart';

/// Ranked user row with top-3 gold/silver/bronze medals, rank-change arrows,
/// my-row highlight, Hero avatar, and optional Cheer button (Friends tab).
class LeaderboardRowCard extends StatelessWidget {
  const LeaderboardRowCard({
    super.key,
    required this.entry,
    this.showCheerButton = false,
    this.cheeredReaction,
    this.onCheer,
    this.onTap,
    this.heroTag,
    this.elevated = false,
  });

  final LeaderboardEntry entry;
  final bool showCheerButton;
  final CheerReaction? cheeredReaction;
  final ValueChanged<CheerReaction>? onCheer;
  final VoidCallback? onTap;
  final String? heroTag;
  final bool elevated;

  Color _accent(AppColorsExtension colors) {
    switch (entry.accent) {
      case FriendAccent.primary:
        return colors.primary;
      case FriendAccent.skyBlue:
        return colors.skyBlue;
      case FriendAccent.streakOrange:
        return colors.streakOrange;
      case FriendAccent.gold:
        return colors.goldLip;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final formattedSteps = NumberFormat.decimalPattern().format(
      entry.weeklySteps,
    );
    final accent = _accent(colors);

    final avatarCircle = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        shape: BoxShape.circle,
        border: Border.all(
          color: entry.isMe ? colors.primary : accent,
          width: AppSizes.borderWidthThick,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        entry.initial,
        style: textTheme.titleMedium?.copyWith(
          color: entry.isMe ? colors.primary : accent,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: entry.isMe
            ? colors.primary.withValues(alpha: 0.12)
            : colors.surface,
        borderRadius: AppRadius.cardBorderRadius,
        border: Border.all(
          color: entry.isMe ? colors.primary : colors.border,
          width: AppSizes.borderWidthThick,
        ),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.cardBorderRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 10,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 36,
                  child: Center(child: _buildRankBadge(colors, textTheme)),
                ),
                const SizedBox(width: AppSpacing.xs),
                heroTag != null
                    ? Hero(
                        tag: heroTag!,
                        child: Material(
                          type: MaterialType.transparency,
                          child: avatarCircle,
                        ),
                      )
                    : avatarCircle,
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: entry.isMe
                              ? colors.primary
                              : colors.textPrimary,
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '$formattedSteps steps',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _RankDeltaPill(delta: entry.rankDelta),
                        ],
                      ),
                    ],
                  ),
                ),
                if (showCheerButton && !entry.isMe && onCheer != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  CheerButton(
                    compact: true,
                    isSent: cheeredReaction != null,
                    selectedReaction: cheeredReaction,
                    onCheer: onCheer!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRankBadge(AppColorsExtension colors, TextTheme textTheme) {
    if (entry.rank <= 3) {
      final medalColor = switch (entry.rank) {
        1 => colors.gold,
        2 => colors.silver,
        _ => colors.bronze,
      };
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: medalColor,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.emoji_events_rounded,
          size: 17,
          color: colors.onBrand,
        ),
      );
    }
    return Text(
      '${entry.rank}',
      style: textTheme.titleMedium?.copyWith(
        color: entry.isMe ? colors.primary : colors.textMuted,
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _RankDeltaPill extends StatelessWidget {
  const _RankDeltaPill({required this.delta});

  final int delta;

  @override
  Widget build(BuildContext context) {
    if (delta == 0) return const SizedBox.shrink();
    final colors = context.appColors;
    final up = delta > 0;
    final color = up ? colors.primary : colors.error;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          up ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
          size: 18,
          color: color,
        ),
        Text(
          '${delta.abs()}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
