import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/calendar/frost_dates.dart';
import 'package:omnigarden/features/plants/local_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('zone 6a defaults match the frost table', () {
    final frost = defaultFrostDatesForZone('Zone 6a');
    expect(frost.last, 'Apr 18');
    expect(frost.first, 'Oct 25');
    expect(frost.isOverridden, isFalse);
    expect(frost.lastFrostShiftDays(year: 2026), 0);
  });

  test('overriding last frost shifts the planting calendar', () async {
    final tomato = localCatalogPlantById('local-tomato')!;
    final defaults = defaultFrostDatesForZone('Zone 6a');
    final base = calendarWithFrost(
      plant: tomato,
      zone: 'Zone 6a',
      userZone: 'Zone 6a',
      frost: defaults,
      year: 2026,
    )!;

    await FrostDatesStore.save(
      zone: 'Zone 6a',
      last: 'May 2',
      first: 'Oct 25',
    );
    final overridden = await FrostDatesStore.load('Zone 6a');
    expect(overridden.isOverridden, isTrue);
    expect(overridden.lastFrostShiftDays(year: 2026), 14);

    final shifted = calendarWithFrost(
      plant: tomato,
      zone: 'Zone 6a',
      userZone: 'Zone 6a',
      frost: overridden,
      year: 2026,
    )!;

    expect(shifted.indoorStart, isNot(base.indoorStart));
    expect(shifted.transplant, isNot(base.transplant));
    expect(
      parseCalendarDate(shifted.transplant, year: 2026)!
          .difference(parseCalendarDate(base.transplant, year: 2026)!)
          .inDays,
      14,
    );
  });

  test('neighboring zone calendars ignore the home frost override', () async {
    final tomato = localCatalogPlantById('local-tomato')!;
    await FrostDatesStore.save(
      zone: 'Zone 6a',
      last: 'May 2',
      first: 'Nov 10',
    );
    final frost = await FrostDatesStore.load('Zone 6a');
    final neighbor = calendarWithFrost(
      plant: tomato,
      zone: 'Zone 5b',
      userZone: 'Zone 6a',
      frost: frost,
      year: 2026,
    );
    expect(neighbor, tomato.calendarByZone['Zone 5b']);
  });

  test('reset restores the zone defaults', () async {
    await FrostDatesStore.save(
      zone: 'Zone 6a',
      last: 'May 2',
      first: 'Nov 10',
    );
    final reset = await FrostDatesStore.reset('Zone 6a');
    expect(reset.last, 'Apr 18');
    expect(reset.first, 'Oct 25');
    expect(reset.isOverridden, isFalse);

    final loaded = await FrostDatesStore.load('Zone 6a');
    expect(loaded.last, 'Apr 18');
    expect(loaded.first, 'Oct 25');
  });

  test('a harvest range shifts both ends', () {
    expect(
      shiftCalendarDate('Jul 15–Aug 1', 7, year: 2026),
      'Jul 22–Aug 8',
    );
  });
}
