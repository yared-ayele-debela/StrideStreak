import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/theme/theme.dart';

/// Circular user avatar with a streak flame badge anchored at the bottom-right.
class AvatarFlameBadge extends StatelessWidget {
  const AvatarFlameBadge({
    super.key,
    required this.initial,
    required this.streakDays,
    this.accent = FriendAccent.primary,
    this.imageBytes,
    this.imageUrl,
    this.size = AppSizes.avatarSm,
    this.showStreakCount = true,
  });

  final String initial;
  final int streakDays;
  final FriendAccent accent;
  final Uint8List? imageBytes;
  final String? imageUrl;
  final double size;
  final bool showStreakCount;

  Color _resolveAccent(AppColorsExtension colors) {
    switch (accent) {
      case FriendAccent.primary:
        return colors.primary;
      case FriendAccent.skyBlue:
        return colors.skyBlue;
      case FriendAccent.streakOrange:
        return colors.streakOrange;
      case FriendAccent.gold:
        return colors.goldLip;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final accentColor = _resolveAccent(colors);

    return Semantics(
      label: 'User avatar with $streakDays day streak',
      child: SizedBox(
        width: size + 8,
        height: size + 4,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withValues(alpha: 0.16),
                border: Border.all(
                  color: accentColor,
                  width: AppSizes.borderWidthThick,
                ),
              ),
              child: ClipOval(
                child: imageBytes != null
                    ? Image.memory(
                        imageBytes!,
                        width: size,
                        height: size,
                        fit: BoxFit.cover,
                      )
                    : (imageUrl != null && imageUrl!.isNotEmpty)
                        ? CachedNetworkImage(
                            imageUrl: imageUrl!,
                            width: size,
                            height: size,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Center(
                              child: Text(
                                initial.isEmpty ? '?' : initial[0].toUpperCase(),
                                style: textTheme.titleMedium?.copyWith(
                                  color: accentColor,
                                  fontSize: size * 0.42,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            errorWidget: (_, _, _) => Center(
                              child: Text(
                                initial.isEmpty ? '?' : initial[0].toUpperCase(),
                                style: textTheme.titleMedium?.copyWith(
                                  color: accentColor,
                                  fontSize: size * 0.42,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              initial.isEmpty ? '?' : initial[0].toUpperCase(),
                              style: textTheme.titleMedium?.copyWith(
                                color: accentColor,
                                fontSize: size * 0.42,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
              ),
            ),
            if (streakDays > 0)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: showStreakCount ? 5 : 3,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.streakOrange,
                    borderRadius: AppRadius.fullBorderRadius,
                    border: Border.all(
                      color: colors.background,
                      width: AppSizes.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 11,
                        color: colors.onBrand,
                      ),
                      if (showStreakCount) ...[
                        const SizedBox(width: 1),
                        Text(
                          '$streakDays',
                          style: textTheme.labelMedium?.copyWith(
                            fontSize: 10,
                            height: 1.0,
                            color: colors.onBrand,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
