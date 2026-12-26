import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/theme/theme.dart';
import '../providers/settings_controller.dart';

/// Blocked users list with Unblock buttons and Undo snackbar.
class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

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
    final blocked = ref.watch(
      settingsControllerProvider.select((s) => s.blockedUsers),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Blocked Users')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: blocked.isEmpty
                ? Padding(
                    padding: AppSpacing.screenPadding,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.verified_user_outlined,
                                size: AppSizes.iconLg,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'No blocked users',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'People you block won\'t be able to view your profile, cheer your streaks, or invite you to challenges.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: AppSpacing.screenPadding,
                    itemCount: blocked.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final user = blocked[index];
                      final accent = _accentColor(user.accent, colors);
                      return Card(
                        key: ValueKey('blocked_${user.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: AppSizes.avatarSm,
                                height: AppSizes.avatarSm,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.45),
                                    width: 2,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  user.initial,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      user.handle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.error,
                                  side: BorderSide(
                                    color: colors.error.withValues(alpha: 0.55),
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadius.fullBorderRadius,
                                  ),
                                ),
                                onPressed: () {
                                  HapticFeedback.mediumImpact();
                                  final notifier = ref.read(
                                    settingsControllerProvider.notifier,
                                  );
                                  final removed = notifier.unblockUser(user.id);
                                  if (removed == null) return;
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Unblocked ${removed.name}',
                                        ),
                                        action: SnackBarAction(
                                          label: 'UNDO',
                                          textColor: colors.gold,
                                          onPressed: () => notifier.reblockUser(
                                            index,
                                            removed,
                                          ),
                                        ),
                                      ),
                                    );
                                },
                                child: const Text(
                                  'Unblock',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                          .animate(delay: (index * 45).ms)
                          .fadeIn(duration: 240.ms)
                          .slideY(begin: 0.05, end: 0);
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
