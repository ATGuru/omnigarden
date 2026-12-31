import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/calendar/frost_dates.dart';
import 'package:omnigarden/features/calendar/garden_task_store.dart';
import 'package:omnigarden/features/plants/custom_variety.dart';
import 'package:omnigarden/features/settings/notification_preferences.dart';
import 'package:omnigarden/shared/utils/garden_backup.dart';
import 'package:omnigarden/shared/utils/local_garden_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;
  late Directory temp;
  late GardenBackupService backup;
  late LocalGardenStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    docs = await Directory.systemTemp.createTemp('og-docs-');
    temp = await Directory.systemTemp.createTemp('og-temp-');
    store = LocalGardenStore();
    backup = GardenBackupService(
      store: store,
      documentsDirectory: () async => docs,
      temporaryDirectory: () async => temp,
    );
  });

  tearDown(() async {
    if (await docs.exists()) await docs.delete(recursive: true);
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<File> writePhoto(String name, List<int> bytes) async {
    final dir = Directory('${docs.path}/omnigarden/journal');
    await dir.create(recursive: true);
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<void> seedGarden() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_zip', '46526');
    await prefs.setString('user_zone', 'Zone 6a');
    await prefs.setString('user_location', 'Goshen, IN');
    await prefs.setBool('is_guest', true);
    await prefs.setString(frostOverrideZoneKey, 'Zone 6a');
    await prefs.setString(frostOverrideLastKey, 'May 9');
    await prefs.setBool(NotificationPreferences.harvestKey, false);
    await prefs.setStringList(completedGardenTasksKey, ['task-1']);
    await prefs.setString('theme_mode', 'light');

    final garden = await store.createGarden(name: 'Back bed', emoji: '🍅');
    await store.addPlant(
      gardenId: garden.id,
      plantId: 'local-tomato',
      commonName: 'Tomato',
      latinName: 'Solanum lycopersicum',
      emoji: '🍅',
    );
    await store.saveCustomVariety(
      freeformVariety(id: 'custom:patio', name: 'Patio Snacker'),
    );

    final photo = await writePhoto('journal.jpg', [1, 2, 3, 4, 5]);
    await store.addJournalEntry(
      gardenId: garden.id,
      plantId: 'local-tomato',
      entryDate: DateTime(2026, 6, 1),
      note: 'First leaves',
      photoUrl: photo.path,
      tags: const ['photo'],
    );
  }

  test('backup and restore round trip keeps garden data and photos', () async {
    await seedGarden();
    final bytes = await backup.createBackupBytes();
    final snapshot = backup.readBackupBytes(bytes);
    expect(snapshot.manifest['format'], gardenBackupFormat);
    expect(snapshot.manifest['version'], gardenBackupVersion);
    expect(snapshot.mediaFiles, isNotEmpty);

    await store.replaceAllLocalData(
      gardens: [],
      gardenPlants: [],
      journalEntries: [],
      customVarieties: [],
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await backup.restoreFromBytes(bytes);

    final gardens = await store.gardens();
    expect(gardens, hasLength(1));
    expect(gardens.single.name, 'Back bed');

    final plants = await store.gardenPlants(gardens.single.id);
    expect(plants.single['plantId'], 'local-tomato');

    final varieties = await store.customVarieties();
    expect(varieties.single.name, 'Patio Snacker');

    final journal = await store.journalEntries(gardens.single.id);
    expect(journal.single.note, 'First leaves');
    final restoredPhoto = File(journal.single.photoUrl!);
    expect(await restoredPhoto.exists(), isTrue);
    expect(await restoredPhoto.readAsBytes(), [1, 2, 3, 4, 5]);

    final restoredPrefs = await SharedPreferences.getInstance();
    expect(restoredPrefs.getString('user_zip'), '46526');
    expect(restoredPrefs.getString('user_zone'), 'Zone 6a');
    expect(restoredPrefs.getString(frostOverrideLastKey), 'May 9');
    expect(restoredPrefs.getBool(NotificationPreferences.harvestKey), isFalse);
    expect(restoredPrefs.getStringList(completedGardenTasksKey), ['task-1']);
    expect(restoredPrefs.getString('theme_mode'), 'light');
  });

  test('a damaged backup fails cleanly and leaves current data', () async {
    await seedGarden();
    expect(
      () => backup.readBackupBytes(utf8.encode('not a zip')),
      throwsA(
        isA<GardenBackupException>().having(
          (error) => error.message,
          'message',
          contains('not changed'),
        ),
      ),
    );

    final gardens = await store.gardens();
    expect(gardens.single.name, 'Back bed');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_zip'), '46526');
  });

  test('a partial backup missing a photo is refused', () async {
    await seedGarden();
    final bytes = await backup.createBackupBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final stripped = Archive();
    for (final file in archive.files) {
      if (file.name == 'manifest.json') {
        stripped.addFile(file);
      }
    }
    final partial = Uint8List.fromList(ZipEncoder().encode(stripped));

    expect(
      () => backup.readBackupBytes(partial),
      throwsA(
        isA<GardenBackupException>().having(
          (error) => error.message,
          'message',
          contains('photo or video'),
        ),
      ),
    );
    expect((await store.gardens()).single.name, 'Back bed');
  });

  test('a newer backup version is refused', () async {
    final manifest = {
      'format': gardenBackupFormat,
      'version': gardenBackupVersion + 1,
      'gardens': [],
      'gardenPlants': [],
      'journalEntries': [],
      'customVarieties': [],
      'media': [],
    };
    final archive = Archive()
      ..addFile(
        ArchiveFile(
          'manifest.json',
          jsonEncode(manifest).length,
          utf8.encode(jsonEncode(manifest)),
        ),
      );
    final bytes = ZipEncoder().encode(archive);
    expect(
      () => backup.readBackupBytes(bytes),
      throwsA(
        isA<GardenBackupException>().having(
          (error) => error.message,
          'message',
          contains('newer OmniGarden'),
        ),
      ),
    );
  });

  test('version 1 backups stay readable', () async {
    final manifest = {
      'format': gardenBackupFormat,
      'version': 1,
      'gardens': [
        {
          'id': 'garden-1',
          'userId': 'guest-local',
          'name': 'Old bed',
          'emoji': '🌿',
        },
      ],
      'gardenPlants': [],
      'journalEntries': [],
      'customVarieties': [],
      'media': [],
    };
    final encoded = utf8.encode(jsonEncode(manifest));
    final archive = Archive()
      ..addFile(ArchiveFile('manifest.json', encoded.length, encoded));
    final bytes = ZipEncoder().encode(archive);
    final snapshot = backup.readBackupBytes(bytes);
    expect(snapshot.manifest['version'], 1);
    await backup.restoreSnapshot(snapshot);
    expect((await store.gardens()).single.name, 'Old bed');
  });
}
