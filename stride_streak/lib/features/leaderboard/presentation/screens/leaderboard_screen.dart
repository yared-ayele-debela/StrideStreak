import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../cheers/presentation/providers/cheers_controller.dart';
import '../../domain/leaderboard_models.dart';
import '../providers/leaderboard_controller.dart';
import '../widgets/leaderboard_row_card.dart';
import '../widgets/league_header_card.dart';
import '../widgets/league_result_dialog.dart';

/// Full Leaderboard tab with League / Friends / Global tabs, tier badges,
/// promotion/demotion dividers, pinned "My Row", shuffle rank animation,
/// empty state, skeletons, and end-of-week result dialogs.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _showPinnedMyRow = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updatePinnedVisibility);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_updatePinnedVisibility)
      ..dispose();
    super.dispose();
  }

  void _updatePinnedVisibility() {
    if (!_scrollController.hasClients) return;
    final state = ref.read(leaderboardControllerProvider);
    final myEntry = state.myActiveEntry;
    if (myEntry == null) return;

    // Estimate my row's Y offset in the list to decide whether to pin at bottom.
    final headerHeight = state.activeTab == LeaderboardTab.league ? 204.0 : 0.0;
    const rowExtent = 78.0;
    final myTop = headerHeight + (myEntry.rank - 1) * rowExtent;
    final myBottom = myTop + rowExtent;

    final viewportTop = _scrollController.offset;
    final viewportBottom =
        viewportTop + _scrollController.position.viewportDimension;
    final isVisible = myBottom > viewportTop && myTop < viewportBottom - 24;
    final shouldPin = !isVisible;
    if (shouldPin != _showPinnedMyRow) {
      setState(() => _showPinnedMyRow = shouldPin);
    }
  }

  void _openDebugSheet(LeaderboardState state) {
    HapticFeedback.mediumImpact();
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final notifier = ref.read(leaderboardControllerProvider.notifier);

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
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Leaderboard Debug',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Shuffle Steps & Re-sort',
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color: colors.onBrand,
                    size: AppSizes.iconSm,
                  ),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    notifier.shuffleStepsAndResort();
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'End-of-week result dialogs',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    ActionChip(
                      label: const Text('Promoted'),
                      avatar: Icon(
                        Icons.arrow_upward_rounded,
                        size: 16,
                        color: colors.primary,
                      ),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        showLeagueResultDialog(
                          context,
                          outcome: LeagueOutcome.promoted,
                          currentTier: state.currentTier,
                        );
                      },
                    ),
                    ActionChip(
                      label: const Text('Stayed'),
                      avatar: Icon(
                        Icons.horizontal_rule_rounded,
                        size: 16,
                        color: colors.skyBlue,
                      ),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        showLeagueResultDialog(
                          context,
                          outcome: LeagueOutcome.stayed,
                          currentTier: state.currentTier,
                        );
                      },
                    ),
                    ActionChip(
                      label: const Text('Demoted'),
                      avatar: Icon(
                        Icons.arrow_downward_rounded,
                        size: 16,
                        color: colors.error,
                      ),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        showLeagueResultDialog(
                          context,
                          outcome: LeagueOutcome.demoted,
                          currentTier: state.currentTier,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Preview UI states',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: LeaderboardViewMode.values.map((mode) {
                    return ChoiceChip(
                      label: Text(mode.name.toUpperCase()),
                      selected: state.viewMode == mode,
                      onSelected: (_) {
                        Navigator.of(sheetContext).pop();
                        notifier.setViewMode(mode);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(leaderboardControllerProvider);
    final entries = state.activeEntries;
    final myEntry = state.myActiveEntry;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaderboard'),
        actions: [
          IconButton(
            tooltip: 'Shuffle ranks',
            onPressed: () {
              HapticFeedback.mediumImpact();
              ref
                  .read(leaderboardControllerProvider.notifier)
                  .shuffleStepsAndResort();
            },
            icon: Icon(Icons.shuffle_rounded, color: colors.primary),
          ),
          IconButton(
            tooltip: 'Leaderboard debug options',
            onPressed: () => _openDebugSheet(state),
            icon: Icon(Icons.tune_rounded, color: colors.textMuted),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: SegmentedButton<LeaderboardTab>(
                    segments: const [
                      ButtonSegment(
                        value: LeaderboardTab.league,
                        label: Text('League'),
                      ),
                      ButtonSegment(
                        value: LeaderboardTab.friends,
                        label: Text('Friends'),
                      ),
                      ButtonSegment(
                        value: LeaderboardTab.global,
                        label: Text('Global'),
                      ),
                    ],
                    selected: {state.activeTab},
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(leaderboardControllerProvider.notifier)
                          .selectTab(sel.first);
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(0);
                      }
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _updatePinnedVisibility(),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      _buildContent(
                        context: context,
                        state: state,
                        entries: entries,
                        colors: colors,
                        textTheme: textTheme,
                      ),
                      if (state.viewMode == LeaderboardViewMode.normal &&
                          myEntry != null &&
                          _showPinnedMyRow &&
                          state.activeTab != LeaderboardTab.friends)
                        Positioned(
                          left: AppSpacing.md,
                          right: AppSpacing.md,
                          bottom: AppSpacing.sm,
                          child: LeaderboardRowCard(
                            entry: myEntry,
                            elevated: true,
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
    );
  }

  Widget _buildContent({
    required BuildContext context,
    required LeaderboardState state,
    required List<LeaderboardEntry> entries,
    required AppColorsExtension colors,
    required TextTheme textTheme,
  }) {
    if (state.viewMode == LeaderboardViewMode.loading) {
      return ListView.separated(
        padding: AppSpacing.screenPadding,
        itemCount: 8,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
        itemBuilder: (_, _) => Container(
          height: 66,
          decoration: BoxDecoration(
            color: colors.border,
            borderRadius: AppRadius.cardBorderRadius,
          ),
        )
            .animate(onPlay: (c) => c.repeat())
            .shimmer(duration: 1100.ms, color: colors.surface),
      );
    }

    if (state.viewMode == LeaderboardViewMode.empty) {
      return Center(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.emoji_events_outlined,
                    size: 56,
                    color: colors.streakOrange,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Join a league by walking 1,000 steps',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Take your first 1,000 steps this week to unlock weekly league matchups and promotions.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Preview Active League',
                    onPressed: () => ref
                        .read(leaderboardControllerProvider.notifier)
                        .setViewMode(LeaderboardViewMode.normal),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isLeague = state.activeTab == LeaderboardTab.league;
    final isFriends = state.activeTab == LeaderboardTab.friends;

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        96,
      ),
      itemCount: entries.length + (isLeague ? 1 : 0),
      itemBuilder: (context, rawIndex) {
        if (isLeague && rawIndex == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: LeagueHeaderCard(
              tier: state.currentTier,
              weekEndsAt: state.weekEndsAt,
            ),
          );
        }

        final index = isLeague ? rawIndex - 1 : rawIndex;
        final entry = entries[index];
        final heroTag = 'leaderboard-avatar-${state.activeTab.name}-${entry.id}';

        return _LeaderboardEntryTile(
          key: ValueKey('lb_row_${state.activeTab.name}_${entry.id}'),
          entry: entry,
          index: index,
          totalEntries: entries.length,
          isLeague: isLeague,
          isFriends: isFriends,
          shuffleGeneration: state.shuffleGeneration,
          heroTag: heroTag,
          colors: colors,
        );
      },
    );
  }
}

/// Isolated row widget that watches ONLY this entry's cheer reaction via
/// Riverpod `select()`, preventing a cheer tap from rebuilding all 30 rows.
class _LeaderboardEntryTile extends ConsumerWidget {
  const _LeaderboardEntryTile({
    super.key,
    required this.entry,
    required this.index,
    required this.totalEntries,
    required this.isLeague,
    required this.isFriends,
    required this.shuffleGeneration,
    required this.heroTag,
    required this.colors,
  });

  final LeaderboardEntry entry;
  final int index;
  final int totalEntries;
  final bool isLeague;
  final bool isFriends;
  final int shuffleGeneration;
  final String heroTag;
  final AppColorsExtension colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cheeredReaction = isFriends
        ? ref.watch(
            cheersControllerProvider.select(
              (c) => c.reactionFor('lb_${entry.id}'),
            ),
          )
        : null;

    final startOffsetY = shuffleGeneration == 0
        ? 0.0
        : (entry.rankDelta.clamp(-6, 6)) * 42.0;

    final rowWidget = TweenAnimationBuilder<double>(
      key: ValueKey('${entry.id}_gen_$shuffleGeneration'),
      tween: Tween<double>(begin: startOffsetY, end: 0),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
      builder: (context, offsetY, child) {
        return Transform.translate(offset: Offset(0, offsetY), child: child);
      },
      child: LeaderboardRowCard(
        entry: entry,
        heroTag: heroTag,
        showCheerButton: isFriends,
        cheeredReaction: cheeredReaction,
        onCheer: (reaction) {
          ref
              .read(cheersControllerProvider.notifier)
              .sendCheer('lb_${entry.id}', reaction: reaction);
        },
        onTap: entry.isMe
            ? null
            : () => context.push(
                AppRoutes.userProfilePath(
                  entry.id,
                  heroTag: heroTag,
                  displayName: entry.username,
                  streak: entry.streakDays,
                ),
              ),
      ),
    );

    final staggered = shuffleGeneration == 0
        ? rowWidget
              .animate(delay: ((index % 8) * 35).ms)
              .fadeIn(duration: 240.ms)
              .slideY(begin: 0.06, end: 0)
        : rowWidget;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isLeague && entry.rank == totalEntries - 4)
          _ZoneDivider(
            label: 'DEMOTION ZONE',
            icon: Icons.arrow_downward_rounded,
            color: colors.error,
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: staggered,
        ),
        if (isLeague && entry.rank == 5)
          _ZoneDivider(
            label: 'PROMOTION ZONE • TOP 5 MOVE UP',
            icon: Icons.arrow_upward_rounded,
            color: colors.primary,
          ),
      ],
    );
  }
}

class _ZoneDivider extends StatelessWidget {
  const _ZoneDivider({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Divider(color: color, thickness: 2)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: Divider(color: color, thickness: 2)),
        ],
      ),
    );
  }
}
