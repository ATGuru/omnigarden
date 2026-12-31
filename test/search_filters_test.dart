import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/plants/models/plant.dart';
import 'package:omnigarden/features/plants/screens/plant_search_screen.dart';

Plant _plant({
  required String id,
  required String name,
  String category = '',
  String sun = 'Full Sun',
  String water = 'Medium',
  int days = 60,
  List<String> companions = const [],
  Map<String, PlantCalendar> calendar = const {},
  String? propagationTips,
}) {
  return Plant(
    id: id,
    commonName: name,
    latinName: name,
    emoji: '🌱',
    sunRequirement: sun,
    waterNeeds: water,
    matureHeight: '1 ft',
    daysToMaturity: days,
    category: category,
    companions: companions,
    calendarByZone: calendar,
    propagationTips: propagationTips,
  );
}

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
      harvestSeason: 'Summer',
    );

    expect(filters.hasActiveFilters, isTrue);
    expect(filters.activeCount, 8);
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

  group('applySearchFilters', () {
    final tomato = _plant(
      id: '1',
      name: 'Tomato',
      category: 'Vegetables',
      sun: 'Full Sun',
      water: 'High',
      calendar: {
        'Zone 6a': const PlantCalendar(
          indoorStart: 'Mar 1',
          transplant: 'May 10',
          harvest: 'Jul 20',
        ),
      },
    );
    final basil = _plant(
      id: '2',
      name: 'Basil',
      category: 'Herbs',
      sun: 'Full Sun',
      water: 'Medium',
      companions: ['Tomato'],
      calendar: {
        'Zone 6a': const PlantCalendar(
          indoorStart: 'Apr 1',
          transplant: 'May 15',
          harvest: 'Jul 1',
        ),
      },
    );
    final lettuce = _plant(
      id: '3',
      name: 'Lettuce',
      category: 'Vegetables',
      sun: 'Part Shade',
      water: 'Medium',
      calendar: {
        'Zone 5a': const PlantCalendar(
          indoorStart: 'N/A',
          transplant: 'N/A',
          harvest: 'Jun 1',
        ),
      },
    );
    final plants = [tomato, basil, lettuce];

    test('returns every plant when no filters are active', () {
      expect(applySearchFilters(plants, const SearchFilters()), plants);
    });

    test('category chips keep matching plants and drop the rest', () {
      final filtered = applySearchFilters(
        plants,
        const SearchFilters(categories: ['Herbs']),
      );
      expect(filtered.map((p) => p.commonName), ['Basil']);
    });

    test('several category chips combine with OR', () {
      final filtered = applySearchFilters(
        plants,
        const SearchFilters(categories: ['Herbs', 'Vegetables']),
      );
      expect(filtered.map((p) => p.commonName), ['Tomato', 'Basil', 'Lettuce']);
    });

    test('sun, water, and category combine with AND', () {
      final filtered = applySearchFilters(
        plants,
        const SearchFilters(
          categories: ['Vegetables'],
          sunRequirement: 'Full Sun',
          waterNeed: 'High',
        ),
      );
      expect(filtered.map((p) => p.commonName), ['Tomato']);
    });

    test('deselecting filters restores the original list', () {
      const active = SearchFilters(categories: ['Herbs']);
      expect(applySearchFilters(plants, active), hasLength(1));
      expect(
        applySearchFilters(plants, active.copyWith(categories: [])),
        plants,
      );
    });

    test('zone compatible keeps plants with a calendar for that zone', () {
      final filtered = applySearchFilters(
        plants,
        const SearchFilters(zoneCompatibleOnly: true),
        zone: 'Zone 6a',
      );
      expect(filtered.map((p) => p.commonName), ['Tomato', 'Basil']);
    });

    test('planting method uses the zone calendar', () {
      final filtered = applySearchFilters(
        plants,
        const SearchFilters(plantingMethods: ['Direct Sow']),
        zone: 'Zone 5a',
      );
      expect(filtered.map((p) => p.commonName), ['Lettuce']);
    });

    test('infers category from the plant name when none is stored', () {
      final unnamed = _plant(id: '4', name: 'Peppermint');
      expect(resolvePlantCategory(unnamed), 'herbs');
    });
  });
}
