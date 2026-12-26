import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Shared remote image renderer backed by [CachedNetworkImage] with
/// `memCacheWidth` downsampling and app-styled placeholder & error states.
class AppCachedImage extends StatelessWidget {
  const AppCachedImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.memCacheWidth = 720,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final String imageUrl;
  final double? width;
  final double? height;
  final int memCacheWidth;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final img = CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      fit: fit,
      placeholder: (_, _) => Container(
        width: width,
        height: height,
        color: colors.surface,
        alignment: Alignment.center,
        child: Icon(
          Icons.image_outlined,
          color: colors.textMuted.withValues(alpha: 0.5),
          size: 28,
        ),
      ),
      errorWidget: (_, _, _) => Container(
        width: width,
        height: height,
        color: colors.surface,
        alignment: Alignment.center,
        child: Icon(
          Icons.broken_image_outlined,
          color: colors.textMuted,
          size: 28,
        ),
      ),
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: img);
    }
    return img;
  }
}
