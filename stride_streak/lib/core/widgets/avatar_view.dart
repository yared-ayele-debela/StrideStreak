import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/theme.dart';

const String kUserAvatarHeroTag = 'stride-streak-user-avatar';

/// Circular user avatar wrapped in a [Hero] so it smoothly animates from
/// profile setup through success and onto the Home screen.
///
/// Uses [CachedNetworkImage] with `memCacheWidth` for remote avatars and
/// `cacheWidth` on [Image.memory] to avoid decoding multi-megapixel bitmaps.
class AvatarView extends StatelessWidget {
  const AvatarView({
    super.key,
    required this.size,
    this.imageBytes,
    this.imageUrl,
    this.username = '',
    this.heroTag = kUserAvatarHeroTag,
    this.showEditBadge = false,
    this.onTap,
  });

  final double size;
  final Uint8List? imageBytes;
  final String? imageUrl;
  final String username;
  final String? heroTag;
  final bool showEditBadge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodePx = (size * dpr).round().clamp(48, 512);
    final trimmed = username.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '';

    Widget buildFallback() {
      return Center(
        child: initial.isNotEmpty
            ? Text(
                initial,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontSize: size * 0.42,
                  color: colors.primary,
                ),
              )
            : Icon(
                Icons.directions_walk_rounded,
                size: size * 0.48,
                color: colors.primary,
              ),
      );
    }

    final Widget avatarContent;
    if (imageBytes != null) {
      avatarContent = Image.memory(
        imageBytes!,
        width: size,
        height: size,
        cacheWidth: decodePx,
        fit: BoxFit.cover,
      );
    } else if (imageUrl != null && imageUrl!.isNotEmpty) {
      avatarContent = CachedNetworkImage(
        imageUrl: imageUrl!,
        width: size,
        height: size,
        memCacheWidth: decodePx,
        memCacheHeight: decodePx,
        fit: BoxFit.cover,
        placeholder: (_, _) => buildFallback(),
        errorWidget: (_, _, _) => buildFallback(),
      );
    } else {
      avatarContent = buildFallback();
    }

    final Widget circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.primary.withValues(alpha: 0.14),
        border: Border.all(color: colors.primary, width: 3.5),
      ),
      child: ClipOval(child: avatarContent),
    );

    final Widget content = Stack(
      clipBehavior: Clip.none,
      children: [
        heroTag != null
            ? Hero(
                tag: heroTag!,
                child: Material(type: MaterialType.transparency, child: circle),
              )
            : circle,
        if (showEditBadge)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.skyBlue,
                shape: BoxShape.circle,
                border: Border.all(color: colors.background, width: 3),
              ),
              child: Icon(
                Icons.camera_alt_rounded,
                size: 18,
                color: colors.onBrand,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return content;

    return Semantics(
      button: true,
      label: 'Choose profile photo',
      child: GestureDetector(onTap: onTap, child: content),
    );
  }
}
