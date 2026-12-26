import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';

/// Tactile outlined secondary button with a matching 3D bottom border lip.
class SecondaryButton extends StatefulWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.foregroundColor,
    this.height = 54,
    this.uppercase = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Widget? icon;
  final Color? foregroundColor;
  final double height;
  final bool uppercase;

  bool get _isDisabled => onPressed == null && !isLoading;
  bool get _isInteractive => onPressed != null && !isLoading;

  @override
  State<SecondaryButton> createState() => _SecondaryButtonState();
}

class _SecondaryButtonState extends State<SecondaryButton> {
  static const double _lipHeight = 3.5;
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
    HapticFeedback.selectionClick();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textStyle = Theme.of(context).textTheme.labelLarge;

    final fgColor = widget._isDisabled
        ? colors.disabledForeground
        : (widget.foregroundColor ?? colors.textPrimary);
    final borderColor = widget._isDisabled
        ? colors.disabledBackground
        : colors.border;
    final lipColor = widget._isDisabled
        ? colors.disabledBackground
        : colors.borderLip;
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
                        color: colors.background,
                        borderRadius: AppRadius.fullBorderRadius,
                        border: Border.all(color: borderColor, width: 2),
                      ),
                      child: Center(
                        child: widget.isLoading
                            ? SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.6,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    fgColor,
                                  ),
                                ),
                              )
                            : Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (widget.icon != null) ...[
                                      widget.icon!,
                                      const SizedBox(width: AppSpacing.sm),
                                    ],
                                    Flexible(
                                      child: Text(
                                        widget.uppercase
                                            ? widget.label.toUpperCase()
                                            : widget.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textStyle?.copyWith(
                                          color: fgColor,
                                          letterSpacing: widget.uppercase
                                              ? 0.4
                                              : 0.1,
                                        ),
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
      ),
    );
  }
}
