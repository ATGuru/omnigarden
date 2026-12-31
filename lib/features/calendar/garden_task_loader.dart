import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/utils/local_garden_store.dart';
import '../../shared/utils/supabase_service.dart';
import '../auth/providers/auth_provider.dart';
import '../plants/models/plant.dart';
import 'frost_dates.dart';
import 'garden_task_store.dart';
import 'garden_tasks.dart';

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

  return plants;
}

final gardenTaskPlantsProvider = FutureProvider<List<GardenTaskPlant>>((ref) {
  return loadGardenTaskPlants(ref);
});

final completedGardenTaskIdsProvider = FutureProvider<Set<String>>((ref) async {
  final store = ref.read(localGardenStoreProvider);
  return ref.read(gardenTaskStoreProvider).pruneToLiveGardens(store);
});
