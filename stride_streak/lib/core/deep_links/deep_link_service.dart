import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import '../router/app_routes.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';

/// Parses StrideStreak custom-scheme & Universal/App Links into internal
/// `go_router` routes:
/// - `stridestreak://challenge/{id}` -> `/challenges/detail/{id}`
/// - `https://{domain}/c/{code}` -> `/c/{code}`
abstract final class DeepLinkParser {
  static String? resolveInternalRoute(Uri uri) {
    // Custom scheme: stridestreak://challenge/{id} or stridestreak://reset-password
    if (uri.scheme.toLowerCase() == 'stridestreak') {
      final host = uri.host.toLowerCase();
      if (host == 'challenge' && uri.pathSegments.isNotEmpty) {
        final id = uri.pathSegments.first.trim();
        if (id.isNotEmpty) {
          return uri.queryParameters['invite'] == '1'
              ? AppRoutes.challengeInvitePath(id)
              : AppRoutes.challengeDetailPath(id);
        }
      }
      if (host == 'reset-password') {
        return AppRoutes.auth;
      }
      return null;
    }

    // HTTPS Universal Link / Android App Link: https://{domain}/c/{code}
    if (uri.scheme == 'https' || uri.scheme == 'http') {
      final segments = uri.pathSegments;
      if (segments.length >= 2 && segments[0].toLowerCase() == 'c') {
        final code = segments[1].trim();
        if (code.isNotEmpty) {
          return '/c/$code';
        }
      }
    }
    return null;
  }
}

/// Listens for initial and runtime deep links via `app_links` and dispatches
/// them through [GoRouter] (where [AuthRouterNotifier] automatically preserves
/// protected destinations across login).
class DeepLinkService {
  DeepLinkService({required GoRouter router, AppLinks? appLinks})
      : _router = router,
        _appLinks = appLinks ?? AppLinks();

  final GoRouter _router;
  final AppLinks _appLinks;
  StreamSubscription<Uri>? _sub;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) {
        _handleUri(initial);
      }
      _sub = _appLinks.uriLinkStream.listen(_handleUri);
    } catch (e) {
      debugPrint('DeepLinkService.start skipped: $e');
    }
  }

  void _handleUri(Uri uri) {
    final route = DeepLinkParser.resolveInternalRoute(uri);
    if (route != null) {
      _router.go(route);
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
  }
}

final deepLinkServiceProvider = Provider<DeepLinkService>((ref) {
  final service = DeepLinkService(router: ref.watch(appRouterProvider));
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Friendly fallback screen shown for invalid, expired, or private deep-link
/// targets (e.g. expired 48-hour challenge invite `/c/{code}`).
class DeepLinkErrorScreen extends StatelessWidget {
  const DeepLinkErrorScreen({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('StrideStreak')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colors.streakOrange.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.link_off_rounded,
                      color: colors.streakOrange,
                      size: 36,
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
                    label: 'Go to Home',
                    onPressed: () => context.go(AppRoutes.home),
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
