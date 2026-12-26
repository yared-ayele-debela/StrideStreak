import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/theme/theme.dart';
import '../../../feed/domain/feed_models.dart';
import '../../domain/cheer_models.dart';
import '../providers/cheers_controller.dart';

/// Grouped Cheers Inbox displaying friend cheers with stacked avatars, reaction
/// emoji pills, and unread indicators.
class CheersInboxScreen extends ConsumerWidget {
  const CheersInboxScreen({super.key});

  Color _accentColor(FriendAccent accent, AppColorsExtension colors) {
    switch (accent) {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final cheersState = ref.watch(cheersControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cheers Inbox'),
        actions: [
          if (cheersState.unreadCount > 0)
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                ref.read(cheersControllerProvider.notifier).markAllRead();
              },
              child: Text(
                'Mark all read',
                style: textTheme.labelMedium?.copyWith(
                  color: colors.skyBlue,
                  fontWeight: FontWeight.w800,
                ),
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
            child: ListView.separated(
              padding: AppSpacing.screenPadding,
              itemCount: cheersState.groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final group = cheersState.groups[index];
                return Card(
                  color: group.isUnread
                      ? colors.streakOrange.withValues(alpha: 0.08)
                      : colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.cardBorderRadius,
                    side: BorderSide(
                      color: group.isUnread
                          ? colors.streakOrange.withValues(alpha: 0.45)
                          : colors.border,
                      width: AppSizes.borderWidthThick,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: AppRadius.cardBorderRadius,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(cheersControllerProvider.notifier)
                          .markRead(group.id);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StackedSenderAvatars(
                            senders: group.senders,
                            colorResolver: (a) => _accentColor(a, colors),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        group.summary,
                                        style: textTheme.titleMedium?.copyWith(
                                          fontWeight: group.isUnread
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (group.isUnread) ...[
                                      const SizedBox(width: AppSpacing.xs),
                                      Container(
                                        width: AppSizes.statusDot,
                                        height: AppSizes.statusDot,
                                        margin: const EdgeInsets.only(top: 6),
                                        decoration: BoxDecoration(
                                          color: colors.streakOrange,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Row(
                                  children: [
                                    Wrap(
                                      spacing: 4,
                                      children: group.reactions
                                          .map(
                                            (r) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: colors.background,
                                                borderRadius:
                                                    AppRadius.fullBorderRadius,
                                                border: Border.all(
                                                  color: colors.border,
                                                ),
                                              ),
                                              child: Text(
                                                r.emoji,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                    const Spacer(),
                                    Text(
                                      formatRelativeTime(group.createdAt),
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                    .animate(delay: (index * 55).ms)
                    .fadeIn(duration: 280.ms)
                    .slideY(begin: 0.06, end: 0);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StackedSenderAvatars extends StatelessWidget {
  const _StackedSenderAvatars({
    required this.senders,
    required this.colorResolver,
  });

  final List<CheerSender> senders;
  final Color Function(FriendAccent) colorResolver;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final visible = senders.take(3).toList();
    const avatarSize = 36.0;
    const overlap = 18.0;
    final width = avatarSize + (visible.length - 1) * overlap;

    return SizedBox(
      width: width.clamp(avatarSize, 80),
      height: avatarSize + 4,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * overlap,
              child: Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  color: colorResolver(visible[i].accent).withValues(
                    alpha: 0.2,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.background,
                    width: 2.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  visible[i].initial,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colorResolver(visible[i].accent),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
