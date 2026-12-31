import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/utils/local_garden_store.dart';
import 'garden_tasks.dart';

const completedGardenTasksKey = 'completed_garden_tasks';

class GardenTaskStore {
  Future<Set<String>> completedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return {...?prefs.getStringList(completedGardenTasksKey)};
  }

  Future<void> setDone(String taskId, bool done) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = {...?prefs.getStringList(completedGardenTasksKey)};
    if (done) {
      ids.add(taskId);
    } else {
      ids.remove(taskId);
    }
    await prefs.setStringList(completedGardenTasksKey, ids.toList()..sort());
  }

  Future<Set<String>> pruneToLiveGardens(LocalGardenStore gardens) async {
    final liveGardens = await gardens.gardens();
    final liveGardenIds = liveGardens.map((garden) => garden.id).toSet();
    final livePlantIds = <String>{};
    for (final garden in liveGardens) {
      final plants = await gardens.gardenPlants(garden.id);
      for (final plant in plants) {
        final id = plant['id'] as String?;
        if (id != null) livePlantIds.add(id);
      }
    }

    final current = await completedIds();
    final pruned = pruneCompletedTaskIds(
      completedIds: current,
      liveGardenIds: liveGardenIds,
      liveGardenPlantIds: livePlantIds,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(completedGardenTasksKey, pruned.toList()..sort());
    return pruned;
  }
}

final gardenTaskStoreProvider = Provider<GardenTaskStore>((ref) {
  return GardenTaskStore();
});
