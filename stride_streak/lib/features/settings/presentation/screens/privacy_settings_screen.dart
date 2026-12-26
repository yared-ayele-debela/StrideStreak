import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../providers/settings_controller.dart';

/// Privacy settings with a Public / Private account switch and clear explanation.
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isPrivate = ref.watch(
      settingsControllerProvider.select((s) => s.isPrivateAccount),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: (isPrivate
                                          ? colors.skyBlue
                                          : colors.primary)
                                      .withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isPrivate
                                      ? Icons.lock_rounded
                                      : Icons.public_rounded,
                                  color: isPrivate
                                      ? colors.skyBlue
                                      : colors.primary,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Private account',
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      isPrivate
                                          ? 'Currently Private'
                                          : 'Currently Public',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: isPrivate
                                            ? colors.skyBlue
                                            : colors.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: isPrivate,
                                activeTrackColor: colors.primary,
                                onChanged: (value) {
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(settingsControllerProvider.notifier)
                                      .setPrivateAccount(value);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Divider(),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            isPrivate
                                ? 'Only followers you approve can view your walks, streak stats, and feed posts. New followers must send a follow request.'
                                : 'Anyone on StrideStreak can find your profile, view your public walks and streak stats, and follow you right away.',
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.how_to_reg_rounded,
                        color: colors.skyBlue,
                      ),
                      title: Text(
                        'Manage follow requests',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: const Text(
                        'Approve or decline pending followers',
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: colors.textMuted,
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        context.push(AppRoutes.followRequests);
                      },
                    ),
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
