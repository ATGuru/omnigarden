import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/beds/bed_spacing.dart';
import 'package:omnigarden/features/calendar/frost_alerts.dart';
import 'package:omnigarden/features/calendar/frost_dates.dart';
import 'package:omnigarden/features/plants/local_catalog.dart';
import 'package:omnigarden/features/pro/pro_features.dart';
import 'package:omnigarden/features/seeds/seed_inventory.dart';
import 'package:omnigarden/features/seasons/season_archive.dart';
import 'package:omnigarden/features/settings/notification_preferences.dart';
import 'package:omnigarden/shared/utils/garden_backup.dart';
import 'package:omnigarden/shared/utils/local_garden_store.dart';
import 'package:omnigarden/shared/utils/pro_garden_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('pro features default on and can be turned off', () async {
    expect(await ProFeatures.isEnabled(), isTrue);
    await ProFeatures.setEnabled(false);
    expect(await ProFeatures.isEnabled(), isFalse);
  });

  test('catalog spacing is used for bed guidance', () {
    final tomato = localCatalogPlantById('local-tomato')!;
    final spacing = spacingForPlant(tomato);
    expect(spacing.label, contains('24'));
    expect(spacing.inchesApart, 24);
  });

  test('low and old seed hints', () {
    const low = SeedPacket(
      id: '1',
      varietyName: 'Tomato',
      quantity: 3,
      packedYear: 2026,
    );
    expect(low.hint(now: DateTime(2026, 6, 1)), 'Low seed');

    const old = SeedPacket(
      id: '2',
      varietyName: 'Pepper',
      quantity: 20,
      packedYear: 2023,
    );
    expect(old.hint(now: DateTime(2026, 6, 1)), 'Old seed');
  });

  test('frost alerts use edited dates and a test time', () {
    const frost = FrostDates(
      zone: 'Zone 6a',
      defaultLast: 'Apr 18',
      defaultFirst: 'Oct 25',
      overrideLast: 'May 9',
      overrideFirst: 'Oct 20',
    );
    final now = DateTime(2026, 5, 1, 9);
    final testAt = DateTime(2026, 5, 1, 9, 1);
    final plans = buildFrostAlertPlans(
      frost: frost,
      tenderNames: const ['Tomato'],
      now: now,
      testAt: testAt,
    );
    expect(plans.any((plan) => plan.title.contains('Last spring frost')), isTrue);
    expect(plans.any((plan) => plan.body.contains('Tomato')), isTrue);
    expect(plans.any((plan) => plan.title == 'Frost alert test'), isTrue);
    expect(
      plans.firstWhere((plan) => plan.title.contains('Last spring frost is in')).when,
      DateTime(2026, 5, 6, 8),
    );
  });

  test('frost alerts stay off when every existing reminder is off', () {
    const prefs = NotificationPreferences(
      indoorStart: false,
      transplant: false,
      harvest: false,
      weekly: false,
      frost: true,
    );
    expect(prefs.frostAlertsEnabled, isFalse);
  });

  test('archive and start clean keeps gardens and saves harvest notes', () async {
    final store = LocalGardenStore();
    final garden = await store.createGarden(name: 'Back bed', emoji: '🍅');
    await store.addPlant(
      gardenId: garden.id,
      plantId: 'local-tomato',
      commonName: 'Tomato',
      latinName: 'Solanum lycopersicum',
      emoji: '🍅',
    );
    final plants = await store.gardenPlants(garden.id);
    await store.updateGardenPlant(
      gardenPlantId: plants.single['id'] as String,
      notes: 'First harvest',
      customName: 'Tomato',
      status: 'harvesting',
      plantedDate: '2026-06-01',
    );
    await store.addJournalEntry(
      gardenId: garden.id,
      plantId: 'local-tomato',
      entryDate: DateTime(2026, 8, 1),
      note: 'Harvested the first tomatoes',
      tags: const ['harvest'],
    );

    final season = await SeasonArchiveService(store: store).archiveCurrentSeason(
      name: '2026 season',
      startClean: true,
    );
    expect(season['name'], '2026 season');
    expect((season['harvestNotes'] as List), isNotEmpty);
    expect(await store.gardenPlants(garden.id), isEmpty);
    expect(await store.journalEntries(garden.id), isEmpty);
    expect((await store.gardens()).single.name, 'Back bed');
    expect((await ProGardenStore().allSeasons()).single['name'], '2026 season');
  });

  test('backup round trip keeps beds, seeds, and past seasons', () async {
    final docs = await Directory.systemTemp.createTemp('og-pro-docs-');
    final temp = await Directory.systemTemp.createTemp('og-pro-temp-');
    addTearDown(() async {
      if (await docs.exists()) await docs.delete(recursive: true);
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    final store = LocalGardenStore();
    final pro = ProGardenStore();
    final garden = await store.createGarden(name: 'Back bed', emoji: '🍅');
    await pro.saveBed({
      'id': pro.newId(),
      'gardenId': garden.id,
      'name': 'Raised bed',
      'widthFt': 4,
      'lengthFt': 8,
      'layoutMode': 'rows',
      'rowCount': 4,
      'placements': [
        {
          'id': 'p1',
          'plantId': 'local-tomato',
          'name': 'Tomato',
          'emoji': '🍅',
          'row': 0,
          'col': 1,
        },
      ],
    });
    await pro.saveSeed(
      SeedPacket(
        id: pro.newId(),
        varietyName: 'Cherokee Purple',
        quantity: 12,
        source: 'Local swap',
        packedYear: 2025,
        notes: 'Saved seed',
      ),
    );
    await pro.saveSeason({
      'id': pro.newId(),
      'name': '2025 season',
      'year': 2025,
      'archivedAt': DateTime(2025, 11, 1).toIso8601String(),
      'gardens': [],
      'gardenPlants': [],
      'journalEntries': [],
      'harvestNotes': [
        {'kind': 'journal', 'note': 'Good tomato year'},
      ],
    });

    final backup = GardenBackupService(
      store: store,
      documentsDirectory: () async => docs,
      temporaryDirectory: () async => temp,
    );
    final bytes = await backup.createBackupBytes();
    await store.clearAllLocalGardenData();
    await backup.restoreFromBytes(bytes);

    expect((await pro.allBeds()).single['name'], 'Raised bed');
    expect((await pro.seeds()).single.varietyName, 'Cherokee Purple');
    expect((await pro.allSeasons()).single['name'], '2025 season');
  });
}
