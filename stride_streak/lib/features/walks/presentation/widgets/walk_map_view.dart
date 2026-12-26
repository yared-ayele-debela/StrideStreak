import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/theme.dart';
import '../providers/walk_controller.dart';

/// Reusable OpenStreetMap [FlutterMap] view styled for StrideStreak with a
/// bold Stride Green route polyline and start / current / finish markers.
class WalkMapView extends ConsumerWidget {
  const WalkMapView({
    super.key,
    required this.center,
    this.zoom = 16.0,
    this.routePoints = const [],
    this.mapController,
    this.interactive = true,
    this.showCurrentDot = true,
    this.showEndMarker = false,
    this.fitBounds = false,
    this.boundsPadding = const EdgeInsets.all(42),
    this.extraMarkers = const [],
  });

  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String osmUserAgentPackage = 'com.stridestreak.stride_streak';

  final LatLng center;
  final double zoom;
  final List<LatLng> routePoints;
  final MapController? mapController;
  final bool interactive;
  final bool showCurrentDot;
  final bool showEndMarker;
  final bool fitBounds;
  final EdgeInsets boundsPadding;
  final List<Marker> extraMarkers;

  CameraFit? _computeCameraFit() {
    if (!fitBounds || routePoints.length < 2) return null;
    final bounds = LatLngBounds.fromPoints(routePoints);
    // Avoid degenerate zero-area bounds when all points are identical.
    final latSpan = (bounds.north - bounds.south).abs();
    final lngSpan = (bounds.east - bounds.west).abs();
    if (latSpan < 0.0001 && lngSpan < 0.0001) return null;
    return CameraFit.bounds(
      bounds: bounds,
      padding: boundsPadding,
      maxZoom: 17.5,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileFactory = ref.watch(walkMapTileProviderFactoryProvider);
    final cameraFit = _computeCameraFit();

    final markers = <Marker>[
      if (routePoints.isNotEmpty)
        Marker(
          point: routePoints.first,
          width: 24,
          height: 24,
          child: _RouteDot(
            fillColor: colors.primary,
            borderColor: colors.onBrand,
            size: 16,
          ),
        ),
      if (showEndMarker && routePoints.length >= 2)
        Marker(
          point: routePoints.last,
          width: 30,
          height: 30,
          child: Container(
            decoration: BoxDecoration(
              color: colors.streakOrange,
              shape: BoxShape.circle,
              border: Border.all(color: colors.onBrand, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.24),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              Icons.flag_rounded,
              size: 14,
              color: colors.onBrand,
            ),
          ),
        ),
      if (showCurrentDot)
        Marker(
          point: routePoints.isNotEmpty ? routePoints.last : center,
          width: 34,
          height: 34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: colors.skyBlue.withValues(alpha: 0.24),
                  shape: BoxShape.circle,
                ),
              ),
              _RouteDot(
                fillColor: colors.skyBlue,
                borderColor: colors.onBrand,
                size: 16,
              ),
            ],
          ),
        ),
      ...extraMarkers,
    ];

    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        initialCameraFit: cameraFit,
        backgroundColor: isDark
            ? AppColors.darkSurface
            : const Color(0xFFEAF3E8),
        interactionOptions: InteractionOptions(
          flags: interactive ? InteractiveFlag.all : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: osmTileUrl,
          userAgentPackageName: osmUserAgentPackage,
          tileProvider: tileFactory?.call(),
          tileBuilder: isDark ? _darkMapTileBuilder : null,
        ),
        if (routePoints.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: routePoints,
                strokeWidth: 6.0,
                color: colors.primary,
                borderStrokeWidth: 2.5,
                borderColor: colors.onBrand.withValues(alpha: 0.92),
              ),
            ],
          ),
        if (markers.isNotEmpty) MarkerLayer(markers: markers),
        Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.background.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  '© OpenStreetMap',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: colors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Gentle muted dark-mode filter for standard OSM tiles.
  static Widget _darkMapTileBuilder(
    BuildContext context,
    Widget tileWidget,
    TileImage tile,
  ) {
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        -0.78, 0, 0, 0, 210,
        0, -0.78, 0, 0, 218,
        0, 0, -0.78, 0, 224,
        0, 0, 0, 1, 0,
      ]),
      child: tileWidget,
    );
  }
}

class _RouteDot extends StatelessWidget {
  const _RouteDot({
    required this.fillColor,
    required this.borderColor,
    required this.size,
  });

  final Color fillColor;
  final Color borderColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    );
  }
}
