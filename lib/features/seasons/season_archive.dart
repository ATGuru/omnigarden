import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/utils/garden_sync.dart';
import '../../shared/utils/local_garden_store.dart';
import '../../shared/utils/pro_garden_store.dart';
import '../gardens/models/garden.dart';

List<Map<String, dynamic>> harvestNotesFrom({
  required List<Map<String, dynamic>> plants,
  required List<JournalEntry> journal,
}) {
  final notes = <Map<String, dynamic>>[];
  for (final plant in plants) {
    final status = (plant['status'] ?? '').toString();
    final plantNotes = (plant['notes'] ?? plant['customName'] ?? '').toString();
    if (status == 'harvesting' || status == 'done' || plantNotes.isNotEmpty) {
      notes.add({
        'kind': 'plant',
        'plantId': plant['plantId'] ?? plant['plant_id'],
        'name': plant['customName'] ??
            (plant['plants'] is Map
                ? (plant['plants'] as Map)['common_name']
                : null) ??
            'Plant',
        'status': status,
        'notes': plant['notes'],
      });
    }
  }
  for (final entry in journal) {
    final tags = entry.tags.map((tag) => tag.toLowerCase()).toList();
    final note = (entry.note ?? '').toLowerCase();
    if (tags.contains('harvest') || note.contains('harvest')) {
      notes.add({
        'kind': 'journal',
        'entryId': entry.id,
        'date': entry.entryDate.toIso8601String(),
        'note': entry.note,
        'plantId': entry.plantId,
      });
    }
  }
  return notes;
}

class SeasonArchiveService {
  SeasonArchiveService({
    LocalGardenStore? store,
    ProGardenStore? proStore,
  })  : _store = store ?? LocalGardenStore(),
        _pro = proStore ?? ProGardenStore();

  final LocalGardenStore _store;
  final ProGardenStore _pro;

  Future<Map<String, dynamic>> archiveCurrentSeason({
    String? name,
    bool startClean = false,
  }) async {
    final gardens = await _store.allGardenRows();
    final plants = await _store.allGardenPlantRows();
    final journalRows = await _store.allJournalRows();
    final journal = journalRows.map(JournalEntry.fromJson).toList();
    final year = DateTime.now().year;
    final season = {
      'id': _pro.newId(),
      'name': (name == null || name.trim().isEmpty) ? '$year season' : name.trim(),
      'year': year,
      'archivedAt': DateTime.now().toIso8601String(),
      'gardens': gardens,
      'gardenPlants': plants,
      'journalEntries': journalRows,
      'harvestNotes': harvestNotesFrom(plants: plants, journal: journal),
    };
    await _pro.saveSeason(season);

    if (startClean) {
      final prefs = await SharedPreferences.getInstance();
      Future<void> remember(String key, Iterable<String> ids) async {
        final next = {...?prefs.getStringList(key), ...ids};
        await prefs.setStringList(key, next.toList());
      }

      await remember(
        pendingPlantDeletesKey,
        plants.map((plant) => plant['id']?.toString()).whereType<String>(),
      );
      await remember(
        pendingJournalDeletesKey,
        journalRows.map((entry) => entry['id']?.toString()).whereType<String>(),
      );
      await _store.replaceAllLocalData(
        gardens: gardens,
        gardenPlants: const [],
        journalEntries: const [],
        customVarieties: await _store.allVarietyRows(),
      );
    }
    return season;
  }
}
