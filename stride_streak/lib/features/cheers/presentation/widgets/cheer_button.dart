import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/cheer_models.dart';

/// Tactile Cheer button with three visual states (default, pressed, sent).
/// Tap sends a default cheer; long-press opens a spring-animated 4-emoji
/// reaction pill, and selecting a reaction bursts particles upward with haptics.
class CheerButton extends StatefulWidget {
  const CheerButton({
    super.key,
    required this.onCheer,
    this.isSent = false,
    this.selectedReaction,
    this.compact = false,
    this.label = 'Cheer',
  });

  final ValueChanged<CheerReaction> onCheer;
  final bool isSent;
  final CheerReaction? selectedReaction;
  final bool compact;
  final String label;

  @override
  State<CheerButton> createState() => _CheerButtonState();
}

class _CheerButtonState extends State<CheerButton>
    with TickerProviderStateMixin {
  static const double _lipHeight = 3.0;

  bool _isPressed = false;
  OverlayEntry? _pickerEntry;
  AnimationController? _pickerController;

  @override
  void dispose() {
    _removePicker();
    super.dispose();
  }

  void _removePicker() {
    _pickerEntry?.remove();
    _pickerEntry = null;
    _pickerController?.dispose();
    _pickerController = null;
  }

  void _sendReaction(CheerReaction reaction, {bool withBurst = false}) {
    _removePicker();
    HapticFeedback.mediumImpact();
    if (withBurst) {
      _launchEmojiBurst(reaction.emoji);
    }
    widget.onCheer(reaction);
  }

  void _openReactionPicker() {
    if (widget.isSent) return;
    _removePicker();
    HapticFeedback.heavyImpact();

    final overlay = Overlay.maybeOf(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    if (overlay == null || renderBox == null) return;

    final origin = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;
    final screenSize = MediaQuery.sizeOf(context);

    const pillWidth = 224.0;
    const pillHeight = 56.0;
    final left = (origin.dx + size.width / 2 - pillWidth / 2)
        .clamp(AppSpacing.md, screenSize.width - pillWidth - AppSpacing.md);
    final top = (origin.dy - pillHeight - 12).clamp(
      MediaQuery.paddingOf(context).top + AppSpacing.md,
      screenSize.height - pillHeight - AppSpacing.md,
    );

    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _pickerController = controller;

    final scaleAnim = CurvedAnimation(
      parent: controller,
      curve: Curves.elasticOut,
    );
    final fadeAnim = CurvedAnimation(
      parent: controller,
      curve: Curves.easeOut,
    );

    final colors = context.appColors;

    _pickerEntry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removePicker,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              child: Material(
                type: MaterialType.transparency,
                child: FadeTransition(
                  opacity: fadeAnim,
                  child: ScaleTransition(
                    scale: scaleAnim,
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      width: pillWidth,
                      height: pillHeight,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: AppRadius.fullBorderRadius,
                        border: Border.all(
                          color: colors.border,
                          width: AppSizes.borderWidthThick,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: CheerReaction.values.map((reaction) {
                          return Semantics(
                            button: true,
                            label: 'Cheer with ${reaction.label}',
                            child: InkWell(
                              onTap: () =>
                                  _sendReaction(reaction, withBurst: true),
                              borderRadius: AppRadius.fullBorderRadius,
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.xs),
                                child: Text(
                                  reaction.emoji,
                                  style: const TextStyle(fontSize: 24),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_pickerEntry!);
    controller.forward();
  }

  void _launchEmojiBurst(String emoji) {
    final overlay = Overlay.maybeOf(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    if (overlay == null || renderBox == null) return;

    final center = renderBox.localToGlobal(renderBox.size.center(Offset.zero));
    late OverlayEntry burstEntry;
    burstEntry = OverlayEntry(
      builder: (_) => _EmojiBurstOverlay(
        origin: center,
        emoji: emoji,
        onComplete: () {
          if (burstEntry.mounted) {
            burstEntry.remove();
          }
        },
      ),
    );
    overlay.insert(burstEntry);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isSent = widget.isSent;
    final buttonHeight = widget.compact ? 36.0 : 44.0;

    final bgColor = isSent ? colors.disabledBackground : colors.streakOrange;
    final lipColor = isSent ? colors.border : colors.streakOrangeLip;
    final fgColor = isSent ? colors.textMuted : colors.onBrand;
    final pressedOffset = (_isPressed || isSent) ? _lipHeight : 0.0;

    return Semantics(
      button: true,
      toggled: isSent,
      label: isSent
          ? 'Cheer sent'
          : 'Cheer. Tap to send or long press for reactions',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (isSent) return;
          setState(() => _isPressed = true);
          HapticFeedback.lightImpact();
        },
        onTapUp: (_) {
          if (_isPressed) setState(() => _isPressed = false);
        },
        onTapCancel: () {
          if (_isPressed) setState(() => _isPressed = false);
        },
        onTap: () {
          if (isSent) return;
          _sendReaction(CheerReaction.clap);
        },
        onLongPress: () {
          if (_isPressed) setState(() => _isPressed = false);
          _openReactionPicker();
        },
        child: AnimatedScale(
          scale: _isPressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: Container(
            padding: EdgeInsets.only(bottom: _lipHeight - pressedOffset),
            margin: EdgeInsets.only(top: pressedOffset),
            decoration: BoxDecoration(
              color: lipColor,
              borderRadius: AppRadius.fullBorderRadius,
            ),
            child: Container(
              height: buttonHeight,
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? AppSpacing.sm : AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: AppRadius.fullBorderRadius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSent) ...[
                    Icon(
                      Icons.check_rounded,
                      size: widget.compact ? 16 : 18,
                      color: fgColor,
                    ),
                    if (widget.selectedReaction != null) ...[
                      const SizedBox(width: 4),
                      Text(
                        widget.selectedReaction!.emoji,
                        style: TextStyle(
                          fontSize: widget.compact ? 13 : 15,
                        ),
                      ),
                    ],
                  ] else
                    Icon(
                      Icons.waving_hand_rounded,
                      size: widget.compact ? 16 : 18,
                      color: fgColor,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    isSent ? 'Sent' : widget.label,
                    style: textTheme.labelMedium?.copyWith(
                      color: fgColor,
                      fontSize: widget.compact ? 12 : 14,
                      fontWeight: FontWeight.w800,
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

class _EmojiBurstOverlay extends StatefulWidget {
  const _EmojiBurstOverlay({
    required this.origin,
    required this.emoji,
    required this.onComplete,
  });

  final Offset origin;
  final String emoji;
  final VoidCallback onComplete;

  @override
  State<_EmojiBurstOverlay> createState() => _EmojiBurstOverlayState();
}

class _EmojiBurstOverlayState extends State<_EmojiBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _specs = [
    (-42.0, -110.0, 26.0, 0.0),
    (-18.0, -145.0, 30.0, 0.06),
    (8.0, -125.0, 24.0, 0.1),
    (36.0, -138.0, 28.0, 0.04),
    (52.0, -96.0, 22.0, 0.14),
    (-56.0, -88.0, 22.0, 0.12),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Stack(
            children: _specs.map((spec) {
              final (dx, dy, fontSize, delay) = spec;
              final t = ((_controller.value - delay) / (1.0 - delay))
                  .clamp(0.0, 1.0);
              final eased = Curves.easeOutCubic.transform(t);
              final opacity = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
              final sway = math.sin(t * math.pi * 2) * 8;
              final scale = 0.65 + (1.0 - (t - 0.35).abs()).clamp(0.0, 1.0) * 0.5;

              return Positioned(
                left: widget.origin.dx + dx * eased + sway - fontSize / 2,
                top: widget.origin.dy + dy * eased - fontSize / 2,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        widget.emoji,
                        style: TextStyle(fontSize: fontSize),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
