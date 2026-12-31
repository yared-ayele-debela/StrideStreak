import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../providers/challenges_controller.dart';

/// Invite Received screen displaying inviter avatar, challenge details, and
/// Accept / Decline buttons.
class ChallengeInviteScreen extends ConsumerStatefulWidget {
  const ChallengeInviteScreen({
    super.key,
    required this.challengeId,
  });

  final String challengeId;

  @override
  ConsumerState<ChallengeInviteScreen> createState() =>
      _ChallengeInviteScreenState();
}

class _ChallengeInviteScreenState extends ConsumerState<ChallengeInviteScreen> {
  String? _resolvedId;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() async {
      if (!mounted) return;
      final loaded = await ref
          .read(challengesControllerProvider.notifier)
          .loadChallengeDetail(widget.challengeId);
      if (mounted && loaded != null) {
        setState(() => _resolvedId = loaded.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final challengeId = _resolvedId ?? widget.challengeId;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final challenge = ref
        .watch(challengesControllerProvider)
        .where((c) => c.id == challengeId)
        .firstOrNull;

    if (challenge == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Challenge Invite')),
        body: const Center(child: Text('Invite no longer available.')),
      );
    }

    final formattedTarget = NumberFormat.decimalPattern().format(
      challenge.targetSteps,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Challenge Invite')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: AvatarView(
                          size: 84,
                          username: challenge.inviterName ?? 'Friend',
                          heroTag: null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        '${challenge.inviterName ?? 'A friend'} invited you!',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.skyBlue,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        challenge.name,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _InviteStat(
                            icon: Icons.calendar_today_rounded,
                            label: '${challenge.durationDays} days',
                            color: colors.streakOrange,
                          ),
                          _InviteStat(
                            icon: Icons.directions_walk_rounded,
                            label: '$formattedTarget steps',
                            color: colors.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      PrimaryButton(
                        label: 'Accept Challenge',
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          ref
                              .read(challengesControllerProvider.notifier)
                              .acceptInvite(challenge.id);
                          context.pushReplacement(
                            AppRoutes.challengeDetailPath(challenge.id),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SecondaryButton(
                        label: 'Decline',
                        foregroundColor: colors.error,
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          ref
                              .read(challengesControllerProvider.notifier)
                              .declineInvite(challenge.id);
                          context.pop();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InviteStat extends StatelessWidget {
  const _InviteStat({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadius.fullBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
