import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omnigarden/core/theme/app_theme.dart';
import 'package:omnigarden/features/auth/screens/zip_entry_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('area setup offers location, ZIP, zone list, and skip without Zone 6a',
      (tester) async {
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
          home: const ZipEntryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Use my location'), findsOneWidget);
    expect(find.text('Choose a zone'), findsOneWidget);
    expect(find.text('Skip for now — no area set'), findsOneWidget);
    expect(find.text('Skip — use default (Zone 6a)'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Choose a zone'));
    await tester.tap(find.text('Choose a zone'));
    await tester.pumpAndSettle();
    expect(find.text('Zone 9b'), findsOneWidget);
    expect(find.text('Zone 5b'), findsOneWidget);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  });
}
