import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omnigarden/core/theme/app_theme.dart';
import 'package:omnigarden/features/settings/notification_preferences.dart';
import 'package:omnigarden/features/settings/screens/settings_screen.dart';
import 'package:omnigarden/shared/utils/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopNotifications extends NotificationService {
  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancel(int id) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('notification switches persist after leaving the screen',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(_NoopNotifications()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: NotificationSettingsSection()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Harvest reminders'), findsOneWidget);

    await tester.tap(find.byType(Switch).at(2));
    await tester.pumpAndSettle();

    final saved = await NotificationPreferences.load();
    expect(saved.harvest, isFalse);
    expect(saved.indoorStart, isTrue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(_NoopNotifications()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: NotificationSettingsSection()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final harvestSwitch = tester.widget<Switch>(find.byType(Switch).at(2));
    expect(harvestSwitch.value, isFalse);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
  });
}
