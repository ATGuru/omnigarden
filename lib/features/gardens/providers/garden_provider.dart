import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/garden.dart';
import '../../../shared/utils/garden_scheduler.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../../shared/utils/supabase_service.dart';
import '../../calendar/garden_task_loader.dart';
import '../../calendar/garden_task_store.dart';

part 'garden_provider.g.dart';

final _client = Supabase.instance.client;

bool _useLocalGardenStore() => _client.auth.currentUser == null;

Future<void> _afterGardenChange(Ref ref) async {
  final store = ref.read(localGardenStoreProvider);
  await ref.read(gardenTaskStoreProvider).pruneToLiveGardens(store);
  ref.invalidate(gardenTaskPlantsProvider);
  ref.invalidate(completedGardenTaskIdsProvider);

  final prefs = await SharedPreferences.getInstance();
  final zone = prefs.getString('user_zone') ?? 'Zone 6a';
  final user = Supabase.instance.client.auth.currentUser;
  final isGuest = prefs.getBool('is_guest') ?? user == null;
  await rescheduleGardenReminders(
    scheduler: ref.read(gardenSchedulerProvider),
    zone: zone,
    userId: user?.id,
    isGuest: isGuest,
  );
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
  if (_useLocalGardenStore()) {
    return await store.gardens();
  }

  try {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return await store.gardens();

    final res = await _client
        .from('gardens')
        .select('id, user_id, name, emoji, zip, zone, location, cover_photo_url, created_at')
        .eq('user_id', userId)
        .order('created_at');

    return (res as List).map((g) => Garden(
      id: g['id'],
      userId: g['user_id'],
      name: g['name'],
      emoji: g['emoji'] ?? '🌿',
      createdAt: DateTime.tryParse(g['created_at'] ?? ''),
    )).toList();
  } catch (_) {
    return store.gardens();
  }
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
    final currentUser = _client.auth.currentUser;

    if (currentUser == null) {
      await store.createGarden(
        name: name,
        emoji: emoji,
        zip: zip,
        zone: zone,
        location: location,
        coverPhotoUrl: coverPhotoUrl,
      );
    } else {
      try {
        await _client.from('gardens').insert({
          'user_id': currentUser.id,
          'name': name,
          'emoji': emoji,
          'zip': zip,
          'zone': zone,
          'location': location,
          'cover_photo_url': coverPhotoUrl,
        });
      } catch (_) {
        await store.createGarden(
          name: name,
          emoji: emoji,
          zip: zip,
          zone: zone,
          location: location,
          coverPhotoUrl: coverPhotoUrl,
        );
      }
    }

    await _afterGardenChange(ref);

    ref.invalidateSelf();
    ref.invalidate(gardensProvider);
  }

  Future<void> updateGarden({
    required String gardenId,
    required String name,
  }) async {
    final store = ref.read(localGardenStoreProvider);
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      await store.updateGarden(gardenId: gardenId, name: name);
    } else {
      try {
        await _client.from('gardens').update({
          'name': name,
        }).eq('id', gardenId);
      } catch (_) {
        await store.updateGarden(gardenId: gardenId, name: name);
      }
    }

    ref.invalidateSelf();
    ref.invalidate(gardensProvider);
  }

  Future<void> deleteGarden(String id) async {
    final store = ref.read(localGardenStoreProvider);
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      await store.deleteGarden(id);
    } else {
      try {
        await _client.from('gardens').delete().eq('id', id).eq('user_id', currentUser.id);
      } catch (_) {
        await store.deleteGarden(id);
      }
    }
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
  if (_useLocalGardenStore()) {
    return store.journalEntries(gardenId);
  }

  try {
    final res = await _client
        .from('journal_entries')
        .select()
        .eq('garden_id', gardenId)
        .order('entry_date', ascending: false);

    return (res as List).map((e) => JournalEntry(
      id: e['id'],
      gardenId: e['garden_id'],
      plantId: e['plant_id'],
      entryDate: DateTime.parse(e['entry_date']),
      note: e['note'],
      wateringMl: e['watering_ml'],
      photoUrl: e['photo_url'],
      tags: List<String>.from(e['tags'] ?? []),
      createdAt: DateTime.tryParse(e['created_at'] ?? ''),
    )).toList();
  } catch (_) {
    return store.journalEntries(gardenId);
  }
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
    if (_useLocalGardenStore()) {
      await store.addJournalEntry(
        gardenId: gardenId,
        plantId: plantId,
        entryDate: entryDate,
        note: note,
        wateringMl: wateringMl,
        photoUrl: photoUrl,
        tags: tags,
      );
    } else {
      try {
        await _client.from('journal_entries').insert({
          'garden_id': gardenId,
          'plant_id': plantId,
          'entry_date': entryDate.toIso8601String().split('T').first,
          'note': note,
          'watering_ml': wateringMl,
          'photo_url': photoUrl,
          'tags': tags,
        });
      } catch (_) {
        await store.addJournalEntry(
          gardenId: gardenId,
          plantId: plantId,
          entryDate: entryDate,
          note: note,
          wateringMl: wateringMl,
          photoUrl: photoUrl,
          tags: tags,
        );
      }
    }

    ref.invalidateSelf();
    ref.invalidate(journalEntriesProvider(gardenId));
  }

  Future<void> deleteEntry(String id, String gardenId) async {
    final store = ref.read(localGardenStoreProvider);
    if (_useLocalGardenStore()) {
      await store.deleteJournalEntry(id);
    } else {
      try {
        await _client.from('journal_entries').delete().eq('id', id);
      } catch (_) {
        await store.deleteJournalEntry(id);
      }
    }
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
  if (_useLocalGardenStore()) {
    return store.gardenPlantIds(gardenId);
  }

  try {
    final res = await _client
        .from('garden_plants')
        .select('plant_id')
        .eq('garden_id', gardenId);

    return (res as List).map((r) => r['plant_id'] as String).toList();
  } catch (_) {
    return store.gardenPlantIds(gardenId);
  }
}

