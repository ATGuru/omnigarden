import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/utils/local_garden_store.dart';
import '../../shared/utils/supabase_service.dart';
import '../auth/providers/auth_provider.dart';
import '../plants/models/plant.dart';
import 'frost_dates.dart';
import 'garden_task_store.dart';
import 'garden_tasks.dart';

final _client = Supabase.instance.client;

Future<List<GardenTaskPlant>> loadGardenTaskPlants(Ref ref) async {
  final frost = await ref.read(frostDatesProvider.future);
  final userZone =
      ref.read(authStateNotifierProvider).value?.zone ?? frost.zone;
  if (userZone.isEmpty) return [];
  final plants = <GardenTaskPlant>[];

  Future<void> addPlant({
    required String gardenId,
    required String gardenName,
    required String gardenEmoji,
    required String gardenPlantId,
    required String plantId,
    String? customName,
  }) async {
    Plant plant;
    try {
      plant = await ref.read(plantServiceProvider).getPlant(plantId);
    } catch (_) {
      return;
    }
    plants.add(
      GardenTaskPlant(
        gardenId: gardenId,
        gardenName: gardenName,
        gardenEmoji: gardenEmoji,
        gardenPlantId: gardenPlantId,
        plantId: plantId,
        displayName: (customName != null && customName.trim().isNotEmpty)
            ? customName
            : plant.commonName,
        emoji: plant.emoji,
        calendar: calendarWithFrost(
          plant: plant,
          zone: userZone,
          userZone: userZone,
          frost: frost,
        ),
      ),
    );
  }

  var loadedRemote = false;
  final userId = _client.auth.currentUser?.id;
  if (userId != null) {
    try {
      final gardens = await _client
          .from('gardens')
          .select('id, name, emoji')
          .eq('user_id', userId);
      for (final garden in gardens as List) {
        final gardenId = garden['id'] as String;
        final records = await _client
            .from('garden_plants')
            .select('id, plant_id, custom_name')
            .eq('garden_id', gardenId);
        for (final row in records as List) {
          await addPlant(
            gardenId: gardenId,
            gardenName: garden['name'] as String? ?? 'Garden',
            gardenEmoji: garden['emoji'] as String? ?? '🌿',
            gardenPlantId: row['id'] as String,
            plantId: row['plant_id'] as String,
            customName: row['custom_name'] as String?,
          );
        }
      }
      loadedRemote = (gardens as List).isNotEmpty;
    } catch (_) {
      loadedRemote = false;
    }
  }

  if (!loadedRemote) {
    plants.clear();
    final store = ref.read(localGardenStoreProvider);
    final gardens = await store.gardens();
    for (final garden in gardens) {
      final records = await store.gardenPlants(garden.id);
      for (final row in records) {
        await addPlant(
          gardenId: garden.id,
          gardenName: garden.name,
          gardenEmoji: garden.emoji,
          gardenPlantId: row['id'] as String,
          plantId: (row['plantId'] ?? row['plant_id']) as String,
          customName: row['customName'] as String? ?? row['custom_name'] as String?,
        );
      }
    }
  }

  return plants;
}

final gardenTaskPlantsProvider = FutureProvider<List<GardenTaskPlant>>((ref) {
  return loadGardenTaskPlants(ref);
});

final completedGardenTaskIdsProvider = FutureProvider<Set<String>>((ref) async {
  final store = ref.read(localGardenStoreProvider);
  return ref.read(gardenTaskStoreProvider).pruneToLiveGardens(store);
});
