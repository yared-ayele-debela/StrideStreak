import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme.dart';
import '../../../feed/presentation/widgets/avatar_flame_badge.dart';
import '../../../search/presentation/providers/social_graph_controller.dart';

/// Follow Requests screen with Accept and Decline buttons on each pending row.
class FollowRequestsScreen extends ConsumerWidget {
  const FollowRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final requests = ref.watch(socialGraphProvider).pendingRequests;

    return Scaffold(
      appBar: AppBar(title: const Text('Follow Requests')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: requests.isEmpty
                ? Padding(
                    padding: AppSpacing.screenPadding,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 52,
                              color: colors.primary,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'No pending requests',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'When walkers ask to follow your private profile, you can approve them here.',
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
                    itemCount: requests.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final user = requests[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  AvatarFlameBadge(
                                    initial: user.initial,
                                    streakDays: user.streakDays,
                                    accent: user.accent,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user.name,
                                          style: textTheme.titleMedium,
                                        ),
                                        Text(
                                          '@${user.username} • ${user.streakDays}d streak',
                                          style: textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: colors.primary,
                                        foregroundColor: colors.onBrand,
                                      ),
                                      onPressed: () {
                                        HapticFeedback.mediumImpact();
                                        ref
                                            .read(socialGraphProvider.notifier)
                                            .acceptFollowRequest(user.id);
                                      },
                                      child: const Text('Accept'),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () {
                                        HapticFeedback.lightImpact();
                                        ref
                                            .read(socialGraphProvider.notifier)
                                            .declineFollowRequest(user.id);
                                      },
                                      child: const Text('Decline'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