@riverpod
Future<List<Map<String, dynamic>>> gardenPlantRecords(
  GardenPlantRecordsRef ref,
  String gardenId,
) async {
  final store = ref.read(localGardenStoreProvider);
  if (_useLocalGardenStore()) {
    return _localPlantRecords(await store.gardenPlants(gardenId));
  }

  try {
    final res = await _client
        .from('garden_plants')
        .select('id, plant_id, status, planted_date, custom_name, plants(id, common_name, emoji, latin_name)')
        .eq('garden_id', gardenId);
    return List<Map<String, dynamic>>.from(res);
  } catch (_) {
    return _localPlantRecords(await store.gardenPlants(gardenId));
  }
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

    if (_useLocalGardenStore()) {
      await addLocal();
    } else {
      try {
        await _client.from('garden_plants').upsert({
          'garden_id': gardenId,
          'plant_id': plantId,
        });
      } catch (_) {
        await addLocal();
      }
    }

    await _afterGardenChange(ref);

    ref.invalidateSelf();
    ref.invalidate(gardenPlantIdsProvider(gardenId));
    ref.invalidate(gardenPlantRecordsProvider(gardenId));
  }

  Future<void> removePlant(String plantId) async {
    final store = ref.read(localGardenStoreProvider);
    if (_useLocalGardenStore()) {
      await store.removePlant(gardenId: gardenId, plantId: plantId);
    } else {
      try {
        await _client
            .from('garden_plants')
            .delete()
            .eq('garden_id', gardenId)
            .eq('plant_id', plantId);
      } catch (_) {
        await store.removePlant(gardenId: gardenId, plantId: plantId);
      }
    }
    await _afterGardenChange(ref);
    ref.invalidateSelf();
    ref.invalidate(gardenPlantIdsProvider(gardenId));
    ref.invalidate(gardenPlantRecordsProvider(gardenId));
  }
}
