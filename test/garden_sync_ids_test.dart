import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/shared/utils/cloud_errors.dart';
import 'package:omnigarden/shared/utils/local_garden_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('guest timestamp ids are rewritten to uuids before cloud sync', () async {
    final store = LocalGardenStore();
    await store.replaceAllLocalData(
      gardens: [
        {
          'id': '1730000000000',
          'userId': guestUserId,
          'name': 'Back Bed',
          'emoji': '🌿',
        },
      ],
      gardenPlants: [
        {
          'id': '1730000000001',
          'gardenId': '1730000000000',
          'plantId': 'local-tomato',
          'status': 'planning',
        },
      ],
      journalEntries: [
        {
          'id': '1730000000002',
          'gardenId': '1730000000000',
          'entryDate': DateTime(2026, 6, 1).toIso8601String(),
          'note': 'Planted',
          'tags': <String>[],
        },
      ],
      customVarieties: const [],
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('completed_garden_tasks', [
      'sow|1730000000000|1730000000001|2026',
    ]);

    await remapLocalIdsForCloud(store);

    final gardens = await store.allGardenRows();
    final plants = await store.allGardenPlantRows();
    final journal = await store.allJournalRows();
    expect(isUuid(gardens.single['id'] as String), isTrue);
    expect(isUuid(plants.single['id'] as String), isTrue);
    expect(plants.single['gardenId'], gardens.single['id']);
    expect(plants.single['plantId'], 'local-tomato');
    expect(isUuid(journal.single['id'] as String), isTrue);
    expect(journal.single['gardenId'], gardens.single['id']);

    final tasks = prefs.getStringList('completed_garden_tasks')!;
    expect(tasks.single.contains('1730000000000'), isFalse);
    expect(tasks.single.contains(gardens.single['id'] as String), isTrue);
  });

  test('unreachable cloud errors stay friendly', () {
    expect(
      friendlyCloudError(Exception('SocketException: Failed host lookup')),
      cloudUnreachableMessage,
    );
  });
}
