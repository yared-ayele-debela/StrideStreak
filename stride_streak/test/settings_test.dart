import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stride_streak/core/router/app_router.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/core/theme/theme.dart';
import 'package:stride_streak/features/auth/presentation/auth_screen.dart';
import 'package:stride_streak/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void setPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpFor(
    WidgetTester tester,
    Duration total, {
    Duration step = const Duration(milliseconds: 50),
  }) async {
    var elapsed = Duration.zero;
    while (elapsed < total) {
      await tester.pump(step);
      elapsed += step;
    }
  }

  Widget buildApp(String initialLocation) {
    return ProviderScope(
      key: ValueKey(initialLocation),
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = createAppRouter(initialLocation: initialLocation);
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const StrideStreakApp(),
    );
  }

  test('ThemeModeNotifier persists and restores theme mode with SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});

    final container1 = ProviderContainer();
    addTearDown(container1.dispose);

    await container1.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
    expect(container1.read(themeModeProvider), ThemeMode.dark);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ThemeModeNotifier.storageKey), 'dark');

    // Fresh container simulates cold app restart and restores saved Dark mode.
    final container2 = ProviderContainer();
    addTearDown(container2.dispose);
    await container2.read(themeModeProvider.notifier).loadSavedThemeMode();
    expect(container2.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets(
    'Settings lists all 8 rows, updates Appearance/Privacy/Notifications/Blocked users, and confirms Log out',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.settings));
      await pumpFor(tester, const Duration(milliseconds: 450));

      // All 8 top-level Settings items
      for (final label in [
        'Account',
        'Notifications',
        'Privacy',
        'Appearance',
        'Blocked users',
        'Help',
        'About',
        'Log out',
      ]) {
        expect(find.text(label), findsOneWidget);
      }

      // Appearance: select Dark mode and verify live MaterialApp themeMode + persistence
      await tester.tap(find.text('Appearance'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      await tester.tap(find.text('Dark'));
      await pumpFor(tester, const Duration(milliseconds: 300));

      final appWidget = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appWidget.themeMode, ThemeMode.dark);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ThemeModeNotifier.storageKey), 'dark');

      await tester.pageBack();
      await pumpFor(tester, const Duration(milliseconds: 350));

      // Privacy: toggle Public -> Private
      await tester.tap(find.text('Privacy'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Currently Public'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await pumpFor(tester, const Duration(milliseconds: 250));
      expect(find.text('Currently Private'), findsOneWidget);

      await tester.pageBack();
      await pumpFor(tester, const Duration(milliseconds: 350));

      // Notifications: verify all 5 toggles & reminder time picker row
      await tester.tap(find.text('Notifications'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Streak reminders'), findsOneWidget);
      expect(find.text('Cheers'), findsOneWidget);
      expect(find.text('Follows'), findsOneWidget);
      expect(find.text('Challenges'), findsOneWidget);
      expect(find.text('Leagues'), findsOneWidget);
      expect(find.text('Reminder time'), findsOneWidget);
      expect(find.text('8:00 PM'), findsOneWidget);

      await tester.pageBack();
      await pumpFor(tester, const Duration(milliseconds: 350));

      // Blocked users: unblock Jordan Vance
      await tester.tap(find.text('Blocked users'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Jordan Vance'), findsOneWidget);
      await tester.tap(find.text('Unblock').first);
      await pumpFor(tester, const Duration(milliseconds: 300));
      expect(find.text('Jordan Vance'), findsNothing);

      await tester.pageBack();
      await pumpFor(tester, const Duration(milliseconds: 350));

      // Log out confirmation dialog
      await tester.ensureVisible(find.text('Log out'));
      await tester.tap(find.text('Log out'));
      await pumpFor(tester, const Duration(milliseconds: 300));
      expect(find.text('Log out?'), findsOneWidget);
      await tester.tap(find.text('LOG OUT'));
      await pumpFor(tester, const Duration(milliseconds: 500));
      expect(find.byType(AuthScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Account -> Delete account shows warning, validates password, and confirms deletion',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.settingsAccount));
      await pumpFor(tester, const Duration(milliseconds: 400));

      await tester.tap(find.text('Delete account'));
      await pumpFor(tester, const Duration(milliseconds: 350));

      expect(find.text('This action cannot be undone'), findsOneWidget);
      expect(find.text('PERMANENTLY DELETE ACCOUNT'), findsOneWidget);

      // Enter a short password -> triggers validation error
      await tester.enterText(find.byType(TextField), '123');
      await pumpFor(tester, const Duration(milliseconds: 150));
      await tester.ensureVisible(find.text('PERMANENTLY DELETE ACCOUNT'));
      await tester.tap(find.text('PERMANENTLY DELETE ACCOUNT'));
      await pumpFor(tester, const Duration(milliseconds: 200));
      expect(
        find.text('Enter your password (at least 6 characters) to confirm.'),
        findsOneWidget,
      );

      // Enter valid password -> deletes and navigates to Auth
      await tester.enterText(find.byType(TextField), 'secret123');
      await pumpFor(tester, const Duration(milliseconds: 150));
      await tester.tap(find.text('PERMANENTLY DELETE ACCOUNT'));
      await pumpFor(tester, const Duration(milliseconds: 700));
      expect(find.byType(AuthScreen), findsOneWidget);
    },
  );
}
