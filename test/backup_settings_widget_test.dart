import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omnigarden/core/constants/app_constants.dart';
import 'package:omnigarden/core/theme/app_theme.dart';
import 'package:omnigarden/features/auth/screens/onboarding_screen.dart';
import 'package:omnigarden/features/settings/screens/backup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'is_guest': true,
      'user_zip': '46526',
      'user_zone': 'Zone 6a',
    });
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('settings offers backup and restore instead of export all data', () {
    final settings =
        File('lib/features/settings/screens/settings_screen.dart').readAsStringSync();
    expect(settings, contains('Back up my garden'));
    expect(settings, contains('Restore from backup'));
    expect(settings, isNot(contains('Export All Data')));
    expect(settings, contains('cloudAccountEnabled'));
    expect(settings, contains('cloudAccountUnavailableMessage'));
  });

  testWidgets('backup screen stays usable at font scale 1.5', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.5),
              ),
              child: child!,
            );
          },
          home: const BackupScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Back up my garden'), findsWidgets);
    expect(find.text('Restore from backup'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Back to Settings'), findsOneWidget);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  });

  testWidgets('onboarding hides sign-in while cloud accounts are paused',
      (tester) async {
    expect(AppConstants.cloudAccountEnabled, isFalse);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsNothing);
    expect(find.text('Sign In'), findsNothing);
    expect(find.text('Continue on this phone'), findsOneWidget);
    expect(
      find.textContaining('Online accounts are unavailable'),
      findsOneWidget,
    );

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  });
}
