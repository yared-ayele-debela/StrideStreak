import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme.dart';
import '../providers/settings_controller.dart';

/// Notification settings with toggles for streak reminders, cheers, follows,
/// challenges, and leagues, plus a daily reminder time picker.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref,
    TimeOfDay initial,
  ) async {
    HapticFeedback.selectionClick();
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Daily streak reminder time',
    );
    if (picked == null) return;
    ref.read(settingsControllerProvider.notifier).setReminderTime(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final prefs = ref.watch(
      settingsControllerProvider.select((s) => s.notifications),
    );
    final notifier = ref.read(settingsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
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
                    child: Column(
                      children: [
                        _ToggleTile(
                          icon: Icons.local_fire_department_rounded,
                          accent: colors.streakOrange,
                          title: 'Streak reminders',
                          subtitle: 'Evening nudge if your daily goal is unfinished',
                          value: prefs.streakReminders,
                          onChanged: notifier.setStreakReminders,
                        ),
                        const Divider(indent: 64),
                        InkWell(
                          onTap: prefs.streakReminders
                              ? () => _pickReminderTime(
                                    context,
                                    ref,
                                    prefs.reminderTime,
                                  )
                              : null,
                          child: Opacity(
                            opacity: prefs.streakReminders ? 1.0 : 0.45,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.sm,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: colors.skyBlue.withValues(
                                        alpha: 0.14,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.schedule_rounded,
                                      size: 20,
                                      color: colors.skyBlue,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Reminder time',
                                          style: textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        Text(
                                          'Tap to pick when we nudge you',
                                          style: textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.skyBlue.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: AppRadius.fullBorderRadius,
                                      border: Border.all(
                                        color: colors.skyBlue.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      prefs.formattedReminderTime,
                                      style: textTheme.labelMedium?.copyWith(
                                        color: colors.skyBlue,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Column(
                      children: [
                        _ToggleTile(
                          icon: Icons.celebration_rounded,
                          accent: colors.streakOrange,
                          title: 'Cheers',
                          subtitle: 'When friends send claps and reactions',
                          value: prefs.cheers,
                          onChanged: notifier.setCheers,
                        ),
                        const Divider(indent: 64),
                        _ToggleTile(
                          icon: Icons.person_add_alt_1_rounded,
                          accent: colors.skyBlue,
                          title: 'Follows',
                          subtitle: 'New followers and follow requests',
                          value: prefs.follows,
                          onChanged: notifier.setFollows,
                        ),
                        const Divider(indent: 64),
                        _ToggleTile(
                          icon: Icons.flag_rounded,
                          accent: colors.primary,
                          title: 'Challenges',
                          subtitle: 'Invites, milestones, and final results',
                          value: prefs.challenges,
                          onChanged: notifier.setChallenges,
                        ),
                        const Divider(indent: 64),
                        _ToggleTile(
                          icon: Icons.emoji_events_rounded,
                          accent: colors.goldLip,
                          title: 'Leagues',
                          subtitle: 'Weekly promotions and standings updates',
                          value: prefs.leagues,
                          onChanged: notifier.setLeagues,
                        ),
                        const Divider(indent: 64),
                        _ToggleTile(
                          icon: Icons.favorite_rounded,
                          accent: colors.error,
                          title: 'Likes & comments',
                          subtitle: 'Activity on your posts and replies',
                          value: prefs.likesComments,
                          onChanged: notifier.setLikesComments,
                        ),
                      ],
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

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(subtitle, style: textTheme.bodySmall),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: colors.primary,
            onChanged: (next) {
              HapticFeedback.selectionClick();
              onChanged(next);
            },
          ),
        ],
      ),
    );
  }
}
