import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../observability/observability_service.dart';
import '../theme/theme.dart';
import 'primary_button.dart';

/// Branded, reusable error & retry card used by [AppErrorBoundary],
/// [ErrorWidget.builder], and async screen error states.
class RetryErrorView extends StatelessWidget {
  const RetryErrorView({
    super.key,
    required this.onRetry,
    this.title = 'Something went wrong',
    this.message = 'We hit a snag loading this view. Please try again.',
    this.retryLabel = 'Try Again',
  });

  final VoidCallback onRetry;
  final String title;
  final String message;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: AppSpacing.screenPadding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: colors.error.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.error_outline_rounded,
                      size: AppSizes.iconLg,
                      color: colors.error,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: retryLabel,
                    onPressed: onRetry,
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

/// Widget-tree error boundary that isolates unexpected render failures behind
/// a branded retry state and reports them to [ObservabilityService].
class AppErrorBoundary extends StatefulWidget {
  const AppErrorBoundary({
    super.key,
    required this.child,
    this.onReset,
  });

  final Widget child;
  final VoidCallback? onReset;

  /// Installs a production-friendly [ErrorWidget.builder] replacing Flutter's
  /// default grey/red error box with a clean fallback UI.
  static void installGlobalErrorWidget() {
    ErrorWidget.builder = (FlutterErrorDetails details) {
      unawaited(
        ObservabilityService.recordError(
          details.exception,
          details.stack ?? StackTrace.current,
          reason: 'widget_build_error',
        ),
      );
      if (kDebugMode) {
        return ErrorWidget(details.exception);
      }
      return Material(
        color: AppColors.lightBackground,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 48,
                  color: AppColors.streakOrange,
                ),
                SizedBox(height: AppSpacing.sm),
                Text(
                  'Oops! Something went wrong.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      );
    };
  }

  @override
  State<AppErrorBoundary> createState() => _AppErrorBoundaryState();
}

class _AppErrorBoundaryState extends State<AppErrorBoundary> {
  Object? _capturedError;
  int _resetEpoch = 0;

  void _retry() {
    widget.onReset?.call();
    setState(() {
      _capturedError = null;
      _resetEpoch++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_capturedError != null) {
      return Scaffold(
        body: SafeArea(
          child: RetryErrorView(
            onRetry: _retry,
            message: 'An unexpected error occurred. Tap below to reload.',
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: ValueKey(_resetEpoch),
      child: widget.child,
    );
  }
}
