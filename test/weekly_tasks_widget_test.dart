import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omnigarden/core/theme/app_theme.dart';
import 'package:omnigarden/features/calendar/frost_dates.dart';
import 'package:omnigarden/features/calendar/garden_task_loader.dart';
import 'package:omnigarden/features/calendar/garden_tasks.dart';
import 'package:omnigarden/features/calendar/screens/frost_dates_screen.dart';
import 'package:omnigarden/features/calendar/screens/weekly_tasks_screen.dart';
import 'package:omnigarden/features/plants/models/plant.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user_zone': 'Zone 6a',
    });
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('weekly tasks can be marked done and weeks can change',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gardenTaskPlantsProvider.overrideWith(
            (ref) async => [
              const GardenTaskPlant(
                gardenId: 'g1',
                gardenName: 'Back Bed',
                gardenEmoji: '🌿',
                gardenPlantId: 'gp1',
                plantId: 'local-tomato',
                displayName: 'Tomato',
                emoji: '🍅',
                calendar: PlantCalendar(
                  indoorStart: 'Mar 7',
                  transplant: 'Apr 25',
                  harvest: 'Jul 9',
                ),
              ),
            ],
          ),
          frostDatesProvider.overrideWith(
            (ref) async => defaultFrostDatesForZone('Zone 6a'),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: WeeklyTasksScreen(initialWeek: DateTime(2026, 4, 22)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('This Week'), findsOneWidget);
    expect(find.textContaining('Back Bed'), findsOneWidget);
    expect(find.textContaining('Transplant Tomato'), findsWidgets);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next week'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Transplant Tomato'), findsNothing);

    await tester.tap(find.text('Previous week'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Transplant Tomato'), findsWidgets);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  });

  testWidgets('weekly tasks stay readable at font scale 1.5', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gardenTaskPlantsProvider.overrideWith(
            (ref) async => [
              const GardenTaskPlant(
                gardenId: 'g1',
                gardenName: 'Back Bed',
                gardenEmoji: '🌿',
                gardenPlantId: 'gp1',
                plantId: 'local-tomato',
                displayName: 'Patio Tomato With A Long Name',
                emoji: '🍅',
                calendar: PlantCalendar(
                  indoorStart: 'Mar 7',
                  transplant: 'Apr 25',
                  harvest: 'Jul 9',
                ),
              ),
            ],
          ),
          frostDatesProvider.overrideWith(
            (ref) async => defaultFrostDatesForZone('Zone 6a'),
          ),
        ],
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(1.5),
            padding: EdgeInsets.only(bottom: 48),
          ),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: WeeklyTasksScreen(initialWeek: DateTime(2026, 4, 22)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Previous week'), findsOneWidget);
    expect(find.text('Next week'), findsOneWidget);
    expect(find.textContaining('Transplant Patio Tomato'), findsWidgets);
  });

  testWidgets('frost date screen shows defaults and reset at large text',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          frostDatesProvider.overrideWith(
            (ref) async => defaultFrostDatesForZone('Zone 6a'),
          ),
        ],
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(1.5),
            padding: EdgeInsets.only(bottom: 48),
          ),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const FrostDatesScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Last spring frost'), findsOneWidget);
    expect(find.text('First fall frost'), findsOneWidget);
    expect(find.text('Save frost dates'), findsOneWidget);
    expect(find.text('Reset to defaults'), findsOneWidget);
  });
}
