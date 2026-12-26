import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/walk_models.dart';
import '../providers/walk_controller.dart';
import '../widgets/walk_map_view.dart';

/// Full-screen live walk recording view with a Stride Green polyline route,
/// GPS accuracy / simulator controls, paused banner, live stats bottom panel,
/// and Pause / Stop controls with stop confirmation.
class WalkRecordingScreen extends ConsumerStatefulWidget {
  const WalkRecordingScreen({super.key});

  @override
  ConsumerState<WalkRecordingScreen> createState() =>
      _WalkRecordingScreenState();
}

class _WalkRecordingScreenState extends ConsumerState<WalkRecordingScreen> {
  final MapController _mapController = MapController();
  bool _followUser = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final state = ref.read(walkRecorderProvider);
      if (state.status == WalkStatus.idle) {
        ref.read(walkRecorderProvider.notifier).startWalk();
      }
    });
  }

  Future<void> _confirmStop() async {
    HapticFeedback.mediumImpact();
    final recorder = ref.read(walkRecorderProvider);
    final wasRecording = recorder.isRecording;
    if (wasRecording) {
      ref.read(walkRecorderProvider.notifier).pauseWalk();
    }

    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final action = await showDialog<String>(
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
          title: Text('End this walk?', style: textTheme.headlineSmall),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You\'ve covered ${recorder.distanceKm.toStringAsFixed(2)} km in ${recorder.formattedDuration}. Finish now to view your summary and route replay.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadius.inputBorderRadius,
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MiniDialogStat(
                      label: 'Distance',
                      value: '${recorder.distanceKm.toStringAsFixed(2)} km',
                    ),
                    _MiniDialogStat(
                      label: 'Time',
                      value: recorder.formattedDuration,
                    ),
                    _MiniDialogStat(
                      label: 'Pace',
                      value: recorder.formattedPace,
                    ),
                  ],
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Keep walking',
                    uppercase: false,
                    height: 46,
                    onPressed: () => Navigator.of(dialogContext).pop('keep'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: PrimaryButton(
                    label: 'Finish',
                    height: 46,
                    backgroundColor: colors.error,
                    lipColor: colors.errorLip,
                    onPressed: () => Navigator.of(dialogContext).pop('finish'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (action == 'finish') {
      ref.read(walkRecorderProvider.notifier).finishWalk();
      context.pushReplacement(AppRoutes.walkSummary);
    } else if (wasRecording) {
      ref.read(walkRecorderProvider.notifier).resumeWalk();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final recorder = ref.watch(walkRecorderProvider);

    // Smoothly keep the map centered on the latest accepted GPS coordinate.
    ref.listen<WalkRecorderState>(walkRecorderProvider, (previous, next) {
      if (!_followUser) return;
      if (previous?.currentLocation != next.currentLocation) {
        try {
          _mapController.move(
            next.currentLocation,
            _mapController.camera.zoom,
          );
        } catch (_) {
          // Ignore before map controller has attached.
        }
      }
    });

    final accuracyText = recorder.lastAccuracyMeters != null
        ? '±${recorder.lastAccuracyMeters!.round()}m'
        : 'Searching';
    final accuracyGood =
        recorder.lastAccuracyMeters != null &&
        isWalkAccuracyAcceptable(recorder.lastAccuracyMeters!);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmStop();
        }
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Full-screen OpenStreetMap with green polyline route
            Listener(
              onPointerDown: (_) {
                if (_followUser) setState(() => _followUser = false);
              },
              child: WalkMapView(
                center: recorder.currentLocation,
                zoom: 16.5,
                routePoints: recorder.latLngPoints,
                mapController: _mapController,
                showCurrentDot: true,
              ),
            ),

            // Top floating HUD: status pill, GPS accuracy, debug simulator toggle
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        // Recording / Paused pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: colors.background.withValues(alpha: 0.94),
                            borderRadius: AppRadius.fullBorderRadius,
                            border: Border.all(
                              color: recorder.isPaused
                                  ? colors.streakOrange
                                  : colors.primary,
                              width: AppSizes.borderWidthThick,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: recorder.isPaused
                                      ? colors.streakOrange
                                      : colors.primary,
                                  shape: BoxShape.circle,
                                ),
                              )
                                  .animate(
                                    target: recorder.isPaused ? 0 : 1,
                                    onPlay: (c) => c.repeat(reverse: true),
                                  )
                                  .fade(begin: 0.35, end: 1.0, duration: 700.ms),
                              const SizedBox(width: 6),
                              Text(
                                recorder.isPaused ? 'PAUSED' : 'RECORDING',
                                style: textTheme.labelMedium?.copyWith(
                                  color: recorder.isPaused
                                      ? colors.streakOrange
                                      : colors.primary,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        // Accuracy / filter chip
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: colors.background.withValues(alpha: 0.94),
                            borderRadius: AppRadius.fullBorderRadius,
                            border: Border.all(
                              color: colors.border,
                              width: AppSizes.borderWidth,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                accuracyGood
                                    ? Icons.gps_fixed_rounded
                                    : Icons.gps_not_fixed_rounded,
                                size: 14,
                                color: accuracyGood
                                    ? colors.primary
                                    : colors.streakOrange,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                accuracyText,
                                style: textTheme.labelMedium?.copyWith(
                                  fontSize: 12,
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        // Debug simulator toggle
                        Material(
                          color: colors.background.withValues(alpha: 0.94),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.fullBorderRadius,
                            side: BorderSide(
                              color: recorder.useSimulator
                                  ? colors.skyBlue
                                  : colors.border,
                              width: AppSizes.borderWidth,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: AppRadius.fullBorderRadius,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(walkRecorderProvider.notifier)
                                  .setUseSimulator(!recorder.useSimulator);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.science_rounded,
                                    size: 16,
                                    color: recorder.useSimulator
                                        ? colors.skyBlue
                                        : colors.textMuted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    recorder.useSimulator ? 'Sim' : 'GPS',
                                    style: textTheme.labelMedium?.copyWith(
                                      fontSize: 12,
                                      color: recorder.useSimulator
                                          ? colors.skyBlue
                                          : colors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (recorder.droppedPointsCount > 0) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.background.withValues(alpha: 0.9),
                            borderRadius: AppRadius.fullBorderRadius,
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            'Filtered ${recorder.droppedPointsCount} noisy GPS ${recorder.droppedPointsCount == 1 ? 'point' : 'points'} (>30m)',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (recorder.isPaused) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: colors.streakOrange,
                          borderRadius: AppRadius.inputBorderRadius,
                          boxShadow: [
                            BoxShadow(
                              color: colors.streakOrange.withValues(
                                alpha: 0.35,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.pause_circle_filled_rounded,
                              color: colors.onBrand,
                              size: 20,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                'Walk paused — tap Resume to continue',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.onBrand,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 200.ms).slideY(
                        begin: -0.15,
                        end: 0,
                      ),
                    ],
                    if (recorder.errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: colors.error,
                          borderRadius: AppRadius.inputBorderRadius,
                        ),
                        child: Text(
                          recorder.errorMessage!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onBrand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Re-center floating button above bottom panel
            if (!_followUser)
              Positioned(
                right: AppSpacing.md,
                bottom: 236,
                child: FloatingActionButton.small(
                  heroTag: 'walk-recenter-fab',
                  backgroundColor: colors.background,
                  foregroundColor: colors.skyBlue,
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _followUser = true);
                    try {
                      _mapController.move(
                        recorder.currentLocation,
                        _mapController.camera.zoom,
                      );
                    } catch (_) {}
                  },
                  child: const Icon(Icons.my_location_rounded),
                ),
              ),

            // Bottom metrics & controls panel
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: colors.border,
                      width: AppSizes.borderWidthThick,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 20,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSizes.maxContentWidth,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.md,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Drag handle accent
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: colors.border,
                                borderRadius: AppRadius.fullBorderRadius,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            // Distance, Time, Pace row
                            Row(
                              children: [
                                Expanded(
                                  child: _LiveMetricColumn(
                                    label: 'DISTANCE',
                                    value: recorder.distanceKm
                                        .toStringAsFixed(2),
                                    unit: 'km',
                                    accent: colors.primary,
                                  ),
                                ),
                                Container(
                                  width: 1.5,
                                  height: 44,
                                  color: colors.border,
                                ),
                                Expanded(
                                  child: _LiveMetricColumn(
                                    label: 'TIME',
                                    value: recorder.formattedDuration,
                                    accent: colors.skyBlue,
                                  ),
                                ),
                                Container(
                                  width: 1.5,
                                  height: 44,
                                  color: colors.border,
                                ),
                                Expanded(
                                  child: _LiveMetricColumn(
                                    label: 'PACE',
                                    value: recorder.formattedPace,
                                    unit: '/km',
                                    accent: colors.streakOrange,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            // Pause/Resume and Stop buttons
                            Row(
                              children: [
                                Expanded(
                                  child: PrimaryButton(
                                    label: recorder.isPaused
                                        ? 'Resume'
                                        : 'Pause',
                                    backgroundColor: recorder.isPaused
                                        ? colors.primary
                                        : colors.streakOrange,
                                    lipColor: recorder.isPaused
                                        ? colors.primaryLip
                                        : colors.streakOrangeLip,
                                    icon: Icon(
                                      recorder.isPaused
                                          ? Icons.play_arrow_rounded
                                          : Icons.pause_rounded,
                                      color: colors.onBrand,
                                      size: AppSizes.iconMd,
                                    ),
                                    onPressed: () {
                                      if (recorder.isPaused) {
                                        ref
                                            .read(walkRecorderProvider.notifier)
                                            .resumeWalk();
                                      } else {
                                        ref
                                            .read(walkRecorderProvider.notifier)
                                            .pauseWalk();
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: PrimaryButton(
                                    label: 'Stop',
                                    backgroundColor: colors.error,
                                    lipColor: colors.errorLip,
                                    icon: Icon(
                                      Icons.stop_rounded,
                                      color: colors.onBrand,
                                      size: AppSizes.iconMd,
                                    ),
                                    onPressed: _confirmStop,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveMetricColumn extends StatelessWidget {
  const _LiveMetricColumn({
    required this.label,
    required this.value,
    required this.accent,
    this.unit,
  });

  final String label;
  final String value;
  final Color accent;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.appColors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: textTheme.labelMedium?.copyWith(
            fontSize: 11,
            color: colors.textMuted,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 2),
                Text(
                  unit!,
                  style: textTheme.bodySmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniDialogStat extends StatelessWidget {
  const _MiniDialogStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
