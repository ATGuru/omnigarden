import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/plants/local_catalog.dart';
import 'package:omnigarden/features/plants/search_filters.dart';
import 'package:omnigarden/features/plants/zone_browse.dart';

void main() {
  test('neighboring zones sit on either side of the user zone', () {
    expect(neighboringZones('Zone 6a'), ['Zone 5b', 'Zone 6b']);
    expect(neighboringZones('Zone 3a'), ['Zone 3b']);
    expect(neighboringZones('Zone 9b'), ['Zone 9a']);
    expect(browseZonesFor('Zone 6a'), ['Zone 6a', 'Zone 5b', 'Zone 6b']);
    expect(normalizeZone(null), isEmpty);
    expect(browseZonesFor(''), isEmpty);
  });

  test('local catalog plants have calendars for neighboring zones', () {
    final tomato = localCatalogPlantById('local-tomato')!;
    expect(calendarForZone(tomato, 'Zone 6a'), isNotNull);
    expect(calendarForZone(tomato, 'Zone 5b'), isNotNull);
    expect(calendarForZone(tomato, 'Zone 6b'), isNotNull);
    expect(
      calendarForZone(tomato, 'Zone 5b')!.transplant,
      isNot(calendarForZone(tomato, 'Zone 6b')!.transplant),
    );
  });

  test('harvest season and days-to-harvest filters use catalog data', () {
    final radish = localCatalogPlantById('local-radish')!;
    final garlic = localCatalogPlantById('local-garlic')!;
    final plants = [radish, garlic];

    final quick = applySearchFilters(
      plants,
      const SearchFilters(harvestPace: 'Quick'),
      zone: 'Zone 6a',
    );
    expect(quick.map((p) => p.commonName), ['Radish']);

    final long = applySearchFilters(
      plants,
      const SearchFilters(harvestPace: 'Long'),
      zone: 'Zone 6a',
    );
    expect(long.map((p) => p.commonName), ['Garlic']);
  });

  test('season filter keeps plants whose harvest month matches', () {
    final spinach = localCatalogPlantById('local-spinach')!;
    final season = harvestSeasonFor(spinach, zone: 'Zone 6a');
    expect(season, isNotNull);

    final matched = applySearchFilters(
      [spinach],
      SearchFilters(harvestSeason: season),
      zone: 'Zone 6a',
    );
    expect(matched, hasLength(1));

    final other = season == 'Spring' ? 'Fall' : 'Spring';
    final missed = applySearchFilters(
      [spinach],
      SearchFilters(harvestSeason: other),
      zone: 'Zone 6a',
    );
    expect(missed, isEmpty);
  });
}
