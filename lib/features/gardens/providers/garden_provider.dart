import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/garden.dart';
import '../../../shared/utils/garden_scheduler.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../../shared/utils/supabase_service.dart';
import '../../calendar/garden_task_loader.dart';
import '../../calendar/garden_task_store.dart';

part 'garden_provider.g.dart';

Future<void> _afterGardenChange(Ref ref) async {
  final store = ref.read(localGardenStoreProvider);
  await ref.read(gardenTaskStoreProvider).pruneToLiveGardens(store);
  ref.invalidate(gardenTaskPlantsProvider);
  ref.invalidate(completedGardenTaskIdsProvider);

  final prefs = await SharedPreferences.getInstance();
  final zone = prefs.getString('user_zone');
  final user = Supabase.instance.client.auth.currentUser;
  final isGuest = prefs.getBool('is_guest') ?? user == null;
  await rescheduleGardenReminders(
    scheduler: ref.read(gardenSchedulerProvider),
    zone: zone,
    userId: user?.id,
    isGuest: isGuest,
  );
  await syncGardenAfterLocalChange();
}

List<Map<String, dynamic>> _localPlantRecords(List<Map<String, dynamic>> rows) {
  return rows
      .map((row) => {
            'id': row['id'],
            'plant_id': row['plantId'] ?? row['plant_id'],
            'status': row['status'],
            'planted_date': row['plantedDate'] ?? row['planted_date'],
            'custom_name': row['customName'] ?? row['custom_name'],
            'plants': row['plants'],
          })
      .toList();
}

// ── Gardens ───────────────────────────────────────────────

@riverpod
Future<List<Garden>> gardens(GardensRef ref) async {
    final store = ref.read(localGardenStoreProvider);
    return store.gardens();
}

@riverpod
class GardenNotifier extends _$GardenNotifier {
  @override
  Future<List<Garden>> build() => ref.watch(gardensProvider.future);

  Future<void> createGarden({
    required String name,
    required String emoji,
    String? zip,
    String? zone,
    String? location,
    String? coverPhotoUrl,
  }) async {
    final store = ref.read(localGardenStoreProvider);
    await store.createGarden(
      name: name,
      emoji: emoji,
      zip: zip,
      zone: zone,
      location: location,
      coverPhotoUrl: coverPhotoUrl,
    );

    await _afterGardenChange(ref);

    ref.invalidateSelf();
    ref.invalidate(gardensProvider);
  }

  Future<void> updateGarden({
    required String gardenId,
    required String name,
  }) async {
    final store = ref.read(localGardenStoreProvider);
    await store.updateGarden(gardenId: gardenId, name: name);
    await syncGardenAfterLocalChange();

    ref.invalidateSelf();
    ref.invalidate(gardensProvider);
  }

  Future<void> deleteGarden(String id) async {
    final store = ref.read(localGardenStoreProvider);
    await store.deleteGarden(id);
    await GardenSyncService().rememberDelete(pendingGardenDeletesKey, id);
    await _afterGardenChange(ref);
    ref.invalidateSelf();
    ref.invalidate(gardensProvider);
    ref.invalidate(journalEntriesProvider(id));
    ref.invalidate(gardenPlantIdsProvider(id));
    ref.invalidate(gardenPlantRecordsProvider(id));
  }
}

// ── Journal Entries ───────────────────────────────────────

@riverpod
Future<List<JournalEntry>> journalEntries(
  JournalEntriesRef ref,
  String gardenId,
) async {
  final store = ref.read(localGardenStoreProvider);
  return store.journalEntries(gardenId);
}

@riverpod
class JournalNotifier extends _$JournalNotifier {
  @override
  Future<List<JournalEntry>> build(String gardenId) =>
      ref.watch(journalEntriesProvider(gardenId).future);

  Future<void> addEntry({
    required String gardenId,
    String? plantId,
    required DateTime entryDate,
    String? note,
    int? wateringMl,
    String? photoUrl,
    List<String> tags = const [],
  }) async {
    final store = ref.read(localGardenStoreProvider);
    await store.addJournalEntry(
      gardenId: gardenId,
      plantId: plantId,
      entryDate: entryDate,
      note: note,
      wateringMl: wateringMl,
      photoUrl: photoUrl,
      tags: tags,
    );
    await syncGardenAfterLocalChange();

    ref.invalidateSelf();
    ref.invalidate(journalEntriesProvider(gardenId));
  }

  Future<void> deleteEntry(String id, String gardenId) async {
    final store = ref.read(localGardenStoreProvider);
    await store.deleteJournalEntry(id);
    await GardenSyncService().rememberDelete(pendingJournalDeletesKey, id);
    await syncGardenAfterLocalChange();
    ref.invalidateSelf();
    ref.invalidate(journalEntriesProvider(gardenId));
  }
}

// ── Garden Plants ─────────────────────────────────────────

@riverpod
Future<List<String>> gardenPlantIds(
  GardenPlantIdsRef ref,
  String gardenId,
) async {
  final store = ref.read(localGardenStoreProvider);
  return store.gardenPlantIds(gardenId);
}

@riverpod
Future<List<Map<String, dynamic>>> gardenPlantRecords(
  GardenPlantRecordsRef ref,
  String gardenId,
) async {
  final store = ref.read(localGardenStoreProvider);
  return _localPlantRecords(await store.gardenPlants(gardenId));
}

@riverpod
class GardenPlantNotifier extends _$GardenPlantNotifier {
  @override
  Future<List<String>> build(String gardenId) =>
      ref.watch(gardenPlantIdsProvider(gardenId).future);

  Future<void> addPlant(String plantId) async {
    final store = ref.read(localGardenStoreProvider);
    Future<void> addLocal() async {
      final plant = await ref.read(plantServiceProvider).getPlant(plantId);
      await store.addPlant(
        gardenId: gardenId,
        plantId: plantId,
        commonName: plant.commonName,
        latinName: plant.latinName,
        emoji: plant.emoji,
      );
    }

    await addLocal();

    await _afterGardenChange(ref);

    ref.invalidateSelf();
    ref.invalidate(gardenPlantIdsProvider(gardenId));
    ref.invalidate(gardenPlantRecordsProvider(gardenId));
  }

  Future<void> removePlant(String plantId) async {
    final store = ref.read(localGardenStoreProvider);
    final existing = await store.gardenPlants(gardenId);
    for (final row in existing) {
      if (row['plantId'] == plantId || row['plant_id'] == plantId) {
        final id = row['id'] as String?;
        if (id != null) {
          await GardenSyncService().rememberDelete(pendingPlantDeletesKey, id);
        }
      }
    }
    await store.removePlant(gardenId: gardenId, plantId: plantId);
    await _afterGardenChange(ref);
    ref.invalidateSelf();
    ref.invalidate(gardenPlantIdsProvider(gardenId));
    ref.invalidate(gardenPlantRecordsProvider(gardenId));
  }
}
