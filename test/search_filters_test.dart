import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/plants/screens/plant_search_screen.dart';

void main() {
  test('default filters are inactive', () {
    const filters = SearchFilters();
    expect(filters.hasActiveFilters, isFalse);
    expect(filters.activeCount, 0);
  });

  test('each active group counts once', () {
    const filters = SearchFilters(
      categories: ['Herbs', 'Flowers'],
      sunRequirement: 'Full Sun',
      waterNeed: 'Low',
      plantingMethods: ['Direct Sow'],
      minDaysToHarvest: 10,
      companionPlants: 'basil',
      zoneCompatibleOnly: true,
    );

    expect(filters.hasActiveFilters, isTrue);
    expect(filters.activeCount, 7);
  });

  test('clearSun and clearWater drop those filters', () {
    const filters = SearchFilters(
      sunRequirement: 'Full Sun',
      waterNeed: 'High',
      categories: ['Vegetables'],
    );
    final cleared = filters.copyWith(clearSun: true, clearWater: true);

    expect(cleared.sunRequirement, isNull);
    expect(cleared.waterNeed, isNull);
    expect(cleared.categories, ['Vegetables']);
    expect(cleared.activeCount, 1);
  });

  test('copyWith keeps fields that were not passed', () {
    const filters = SearchFilters(
      categories: ['Vegetables'],
      zoneCompatibleOnly: true,
    );
    final next = filters.copyWith(waterNeed: 'Medium');

    expect(next.categories, ['Vegetables']);
    expect(next.zoneCompatibleOnly, isTrue);
    expect(next.waterNeed, 'Medium');
    expect(next.activeCount, 3);
  });
}
