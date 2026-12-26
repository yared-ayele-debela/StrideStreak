import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/theme.dart';

/// Static image placeholder for a walk post's route map thumbnail, with route
/// name, distance, and duration badges overlaid.
class RouteMapThumbnail extends StatelessWidget {
  const RouteMapThumbnail({
    super.key,
    required this.distanceKm,
    required this.durationMinutes,
    this.routeName,
    this.heroTag,
    this.aspectRatio = 16 / 9,
  });

  static const String kRouteMapAssetPath =
      'assets/images/route_map_placeholder.svg';

  final double distanceKm;
  final int durationMinutes;
  final String? routeName;
  final String? heroTag;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final Widget mapView = AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: AppRadius.inputBorderRadius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: colors.border, width: AppSizes.borderWidth),
            borderRadius: AppRadius.inputBorderRadius,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: SvgPicture.asset(
                  kRouteMapAssetPath,
                  fit: BoxFit.cover,
                  placeholderBuilder: (_) => Container(
                    color: colors.primary.withValues(alpha: 0.12),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.map_rounded,
                      size: AppSizes.iconLg,
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
              if (routeName != null && routeName!.isNotEmpty)
                Positioned(
                  left: AppSpacing.sm,
                  top: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.darkBackground.withValues(alpha: 0.74),
                      borderRadius: AppRadius.fullBorderRadius,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.route_rounded,
                          size: 14,
                          color: colors.primary,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          routeName!,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.onBrand,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                right: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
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
                        Icons.straighten_rounded,
                        size: 14,
                        color: colors.skyBlue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${distanceKm.toStringAsFixed(1)} km',
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Icon(
                        Icons.timer_outlined,
                        size: 14,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$durationMinutes min',
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w800,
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
    );

    if (heroTag == null) return mapView;

    return Hero(
      tag: heroTag!,
      child: Material(type: MaterialType.transparency, child: mapView),
    );
  }
}
