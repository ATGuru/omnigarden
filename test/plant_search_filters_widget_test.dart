import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omnigarden/core/theme/app_theme.dart';
import 'package:omnigarden/features/plants/models/plant.dart';
import 'package:omnigarden/features/plants/providers/plant_providers.dart';
import 'package:omnigarden/features/plants/screens/plant_search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Plant _plant({
  required String id,
  required String name,
  required String category,
}) {
  return Plant(
    id: id,
    commonName: name,
    latinName: '$name latin',
    emoji: '🌱',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '1 ft',
    daysToMaturity: 60,
    category: category,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'user_zone': 'Zone 6a'});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('filter chips narrow search results and can be cleared',
      (tester) async {
    final plants = [
      _plant(id: '1', name: 'Tomato', category: 'Vegetables'),
      _plant(id: '2', name: 'Basil', category: 'Herbs'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          plantSearchResultsProvider.overrideWith((ref) async => plants),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const PlantSearchScreen(),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'plant');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('Tomato'), findsOneWidget);
    expect(find.text('Basil'), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);

    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('My zone only'));
    await tester.pumpAndSettle();
    final applyRect = tester.getRect(find.text('Apply Filters'));
    final zoneRect = tester.getRect(find.text('My zone only'));
    expect(applyRect.top, greaterThanOrEqualTo(zoneRect.bottom));

    await tester.ensureVisible(find.text('Herbs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Herbs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();

    expect(find.text('Basil'), findsOneWidget);
    expect(find.text('Tomato'), findsNothing);
    expect(find.text('1 results'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();

    expect(find.text('Tomato'), findsOneWidget);
    expect(find.text('Basil'), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
  });
}
