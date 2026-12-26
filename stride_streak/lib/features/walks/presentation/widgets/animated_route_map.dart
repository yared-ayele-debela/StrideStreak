import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/walk_models.dart';
import '../providers/walk_controller.dart';
import 'walk_map_view.dart';

/// Displays a completed walk's route on OpenStreetMap and animates the green
/// polyline drawing itself smoothly from start to finish.
class AnimatedRouteMap extends ConsumerStatefulWidget {
  const AnimatedRouteMap({
    super.key,
    required this.points,
    this.duration = const Duration(milliseconds: 1700),
    this.height = 260,
  });

  final List<LatLng> points;
  final Duration duration;
  final double height;

  @override
  ConsumerState<AnimatedRouteMap> createState() => _AnimatedRouteMapState();
}

class _AnimatedRouteMapState extends ConsumerState<AnimatedRouteMap>
    with SingleTickerProviderStateMixin {
  static const Distance _distance = Distance();

  late final AnimationController _controller;
  late List<double> _cumulativeMeters;
  late double _totalMeters;

  @override
  void initState() {
    super.initState();
    _rebuildDistances();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();
  }

  @override
  void didUpdateWidget(covariant AnimatedRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) {
      _rebuildDistances();
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _rebuildDistances() {
    final pts = widget.points;
    if (pts.isEmpty) {
      _cumulativeMeters = const [];
      _totalMeters = 0;
      return;
    }
    final cumulative = <double>[0.0];
    var total = 0.0;
    for (var i = 1; i < pts.length; i++) {
      final seg = _distance.as(LengthUnit.Meter, pts[i - 1], pts[i]);
      total += math.max(seg, 0.5);
      cumulative.add(total);
    }
    _cumulativeMeters = cumulative;
    _totalMeters = total;
  }

  List<LatLng> _slicedPoints(double progress) {
    final pts = widget.points;
    if (pts.length <= 1) return pts;
    if (progress <= 0) return [pts.first];
    if (progress >= 1 || _totalMeters <= 0) return pts;

    final targetDist = _totalMeters * progress;
    final result = <LatLng>[pts.first];

    for (var i = 1; i < pts.length; i++) {
      final prevDist = _cumulativeMeters[i - 1];
      final currDist = _cumulativeMeters[i];
      if (currDist <= targetDist) {
        result.add(pts[i]);
      } else {
        final span = currDist - prevDist;
        final frac = span > 0 ? ((targetDist - prevDist) / span).clamp(0.0, 1.0) : 0.0;
        final a = pts[i - 1];
        final b = pts[i];
        result.add(
          LatLng(
            a.latitude + (b.latitude - a.latitude) * frac,
            a.longitude + (b.longitude - a.longitude) * frac,
          ),
        );
        break;
      }
    }
    return result;
  }

  CameraFit? _computeFit() {
    if (widget.points.length < 2) return null;
    final bounds = LatLngBounds.fromPoints(widget.points);
    if ((bounds.north - bounds.south).abs() < 0.0001 &&
        (bounds.east - bounds.west).abs() < 0.0001) {
      return null;
    }
    return CameraFit.bounds(
      bounds: bounds,
      padding: const EdgeInsets.all(38),
      maxZoom: 17.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileFactory = ref.watch(walkMapTileProviderFactoryProvider);
    final center = widget.points.isNotEmpty
        ? widget.points.first
        : kDefaultWalkCenter;
    final fit = _computeFit();

    return ClipRRect(
      borderRadius: AppRadius.cardBorderRadius,
      child: Container(
        height: widget.height,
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
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final curved = Curves.easeInOutCubic.transform(
                  _controller.value,
                );
                final visibleRoute = _slicedPoints(curved);
                final isFinished = _controller.value >= 0.99;

                return FlutterMap(
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 16,
                    initialCameraFit: fit,
                    backgroundColor: isDark
                        ? AppColors.darkSurface
                        : const Color(0xFFEAF3E8),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: WalkMapView.osmTileUrl,
                      userAgentPackageName: WalkMapView.osmUserAgentPackage,
                      tileProvider: tileFactory?.call(),
                    ),
                    if (widget.points.length >= 2)
                      PolylineLayer(
                        polylines: [
                          // Faint ghost path previewing the full loop
                          Polyline(
                            points: widget.points,
                            strokeWidth: 4,
                            color: colors.primary.withValues(alpha: 0.18),
                          ),
                          // Animated self-drawing Stride Green route
                          if (visibleRoute.length >= 2)
                            Polyline(
                              points: visibleRoute,
                              strokeWidth: 6.0,
                              color: colors.primary,
                              borderStrokeWidth: 2.5,
                              borderColor: colors.onBrand.withValues(
                                alpha: 0.95,
                              ),
                            ),
                        ],
                      ),
                    if (visibleRoute.isNotEmpty)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: widget.points.first,
                            width: 22,
                            height: 22,
                            child: Container(
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.onBrand,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                          if (visibleRoute.length >= 2)
                            Marker(
                              point: visibleRoute.last,
                              width: isFinished ? 30 : 22,
                              height: isFinished ? 30 : 22,
                              child: isFinished
                                  ? Container(
                                      decoration: BoxDecoration(
                                        color: colors.streakOrange,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colors.onBrand,
                                          width: 3,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.flag_rounded,
                                        size: 14,
                                        color: colors.onBrand,
                                      ),
                                    )
                                  : Container(
                                      decoration: BoxDecoration(
                                        color: colors.skyBlue,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colors.onBrand,
                                          width: 3,
                                        ),
                                      ),
                                    ),
                            ),
                        ],
                      ),
                  ],
                );
              },
            ),
            // Replay route animation button
            Positioned(
              right: AppSpacing.sm,
              top: AppSpacing.sm,
              child: Material(
                color: colors.background.withValues(alpha: 0.92),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.fullBorderRadius,
                  side: BorderSide(color: colors.border),
                ),
                child: InkWell(
                  borderRadius: AppRadius.fullBorderRadius,
                  onTap: () => _controller.forward(from: 0),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.replay_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Replay',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.textPrimary,
                            fontSize: 12,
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
    );
  }
}
