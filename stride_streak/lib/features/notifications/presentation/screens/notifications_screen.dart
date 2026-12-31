import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme.dart';
import '../../../feed/domain/feed_models.dart';
import '../../domain/notification_models.dart';
import '../providers/notifications_controller.dart';

/// Notifications screen showing notifications grouped into Today
/// and This week, with swipe-to-dismiss and empty state.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  (IconData, Color) _typeVisual(
    AppNotificationType type,
    AppColorsExtension colors,
  ) {
    switch (type) {
      case AppNotificationType.newFollower:
        return (Icons.person_add_alt_1_rounded, colors.skyBlue);
      case AppNotificationType.followRequest:
        return (Icons.how_to_reg_rounded, colors.skyBlue);
      case AppNotificationType.like:
        return (Icons.favorite_rounded, colors.error);
      case AppNotificationType.comment:
        return (Icons.chat_bubble_rounded, colors.primary);
      case AppNotificationType.challengeInvite:
        return (Icons.flag_rounded, colors.streakOrange);
      case AppNotificationType.leagueResult:
        return (Icons.emoji_events_rounded, colors.goldLip);
      case AppNotificationType.badgeEarned:
        return (Icons.workspace_premium_rounded, colors.primary);
      case AppNotificationType.streakAtRisk:
        return (Icons.local_fire_department_rounded, colors.streakOrange);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final items = ref.watch(notificationsControllerProvider);

    final todayItems = items
        .where((i) => i.group == NotificationTimeGroup.today)
        .toList();
    final weekItems = items
        .where((i) => i.group == NotificationTimeGroup.thisWeek)
        .toList();

    // Build a flat lazy-renderable model list (section headers + rows) for ListView.builder.
    final flatEntries = <Object>[
      if (todayItems.isNotEmpty) 'Today',
      ...todayItems,
      if (weekItems.isNotEmpty) 'This week',
      ...weekItems,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: items.isEmpty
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
                                color: colors.skyBlue.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_none_rounded,
                                size: AppSizes.iconXl,
                                color: colors.skyBlue,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'You\'re all caught up!',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'New followers, cheers, league updates, and challenge invites will land right here.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: AppSpacing.screenPadding,
                    itemCount: flatEntries.length,
                    itemBuilder: (context, index) {
                      final entry = flatEntries[index];
                      if (entry is String) {
                        return Padding(
                          key: ValueKey('notif_section_$entry'),
                          padding: EdgeInsets.only(
                            top: index == 0 ? 0 : AppSpacing.md,
                            bottom: AppSpacing.sm,
                          ),
                          child: Text(entry, style: textTheme.headlineSmall),
                        );
                      }

                      final item = entry as AppNotificationItem;
                      return _buildRow(
                        context,
                        ref,
                        item,
                        items.indexOf(item),
                        index,
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    WidgetRef ref,
    AppNotificationItem item,
    int listIndex,
    int animIndex,
  ) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final (icon, accent) = _typeVisual(item.type, colors);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Dismissible(
        key: ValueKey(item.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: AppSpacing.lg),
          decoration: BoxDecoration(
            color: colors.error,
            borderRadius: AppRadius.cardBorderRadius,
          ),
          child: Icon(Icons.delete_rounded, color: colors.onBrand),
        ),
        onDismissed: (_) {
          HapticFeedback.lightImpact();
          final notifier = ref.read(notificationsControllerProvider.notifier);
          notifier.dismiss(item.id);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Dismissed "${item.title}"'),
                action: SnackBarAction(
                  label: 'UNDO',
                  textColor: colors.gold,
                  onPressed: () => notifier.restore(listIndex, item),
                ),
              ),
            );
        },
        child: Card(
          color: item.isRead
              ? colors.surface
              : accent.withValues(alpha: 0.08),
          child: InkWell(
            borderRadius: AppRadius.cardBorderRadius,
            onTap: () {
              HapticFeedback.selectionClick();
              ref
                  .read(notificationsControllerProvider.notifier)
                  .markRead(item.id);
            },
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: AppSizes.avatarSm,
                    height: AppSizes.avatarSm,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: AppSizes.iconMd, color: accent),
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
                                item.title,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              formatRelativeTime(item.createdAt),
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(item.body, style: textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      )
          .animate(delay: ((animIndex % 6) * 45).ms)
          .fadeIn(duration: 260.ms)
          .slideY(begin: 0.05, end: 0),
    );
  }
}
