import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/theme.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';

/// Custom pull-to-refresh container that reveals an animated StrideStreak flame
/// loader as the user pulls down at the top of the feed.
class FlameRefreshIndicator extends StatefulWidget {
  const FlameRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.isRefreshing = false,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final bool isRefreshing;

  @override
  State<FlameRefreshIndicator> createState() => _FlameRefreshIndicatorState();
}

class _FlameRefreshIndicatorState extends State<FlameRefreshIndicator> {
  static const double _triggerDistance = 76;
  static const double _maxPullExtent = 104;

  double _pullExtent = 0;
  bool _internalRefreshing = false;
  bool _thresholdReached = false;

  bool get _refreshing => _internalRefreshing || widget.isRefreshing;

  Future<void> _triggerRefresh() async {
    if (_refreshing) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _internalRefreshing = true;
      _pullExtent = _triggerDistance;
      _thresholdReached = false;
    });
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() {
          _internalRefreshing = false;
          _pullExtent = 0;
        });
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_refreshing) return false;
    if (notification.depth != 0) return false;

    if (notification is OverscrollNotification &&
        notification.overscroll < 0 &&
        notification.metrics.pixels <= 0) {
      final next = (_pullExtent + notification.overscroll.abs() * 0.55)
          .clamp(0.0, _maxPullExtent);
      _updatePull(next);
    } else if (notification is ScrollUpdateNotification &&
        notification.metrics.pixels < 0) {
      final next =
          notification.metrics.pixels.abs().clamp(0.0, _maxPullExtent);
      _updatePull(next);
    } else if (notification is ScrollEndNotification) {
      if (_pullExtent >= _triggerDistance) {
        _triggerRefresh();
      } else if (_pullExtent > 0) {
        setState(() {
          _pullExtent = 0;
          _thresholdReached = false;
        });
      }
    }

    return false;
  }

  void _updatePull(double next) {
    final crossed = next >= _triggerDistance;
    if (crossed && !_thresholdReached) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _pullExtent = next;
      _thresholdReached = crossed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final visibleHeight = _refreshing ? _triggerDistance : _pullExtent;
    final progress = (visibleHeight / _triggerDistance).clamp(0.0, 1.0);

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Column(
        children: [
          AnimatedContainer(
            duration: _pullExtent > 0 && !_refreshing
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            height: visibleHeight,
            width: double.infinity,
            clipBehavior: Clip.hardEdge,
            decoration: const BoxDecoration(),
            child: visibleHeight > 6
                ? Center(
                    child: Opacity(
                      opacity: progress,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: 0.65 + progress * 0.35,
                            child: _refreshing
                                ? const FlameVector(size: 36)
                                    .animate(
                                      onPlay: (c) => c.repeat(reverse: true),
                                    )
                                    .scale(
                                      begin: const Offset(0.88, 0.88),
                                      end: const Offset(1.12, 1.14),
                                      duration: 520.ms,
                                      curve: Curves.easeInOut,
                                    )
                                : const FlameVector(size: 36),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            _refreshing
                                ? 'Refreshing feed...'
                                : (_thresholdReached
                                      ? 'Release to refresh'
                                      : 'Pull to refresh'),
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.streakOrange,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}
