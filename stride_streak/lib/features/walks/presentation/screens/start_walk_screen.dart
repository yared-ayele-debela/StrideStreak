import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../domain/walk_models.dart';
import '../providers/walk_controller.dart';
import '../widgets/walk_map_view.dart';

/// Start Walk screen with an OpenStreetMap preview, debug fake-route simulator
/// toggle, a big pulsing Start button, and a walking/GPS tips line.
class StartWalkScreen extends ConsumerStatefulWidget {
  const StartWalkScreen({super.key});

  @override
  ConsumerState<StartWalkScreen> createState() => _StartWalkScreenState();
}

class _StartWalkScreenState extends ConsumerState<StartWalkScreen> {
  static const List<String> _tips = [
    'Keep your phone in an outer pocket for the sharpest GPS accuracy (<30 m).',
    'Walk outdoors with a clear sky view for a crisp green route polyline.',
    'Toggle Desk Simulator above to test route recording right at your desk.',
  ];

  final MapController _mapController = MapController();
  int _tipIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      await ref
          .read(walkRecorderProvider.notifier)
          .refreshPermissionAndLocation();
    });
  }

  Future<void> _onStartPressed() async {
    HapticFeedback.heavyImpact();
    final recorder = ref.read(walkRecorderProvider);

    if (recorder.useSimulator) {
      await ref.read(walkRecorderProvider.notifier).startWalk();
      if (!mounted) return;
      context.push(AppRoutes.walkRecording);
      return;
    }

    var status = recorder.permissionStatus;
    if (status == WalkPermissionStatus.unknown) {
      status = await ref
          .read(walkRecorderProvider.notifier)
          .refreshPermissionAndLocation();
    }

    if (!mounted) return;

    if (status != WalkPermissionStatus.granted) {
      final proceed = await context.push<bool>(AppRoutes.walkPermission);
      if (proceed != true || !mounted) return;
    }

    await ref.read(walkRecorderProvider.notifier).startWalk();
    if (!mounted) return;
    context.push(AppRoutes.walkRecording);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final recorder = ref.watch(walkRecorderProvider);
    final historyCount = ref.watch(
      walkHistoryProvider.select((list) => list.length),
    );

    final isGpsReady = recorder.permissionStatus == WalkPermissionStatus.granted;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Start a Walk'),
        actions: [
          IconButton(
            tooltip: 'Walk history ($historyCount)',
            onPressed: () {
              HapticFeedback.selectionClick();
              context.push(AppRoutes.walkHistory);
            },
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Map preview container (OpenStreetMap via flutter_map)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: AppRadius.cardBorderRadius,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: colors.border,
                            width: AppSizes.borderWidthThick,
                          ),
                          borderRadius: AppRadius.cardBorderRadius,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            WalkMapView(
                              center: recorder.currentLocation,
                              zoom: 16.0,
                              mapController: _mapController,
                              showCurrentDot: true,
                            ),
                            // Top status + debug simulator chip row
                            Positioned(
                              left: AppSpacing.sm,
                              right: AppSpacing.sm,
                              top: AppSpacing.sm,
                              child: Row(
                                children: [
                                  Flexible(
                                    child: _StatusPill(
                                      icon: recorder.useSimulator
                                          ? Icons.science_rounded
                                          : (isGpsReady
                                                ? Icons.gps_fixed_rounded
                                                : Icons.gps_not_fixed_rounded),
                                      accent: recorder.useSimulator
                                          ? colors.skyBlue
                                          : (isGpsReady
                                                ? colors.primary
                                                : colors.streakOrange),
                                      label: recorder.useSimulator
                                          ? 'Simulator'
                                          : (isGpsReady
                                                ? 'GPS Ready'
                                                : 'GPS Needed'),
                                      onTap: recorder.useSimulator || isGpsReady
                                          ? null
                                          : () => context.push(
                                              AppRoutes.walkPermission,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  // Debug toggle for fake route simulator
                                  Material(
                                    color: colors.background.withValues(
                                      alpha: 0.94,
                                    ),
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
                                            .setUseSimulator(
                                              !recorder.useSimulator,
                                            );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.sm,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.bug_report_rounded,
                                              size: 16,
                                              color: recorder.useSimulator
                                                  ? colors.skyBlue
                                                  : colors.textMuted,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              recorder.useSimulator
                                                  ? 'Sim ON'
                                                  : 'Sim OFF',
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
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
                            ),
                            // Quick history pill at bottom-left of map
                            Positioned(
                              left: AppSpacing.sm,
                              bottom: AppSpacing.sm,
                              child: Material(
                                color: colors.background.withValues(
                                  alpha: 0.92,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.fullBorderRadius,
                                  side: BorderSide(color: colors.border),
                                ),
                                child: InkWell(
                                  borderRadius: AppRadius.fullBorderRadius,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    context.push(AppRoutes.walkHistory);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.route_rounded,
                                          size: 16,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '$historyCount past walks',
                                          style: textTheme.labelMedium?.copyWith(
                                            fontSize: 12,
                                            color: colors.textPrimary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Big pulsing Start button
                  Center(
                    child: _PulsingStartButton(onPressed: _onStartPressed),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Tips line
                  InkWell(
                    borderRadius: AppRadius.inputBorderRadius,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _tipIndex = (_tipIndex + 1) % _tips.length);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: AppRadius.inputBorderRadius,
                        border: Border.all(
                          color: colors.border,
                          width: AppSizes.borderWidth,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.tips_and_updates_rounded,
                            size: 18,
                            color: colors.streakOrange,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              _tips[_tipIndex],
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _PulsingStartButton extends StatefulWidget {
  const _PulsingStartButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_PulsingStartButton> createState() => _PulsingStartButtonState();
}

class _PulsingStartButtonState extends State<_PulsingStartButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: 'Start walk',
        child: SizedBox(
          width: 152,
          height: 152,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer pulsing halo
              Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primary.withValues(alpha: 0.2),
                ),
              )
                  .animate(onPlay: (c) => c.repeat())
                  .scale(
                    begin: const Offset(0.88, 0.88),
                    end: const Offset(1.16, 1.16),
                    duration: 1500.ms,
                    curve: Curves.easeOut,
                  )
                  .fadeOut(duration: 1500.ms, curve: Curves.easeOut),
              // Secondary subtle pulse
              Container(
                width: 122,
                height: 122,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primary.withValues(alpha: 0.16),
                ),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    begin: const Offset(0.96, 0.96),
                    end: const Offset(1.06, 1.06),
                    duration: 950.ms,
                    curve: Curves.easeInOut,
                  ),
              // Tactile 3D circular Start button
              GestureDetector(
                onTapDown: (_) {
                  setState(() => _pressed = true);
                  HapticFeedback.lightImpact();
                },
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                onTap: widget.onPressed,
                child: AnimatedScale(
                  scale: _pressed ? 0.94 : 1.0,
                  duration: const Duration(milliseconds: 90),
                  child: SizedBox(
                    width: 112,
                    height: 118,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 112,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryLip,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 80),
                          left: 0,
                          right: 0,
                          top: _pressed ? 6 : 0,
                          height: 112,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: colors.primary.withValues(alpha: 0.32),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.play_arrow_rounded,
                                  color: colors.onBrand,
                                  size: 38,
                                ),
                                Text(
                                  'START',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: colors.onBrand,
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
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
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.accent,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.background.withValues(alpha: 0.94),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.fullBorderRadius,
        side: BorderSide(color: colors.border, width: AppSizes.borderWidth),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorderRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 12,
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
