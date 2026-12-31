import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/plants/custom_variety.dart';
import 'package:omnigarden/features/plants/local_catalog.dart';
import 'package:omnigarden/shared/utils/local_garden_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a catalog-based variety keeps the parent calendar and uses the new name', () {
    final tomato = localCatalogPlantById('local-tomato')!;
    final variety = varietyFromCatalogPlant(
      id: 'custom:1',
      name: 'Cherokee Purple',
      base: tomato,
      notes: 'Sweet slicer',
      daysToMaturity: 80,
    );

    expect(variety.basedOnPlantId, 'local-tomato');
    expect(variety.toPlant().commonName, 'Cherokee Purple');
    expect(variety.toPlant().calendarByZone['Zone 6a'], isNotNull);
    expect(variety.daysToMaturity, 80);
    expect(isCustomVarietyId(variety.id), isTrue);
  });

  test('a freeform variety can be stored and found by search', () async {
    final store = LocalGardenStore();
    final variety = freeformVariety(
      id: 'custom:2',
      name: 'Patio Snacker',
      category: 'Vegetables',
      daysToMaturity: 55,
    );
    await store.saveCustomVariety(variety);

    final saved = await store.customVarieties();
    expect(saved, hasLength(1));
    expect(searchCustomVarieties(saved, 'snacker').single.commonName, 'Patio Snacker');
    expect(searchCustomVarieties(saved, 'basil'), isEmpty);
    expect(saved.single.toPlant().calendarByZone['Zone 6a'], isNotNull);
    expect(
      saved.single.toPlant().calendarByZone['Zone 6a']!.harvest,
      isNot('N/A'),
    );
  });

  test('a saved freeform variety without dates still gets a harvest window', () {
    const variety = CustomVariety(
      id: 'custom:patio',
      name: 'Patio Snacker',
      daysToMaturity: 55,
    );
    final plant = variety.toPlant();
    expect(plant.calendarByZone['Zone 6a']?.transplant, isNotNull);
    expect(plant.calendarByZone['Zone 5b']?.harvest, isNotNull);
    expect(plant.calendarByZone['Zone 6b']?.harvest, isNotNull);
  });

  test('custom varieties appear ahead of catalog plants', () {
    final catalog = localCatalogPlants();
    final custom = [
      freeformVariety(id: 'custom:3', name: 'My Kale'),
    ];
    final merged = mergeCustomVarieties(catalog, custom);
    expect(merged.first.commonName, 'My Kale');
    expect(merged.length, catalog.length + 1);
  });

  test('guest gardens can hold a custom variety like a catalog plant', () async {
    final store = LocalGardenStore();
    final garden = await store.createGarden(name: 'Back bed', emoji: '🍅');
    await store.addPlant(
      gardenId: garden.id,
      plantId: 'custom:3',
      commonName: 'My Kale',
      latinName: '',
      emoji: '🌱',
    );

    final plants = await store.gardenPlants(garden.id);
    expect(plants, hasLength(1));
    expect(plants.single['plantId'], 'custom:3');
    expect((plants.single['plants'] as Map)['common_name'], 'My Kale');
  });
}
