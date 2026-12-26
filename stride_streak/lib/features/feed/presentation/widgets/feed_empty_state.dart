import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';

/// Empty feed state encouraging users to follow friends and discover walkers.
class FeedEmptyState extends StatelessWidget {
  const FeedEmptyState({
    super.key,
    required this.onFindFriends,
  });

  final VoidCallback onFindFriends;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.screenPadding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: colors.skyBlue.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.group_add_rounded,
                      size: AppSizes.iconXl,
                      color: colors.skyBlue,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Follow friends to see their walks',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Cheer on streak milestones, explore new local routes, and stay motivated together.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Find friends',
                    backgroundColor: colors.skyBlue,
                    lipColor: colors.skyBlueLip,
                    icon: Icon(
                      Icons.explore_rounded,
                      color: colors.onBrand,
                      size: AppSizes.iconSm,
                    ),
                    onPressed: onFindFriends,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
