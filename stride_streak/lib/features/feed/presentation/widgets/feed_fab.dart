import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';

/// Tactile 3D floating "+" button that opens the Create Post screen.
class FeedFab extends StatefulWidget {
  const FeedFab({
    super.key,
    required this.onPressed,
  });

  final VoidCallback onPressed;

  @override
  State<FeedFab> createState() => _FeedFabState();
}

class _FeedFabState extends State<FeedFab> {
  static const double _size = 58;
  static const double _lipHeight = 4.5;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Semantics(
      button: true,
      label: 'Create post',
      child: Tooltip(
        message: 'Create post',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            setState(() => _isPressed = true);
            HapticFeedback.lightImpact();
          },
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          onTap: () {
            HapticFeedback.mediumImpact();
            widget.onPressed();
          },
          child: AnimatedScale(
            scale: _isPressed ? 0.94 : 1.0,
            duration: const Duration(milliseconds: 90),
            child: SizedBox(
              width: _size,
              height: _size + _lipHeight,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _size,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryLip,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colors.primaryLip.withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 80),
                    curve: Curves.easeOut,
                    left: 0,
                    right: 0,
                    top: _isPressed ? _lipHeight : 0,
                    height: _size,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: AppSizes.iconLg,
                        color: colors.onBrand,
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
