import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../feed/domain/feed_models.dart';
import '../../domain/walk_models.dart';
import '../providers/walk_controller.dart';
import '../widgets/animated_route_map.dart';
import '../widgets/walk_stats_grid.dart';

/// Walk Summary screen showing the route drawing itself on OpenStreetMap, a
/// counting-up 5-stat grid (distance, time, pace, steps, calories), and
/// "Post to feed" and "Discard" actions.
class WalkSummaryScreen extends ConsumerStatefulWidget {
  const WalkSummaryScreen({super.key, this.walkId});

  /// When provided, displays a saved walk from [walkHistoryProvider] in
  /// read-only replay mode instead of the newly completed recording session.
  final String? walkId;

  @override
  ConsumerState<WalkSummaryScreen> createState() => _WalkSummaryScreenState();
}

class _WalkSummaryScreenState extends ConsumerState<WalkSummaryScreen> {
  late final TextEditingController _titleController;
  bool _initializedTitle = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  WalkSession? _resolveSession() {
    if (widget.walkId != null && widget.walkId!.isNotEmpty) {
      return ref.watch(walkHistoryProvider.notifier).findById(widget.walkId!) ??
          ref.watch(walkHistoryProvider).firstOrNull;
    }
    return ref.watch(walkRecorderProvider).completedSession ??
        ref.watch(walkHistoryProvider).firstOrNull;
  }

  Future<void> _postToFeed() async {
    HapticFeedback.heavyImpact();
    await ref
        .read(walkRecorderProvider.notifier)
        .saveCompletedWalk(
          postToFeed: true,
          customTitle: _titleController.text,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Walk saved & posted to your feed!'),
          duration: Duration(seconds: 2),
        ),
      );
    context.go(AppRoutes.feed);
  }

  Future<void> _discardWalk() async {
    HapticFeedback.mediumImpact();
    final colors = context.appColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colors.background,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.cardBorderRadius,
            side: BorderSide(
              color: colors.border,
              width: AppSizes.borderWidthThick,
            ),
          ),
          title: const Text('Discard this walk?'),
          content: const Text(
            'This route and its stats will not be saved to your walk history or feed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                'Discard',
                style: TextStyle(
                  color: colors.error,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    ref.read(walkRecorderProvider.notifier).discardWalk();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.startWalk);
    }
  }

  Future<void> _saveHistoryOnly() async {
    HapticFeedback.selectionClick();
    await ref
        .read(walkRecorderProvider.notifier)
        .saveCompletedWalk(
          postToFeed: false,
          customTitle: _titleController.text,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Walk saved to your history.'),
          duration: Duration(seconds: 2),
        ),
      );
    context.pushReplacement(AppRoutes.walkHistory);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final session = _resolveSession();
    final isHistoryView = widget.walkId != null && widget.walkId!.isNotEmpty;

    if (session == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Walk Summary')),
        body: Center(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('No walk data found.', style: textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Start a Walk',
                  onPressed: () => context.go(AppRoutes.startWalk),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_initializedTitle) {
      _titleController.text = session.title;
      _initializedTitle = true;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isHistoryView ? 'Walk Detail' : 'Walk Summary'),
        actions: [
          if (!isHistoryView)
            TextButton(
              onPressed: _saveHistoryOnly,
              child: Text(
                'Save only',
                style: textTheme.labelMedium?.copyWith(
                  color: colors.skyBlue,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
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
                  // Celebration / session header
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.emoji_events_rounded,
                          color: colors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isHistoryView ? session.title : 'Great walk!',
                              style: textTheme.headlineSmall,
                            ),
                            Text(
                              '${formatRelativeTime(session.endedAt)} • ${session.points.length} GPS pts'
                              '${session.isSimulated ? ' • Simulated' : ''}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.08, end: 0),
                  const SizedBox(height: AppSpacing.md),

                  // Animated self-drawing route map
                  AnimatedRouteMap(
                    points: session.latLngPoints,
                    height: 256,
                  ).animate(delay: 80.ms).fadeIn(duration: 320.ms),
                  const SizedBox(height: AppSpacing.md),

                  // Optional editable title when finishing a walk
                  if (!isHistoryView) ...[
                    AppTextField(
                      controller: _titleController,
                      label: 'Walk name',
                      hint: 'Morning Stride',
                      prefixIcon: Icons.edit_location_alt_rounded,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Counting-up 5-stat grid (Distance, Time, Pace, Steps, Calories)
                  WalkStatsGrid(session: session)
                      .animate(delay: 140.ms)
                      .fadeIn(duration: 320.ms)
                      .slideY(begin: 0.06, end: 0),
                  const SizedBox(height: AppSpacing.lg),

                  // Primary action buttons
                  if (!isHistoryView) ...[
                    PrimaryButton(
                      label: 'Post to feed',
                      icon: Icon(
                        Icons.ios_share_rounded,
                        color: colors.onBrand,
                        size: AppSizes.iconSm,
                      ),
                      onPressed: _postToFeed,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SecondaryButton(
                      label: 'Discard',
                      uppercase: false,
                      foregroundColor: colors.error,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: colors.error,
                        size: AppSizes.iconSm,
                      ),
                      onPressed: _discardWalk,
                    ),
                  ] else ...[
                    PrimaryButton(
                      label: 'Back to History',
                      onPressed: () => context.pop(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
