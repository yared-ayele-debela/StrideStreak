import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';

/// Duolingo-style 3D pressable primary button with a thick bottom lip.
/// Supports default, pressed, disabled, and loading states with haptics.
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.backgroundColor,
    this.lipColor,
    this.foregroundColor,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Widget? icon;
  final Color? backgroundColor;
  final Color? lipColor;
  final Color? foregroundColor;
  final double height;

  bool get _isDisabled => onPressed == null && !isLoading;
  bool get _isInteractive => onPressed != null && !isLoading;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  static const double _lipHeight = 4.5;
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails _) {
    if (!widget._isInteractive) return;
    setState(() => _isPressed = true);
    HapticFeedback.lightImpact();
  }

  void _handleTapUp(TapUpDetails _) {
    if (!_isPressed) return;
    setState(() => _isPressed = false);
  }

  void _handleTapCancel() {
    if (!_isPressed) return;
    setState(() => _isPressed = false);
  }

  void _handleTap() {
    if (!widget._isInteractive) return;
    HapticFeedback.mediumImpact();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textStyle = Theme.of(context).textTheme.labelLarge;

    final bgColor = widget._isDisabled
        ? colors.disabledBackground
        : (widget.backgroundColor ?? colors.primary);
    final lipColor = widget._isDisabled
        ? colors.disabledBackground
        : (widget.lipColor ?? colors.primaryLip);
    final fgColor = widget._isDisabled
        ? colors.disabledForeground
        : (widget.foregroundColor ?? colors.onBrand);

    // Depress the face down onto the lip while pressed or disabled.
    final pressedOffset = (_isPressed || widget._isDisabled) ? _lipHeight : 0.0;

    return Semantics(
      button: true,
      enabled: widget._isInteractive,
      label: widget.label,
      child: MouseRegion(
        cursor: widget._isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _handleTapDown,
          onTapUp: _handleTapUp,
          onTapCancel: _handleTapCancel,
          onTap: _handleTap,
          child: AnimatedScale(
            scale: _isPressed ? 0.98 : 1.0,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: SizedBox(
              width: double.infinity,
              height: widget.height + _lipHeight,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: widget.height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: lipColor,
                        borderRadius: AppRadius.fullBorderRadius,
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 80),
                    curve: Curves.easeOut,
                    left: 0,
                    right: 0,
                    top: pressedOffset,
                    height: widget.height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: AppRadius.fullBorderRadius,
                      ),
                      child: Center(
                        child: widget.isLoading
                            ? SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.8,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    fgColor,
                                  ),
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (widget.icon != null) ...[
                                    widget.icon!,
                                    const SizedBox(width: AppSpacing.xs),
                                  ],
                                  Flexible(
                                    child: Text(
                                      widget.label.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textStyle?.copyWith(
                                        color: fgColor,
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
        ),
      ),
    );
  }
}
