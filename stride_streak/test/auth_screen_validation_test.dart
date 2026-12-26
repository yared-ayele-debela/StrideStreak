import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stride_streak/core/cache/app_database.dart';
import 'package:stride_streak/core/cache/swr_cache_service.dart';
import 'package:stride_streak/core/config/app_config.dart';
import 'package:stride_streak/core/network/api_client.dart';
import 'package:stride_streak/core/network/auth_event_bus.dart';
import 'package:stride_streak/core/router/app_router.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/core/storage/token_store.dart';
import 'package:stride_streak/main.dart';

class _ValidationMockAdapter implements HttpClientAdapter {
  _ValidationMockAdapter(this._onFetch);

  final Future<ResponseBody> Function(RequestOptions options) _onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _onFetch(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      TokenStore.hasLaunchedBeforeKey: true,
    });
  });

  void setPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets(
    'Sign-in / Sign-up form maps server 422 ValidationException errors onto email & password fields',
    (tester) async {
      setPhoneViewport(tester);
      final db = AppDatabase.inMemory();
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      addTearDown(() async {
        await bus.dispose();
        await db.close();
      });

      final adapter = _ValidationMockAdapter((options) async {
        if (options.path == '/auth/login') {
          return ResponseBody.fromString(
            jsonEncode(<String, dynamic>{
              'message': 'The given data was invalid.',
              'code': 'VALIDATION_ERROR',
              'errors': <String, dynamic>{
                'email': <String>['We could not find an account for that email.'],
                'password': <String>['The password must be at least 8 characters.'],
              },
            }),
            422,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode(<String, dynamic>{'message': 'Not found'}),
          404,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });

      final apiClient = ApiClient(
        config: AppConfig.forEnvironment(AppEnvironment.dev),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            tokenStoreProvider.overrideWithValue(tokenStore),
            authEventBusProvider.overrideWithValue(bus),
            apiClientProvider.overrideWithValue(apiClient),
            appRouterProvider.overrideWith((ref) {
              final router = createAppRouter(initialLocation: AppRoutes.auth);
              ref.onDispose(router.dispose);
              return router;
            }),
          ],
          child: const StrideStreakApp(),
        ),
      );

      await tester.pump(const Duration(milliseconds: 250));

      // Switch to Sign In mode.
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Welcome back!'), findsOneWidget);

      // Submit credentials that pass local validation -> triggers 422 from server.
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'missing@example.com');
      await tester.enterText(fields.at(1), 'short77');
      await tester.tap(find.text('SIGN IN'));
      await tester.pump(const Duration(milliseconds: 300));

      // Existing form fields display the exact server validation messages.
      expect(
        find.text('We could not find an account for that email.'),
        findsOneWidget,
      );
      expect(
        find.text('The password must be at least 8 characters.'),
        findsOneWidget,
      );

      // Typing in the email field clears only the email server error.
      await tester.enterText(fields.at(0), 'other@example.com');
      await tester.pump();
      expect(
        find.text('We could not find an account for that email.'),
        findsNothing,
      );
      expect(
        find.text('The password must be at least 8 characters.'),
        findsOneWidget,
      );
    },
  );
}
