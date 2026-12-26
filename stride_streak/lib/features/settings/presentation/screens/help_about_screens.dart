import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../providers/settings_controller.dart';

/// Help & Support screen with common FAQs and a mock support contact action.
class HelpSettingsScreen extends StatelessWidget {
  const HelpSettingsScreen({super.key});

  static const _faqs = [
    (
      'How do streaks and freezes work?',
      'Hit your daily step goal before midnight to grow your streak. If you miss a day, an available Streak Freeze automatically protects your flame.',
    ),
    (
      'Why does GPS drop noisy points during walks?',
      'To keep your route line clean, StrideStreak automatically discards GPS readings with horizontal accuracy worse than 30 meters.',
    ),
    (
      'How do weekly leagues work?',
      'Walkers are grouped into weekly leagues. Finish in the top 5 before Sunday midnight to promote to the next tier.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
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
                  Text('Frequently asked questions', style: textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < _faqs.length; i++) ...[
                          if (i > 0) const Divider(),
                          ExpansionTile(
                            shape: const Border(),
                            collapsedShape: const Border(),
                            title: Text(
                              _faqs[i].$1,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            children: [
                              Text(_faqs[i].$2, style: textTheme.bodyMedium),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Contact Support',
                    backgroundColor: colors.skyBlue,
                    lipColor: colors.skyBlueLip,
                    icon: Icon(
                      Icons.mail_outline_rounded,
                      color: colors.onBrand,
                      size: AppSizes.iconSm,
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Support ticket composer ready: support@stridestreak.app',
                            ),
                          ),
                        );
                    },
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

/// About screen displaying StrideStreak branding, version info, and legal rows.
class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('About StrideStreak')),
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
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          const FlameVector(size: 72),
                          const SizedBox(height: AppSpacing.md),
                          Text('StrideStreak', style: textTheme.headlineMedium),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Version ${settings.appVersion} (Build ${settings.buildNumber})',
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Keep your daily walking flame alive with friends, streaks, leagues, and GPS routes.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.description_outlined,
                            color: colors.skyBlue,
                          ),
                          title: const Text('Terms of Service'),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textMuted,
                          ),
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Terms of Service (preview)'),
                              ),
                            );
                          },
                        ),
                        const Divider(indent: 56),
                        ListTile(
                          leading: Icon(
                            Icons.privacy_tip_outlined,
                            color: colors.primary,
                          ),
                          title: const Text('Privacy Policy'),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textMuted,
                          ),
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Privacy Policy (preview)'),
                              ),
                            );
                          },
                        ),
                        const Divider(indent: 56),
                        ListTile(
                          leading: Icon(
                            Icons.code_rounded,
                            color: colors.streakOrange,
                          ),
                          title: const Text('Open-source licenses'),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textMuted,
                          ),
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: 'StrideStreak',
                            applicationVersion: settings.appVersion,
                          ),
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
