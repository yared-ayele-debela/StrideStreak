import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Plays a Lottie asset when bundled, or renders [placeholder] cleanly when no
/// asset file has been added yet.
class LottieOrPlaceholder extends StatelessWidget {
  const LottieOrPlaceholder({
    super.key,
    required this.placeholder,
    this.assetPath,
    this.width,
    this.height,
    this.repeat = true,
  });

  final String? assetPath;
  final Widget placeholder;
  final double? width;
  final double? height;
  final bool repeat;

  @override
  Widget build(BuildContext context) {
    if (assetPath == null) return placeholder;

    return RepaintBoundary(
      child: Lottie.asset(
        assetPath!,
        width: width,
        height: height,
        repeat: repeat,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
