import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../../profile_setup/presentation/profile_setup_controller.dart';
import '../../steps/presentation/sync_status_provider.dart';
import 'home_controller.dart';
import 'widgets/home_cards.dart';
import 'widgets/step_progress_ring.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static final NumberFormat _formatter = NumberFormat.decimalPattern();

  late final ConfettiController _confettiController;
  HomeViewState? _lastState;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _openDebugSwitcher(HomeViewState currentState) {
    HapticFeedback.mediumImpact();
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.card),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: AppSizes.avatarSm,
                    height: AppSpacing.xxs,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: AppRadius.fullBorderRadius,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Debug Home State',
                  style: textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Switch UI states or preview Streak Detail and Celebration screens.',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: HomeViewState.values.map((stateOption) {
                    final selected = stateOption == currentState;
                    return ChoiceChip(
                      label: Text(_stateLabel(stateOption)),
                      selected: selected,
                      selectedColor: colors.primary.withValues(alpha: 0.18),
                      side: BorderSide(
                        color: selected ? colors.primary : colors.border,
                        width: AppSizes.borderWidth,
                      ),
                      labelStyle: textTheme.labelMedium?.copyWith(
                        color: selected ? colors.primary : colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        Navigator.of(sheetContext).pop();
                        ref
                            .read(homeControllerProvider.notifier)
                            .setViewState(stateOption);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Streak Detail',
                        uppercase: false,
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          context.push(AppRoutes.streakDetail);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Celebration',
                        backgroundColor: colors.streakOrange,
                        lipColor: colors.streakOrangeLip,
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          ref
                              .read(homeControllerProvider.notifier)
                              .setViewState(HomeViewState.goalReached);
                          context.push(AppRoutes.celebration);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _stateLabel(HomeViewState state) {
    switch (state) {
      case HomeViewState.notStarted:
        return 'Not started';
      case HomeViewState.inProgress:
        return 'In progress';
      case HomeViewState.goalReached:
        return 'Goal reached';
      case HomeViewState.streakAtRisk:
        return 'Streak at risk';
      case HomeViewState.loading:
        return 'Loading';
      case HomeViewState.error:
        return 'Error';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final (profileUsername, profileAvatarBytes) = ref.watch(
      profileSetupProvider.select((p) => (p.username, p.avatarBytes)),
    );
    final data = ref.watch(homeControllerProvider);
    final syncStatus = ref.watch(syncStatusProvider);

    // Trigger confetti burst and haptic feedback whenever we transition into
    // goalReached.
    if (data.viewState == HomeViewState.goalReached &&
        _lastState != HomeViewState.goalReached) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        _confettiController.play();
      });
    }
    _lastState = data.viewState;

    final displayName = profileUsername.isEmpty
        ? MockData.defaultUsername
        : profileUsername;

    final isAtRisk = data.viewState == HomeViewState.streakAtRisk;
    final isGoalReached = data.viewState == HomeViewState.goalReached;
    final ringAccent = isAtRisk ? colors.streakOrange : colors.primary;

    final String ringStatusLabel;
    if (data.viewState == HomeViewState.notStarted) {
      ringStatusLabel = '${_formatter.format(data.goal)} steps to go';
    } else if (isGoalReached) {
      ringStatusLabel = 'Goal reached!';
    } else {
      ringStatusLabel = '${_formatter.format(data.remainingSteps)} steps to go';
    }

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: RefreshIndicator(
              onRefresh: () =>
                  ref.read(homeControllerProvider.notifier).pullToRefresh(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.maxContentWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HomeHeader(
                        greeting: _greetingText(),
                        displayName: displayName,
                        avatarBytes: profileAvatarBytes,
                        streakCount: data.currentStreak,
                        onOpenStreakDetail: () {
                          HapticFeedback.lightImpact();
                          context.push(AppRoutes.streakDetail);
                        },
                        onOpenDebugSwitcher: () =>
                            _openDebugSwitcher(data.viewState),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (data.viewState == HomeViewState.loading)
                        const HomeSkeletonView()
                      else if (data.viewState == HomeViewState.error)
                        HomeErrorCard(
                          message:
                              data.errorMessage ?? 'Something went wrong.',
                          onRetry: () =>
                              ref.read(homeControllerProvider.notifier).retry(),
                        )
                      else ...[
                        if (syncStatus.heldBannerMessage != null) ...[
                          _SyncInfoBanner(
                            icon: Icons.hourglass_top_rounded,
                            accent: colors.skyBlue,
                            message: syncStatus.heldBannerMessage!,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        if (syncStatus.timezoneMismatchMessage != null) ...[
                          _SyncInfoBanner(
                            icon: Icons.public_rounded,
                            accent: colors.textMuted,
                            message: syncStatus.timezoneMismatchMessage!,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        if (isAtRisk) ...[
                          StreakAtRiskBanner(
                            remainingSteps: data.remainingSteps,
                            streakDays: data.currentStreak,
                            onTap: () => context.push(AppRoutes.streakDetail),
                          )
                              .animate()
                              .fadeIn(duration: 280.ms)
                              .slideY(
                                begin: 0.08,
                                end: 0,
                                curve: Curves.easeOutCubic,
                              ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        _HeroProgressCard(
                          steps: data.steps,
                          goal: data.goal,
                          accentColor: ringAccent,
                          statusLabel: ringStatusLabel,
                          isGoalReached: isGoalReached,
                          streakDays: data.currentStreak,
                          onOpenCelebration: () =>
                              context.push(AppRoutes.celebration),
                        )
                            .animate()
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.md),
                        // Quick GPS Walk CTA & History shortcut
                        _HomeWalkActionsRow(
                          onStartWalk: () => context.push(AppRoutes.startWalk),
                          onOpenHistory: () =>
                              context.push(AppRoutes.walkHistory),
                        )
                            .animate(delay: 60.ms)
                            .fadeIn(duration: 300.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.md),
                        HomeStatTilesRow(
                          distanceKm: data.distanceKm,
                          calories: data.calories,
                          activeMinutes: data.activeMinutes,
                        )
                            .animate(delay: 80.ms)
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.md),
                        WeeklyCalendarStripCard(
                          weekDays: data.weekDays,
                          isAtRisk: isAtRisk,
                          onViewDetails: () =>
                              context.push(AppRoutes.streakDetail),
                        )
                            .animate(delay: 140.ms)
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.md),
                        StreakFreezeCard(
                          available: data.freezesAvailable,
                          maxFreezes: data.maxFreezes,
                          onTap: () => context.push(AppRoutes.streakDetail),
                        )
                            .animate(delay: 200.ms)
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.md),
                        TodayChallengeCard(challenge: data.todayChallenge)
                            .animate(delay: 260.ms)
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.lg),
                        FriendsWalkingNowRow(friends: data.friendsWalkingNow)
                            .animate(delay: 320.ms)
                            .fadeIn(duration: 320.ms)
                            .slideY(
                              begin: 0.06,
                              end: 0,
                              curve: Curves.easeOutCubic,
                            ),
                        const SizedBox(height: AppSpacing.md),
                        Center(
                          child: Text(
                            syncStatus.lastSyncedAt != null ||
                                    syncStatus.status != SyncVisualState.idle
                                ? syncStatus.labelAt(DateTime.now().toUtc())
                                : 'Long-press header for debug states',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: RepaintBoundary(
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: pi / 2,
                blastDirectionality: BlastDirectionality.explosive,
                emissionFrequency: 0.06,
                numberOfParticles: 22,
                maxBlastForce: 26,
                minBlastForce: 10,
                gravity: 0.2,
                colors: [
                  colors.primary,
                  colors.streakOrange,
                  colors.skyBlue,
                  colors.gold,
                  colors.error,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.displayName,
    required this.avatarBytes,
    required this.streakCount,
    required this.onOpenStreakDetail,
    required this.onOpenDebugSwitcher,
  });

  final String greeting;
  final String displayName;
  final Uint8List? avatarBytes;
  final int streakCount;
  final VoidCallback onOpenStreakDetail;
  final VoidCallback onOpenDebugSwitcher;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: onOpenDebugSwitcher,
      child: Row(
        children: [
          AvatarView(
            size: AppSizes.avatarSm,
            imageBytes: avatarBytes,
            username: displayName,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headlineSmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Switch debug state',
            onPressed: onOpenDebugSwitcher,
            icon: Icon(
              Icons.tune_rounded,
              size: AppSizes.iconSm,
              color: colors.textMuted,
            ),
          ),
          Semantics(
            button: true,
            label: '$streakCount day streak. Open streak details',
            child: InkWell(
              onTap: onOpenStreakDetail,
              borderRadius: AppRadius.fullBorderRadius,
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.minTapTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: colors.streakOrange.withValues(alpha: 0.14),
                  borderRadius: AppRadius.fullBorderRadius,
                  border: Border.all(
                    color: colors.streakOrange.withValues(alpha: 0.4),
                    width: AppSizes.borderWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(
                      child: Hero(
                        tag: kStreakFlameHeroTag,
                        child: Material(
                          type: MaterialType.transparency,
                          child: const FlameVector(size: AppSizes.flameHeader)
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .scale(
                                begin: const Offset(0.94, 0.94),
                                end: const Offset(1.06, 1.08),
                                duration: 900.ms,
                                curve: Curves.easeInOut,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      '$streakCount',
                      style: textTheme.headlineSmall?.copyWith(
                        color: colors.streakOrange,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeWalkActionsRow extends StatelessWidget {
  const _HomeWalkActionsRow({
    required this.onStartWalk,
    required this.onOpenHistory,
  });

  final VoidCallback onStartWalk;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PrimaryButton(
            label: 'Start a Walk',
            height: 48,
            icon: Icon(
              Icons.directions_walk_rounded,
              color: colors.onBrand,
              size: AppSizes.iconSm,
            ),
            onPressed: onStartWalk,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          flex: 2,
          child: SecondaryButton(
            label: 'History',
            uppercase: false,
            height: 48,
            icon: Icon(
              Icons.history_rounded,
              color: colors.skyBlue,
              size: AppSizes.iconSm,
            ),
            onPressed: onOpenHistory,
          ),
        ),
      ],
    );
  }
}

class _HeroProgressCard extends StatelessWidget {
  const _HeroProgressCard({
    required this.steps,
    required this.goal,
    required this.accentColor,
    required this.statusLabel,
    required this.isGoalReached,
    required this.streakDays,
    required this.onOpenCelebration,
  });

  final int steps;
  final int goal;
  final Color accentColor;
  final String statusLabel;
  final bool isGoalReached;
  final int streakDays;
  final VoidCallback onOpenCelebration;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            StepProgressRing(
              steps: steps,
              goal: goal,
              accentColor: accentColor,
              statusLabel: statusLabel,
              celebrateBounce: isGoalReached,
            ),
            if (isGoalReached) ...[
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'Celebrate Day $streakDays!',
                backgroundColor: colors.streakOrange,
                lipColor: colors.streakOrangeLip,
                icon: Icon(
                  Icons.celebration_rounded,
                  color: colors.onBrand,
                  size: AppSizes.iconSm,
                ),
                onPressed: onOpenCelebration,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SyncInfoBanner extends StatelessWidget {
  const _SyncInfoBanner({
    required this.icon,
    required this.accent,
    required this.message,
  });

  final IconData icon;
  final Color accent;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: AppRadius.cardBorderRadius,
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
          width: AppSizes.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
