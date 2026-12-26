import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';

/// Text input with explicit default, focus, filled, and error visual states.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.errorText,
    this.prefixIcon,
    this.suffix,
    this.obscureText = false,
    this.enableObscureToggle = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffix;
  final bool obscureText;
  final bool enableObscureToggle;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late final FocusNode _internalFocusNode;
  late bool _obscured;
  bool _hasFocus = false;

  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode;

  @override
  void initState() {
    super.initState();
    _internalFocusNode = FocusNode();
    _obscured = widget.obscureText;
    _focusNode.addListener(_onFocusChange);
    widget.controller.addListener(_onTextChange);
  }

  @override
  void didUpdateWidget(covariant AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChange);
      widget.controller.addListener(_onTextChange);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocusNode).removeListener(
        _onFocusChange,
      );
      _focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    widget.controller.removeListener(_onTextChange);
    _internalFocusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  void _onTextChange() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final isFilled = widget.controller.text.trim().isNotEmpty;

    final Color borderColor;
    final Color fillColor;
    final Color iconColor;

    if (hasError) {
      borderColor = colors.error;
      fillColor = colors.error.withValues(alpha: 0.06);
      iconColor = colors.error;
    } else if (_hasFocus) {
      borderColor = colors.skyBlue;
      fillColor = colors.background;
      iconColor = colors.skyBlue;
    } else if (isFilled) {
      borderColor = colors.borderLip;
      fillColor = colors.background;
      iconColor = colors.textPrimary;
    } else {
      borderColor = colors.border;
      fillColor = colors.surface;
      iconColor = colors.textMuted;
    }

    Widget? trailing;
    if (widget.enableObscureToggle) {
      trailing = IconButton(
        tooltip: _obscured ? 'Show password' : 'Hide password',
        onPressed: () {
          HapticFeedback.selectionClick();
          setState(() => _obscured = !_obscured);
        },
        icon: Icon(
          _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: colors.textMuted,
        ),
      );
    } else if (widget.suffix != null) {
      trailing = widget.suffix;
    } else if (hasError) {
      trailing = Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: Icon(Icons.error_outline_rounded, color: colors.error, size: 22),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Text(
            widget.label,
            style: textTheme.bodySmall?.copyWith(
              color: hasError
                  ? colors.error
                  : (_hasFocus ? colors.skyBlue : colors.textPrimary),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: AppRadius.inputBorderRadius,
            border: Border.all(
              color: borderColor,
              width: (_hasFocus || hasError) ? 2.2 : 1.8,
            ),
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            enabled: widget.enabled,
            obscureText: widget.enableObscureToggle
                ? _obscured
                : widget.obscureText,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            maxLines: widget.obscureText || widget.enableObscureToggle
                ? 1
                : widget.maxLines,
            minLines: widget.minLines,
            maxLength: widget.maxLength,
            inputFormatters: widget.inputFormatters,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
            cursorColor: colors.skyBlue,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: textTheme.bodyMedium?.copyWith(
                color: colors.textMuted,
              ),
              counterText: '',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: widget.maxLines > 1 ? AppSpacing.md : 15,
              ),
              prefixIcon: widget.prefixIcon != null
                  ? Icon(widget.prefixIcon, color: iconColor, size: 22)
                  : null,
              suffixIcon: trailing,
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xs,
              left: AppSpacing.xxs,
            ),
            child: Text(
              widget.errorText!,
              style: textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
