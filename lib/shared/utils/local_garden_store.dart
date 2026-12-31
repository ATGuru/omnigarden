import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../features/gardens/models/garden.dart';
import '../../features/plants/custom_variety.dart';
import 'pro_garden_store.dart';

const localGardensKey = 'local_gardens';
const localGardenPlantsKey = 'local_garden_plants';
const localJournalKey = 'local_journal_entries';
const localVarietiesKey = 'local_custom_varieties';
const guestUserId = 'guest-local';

const _gardensKey = localGardensKey;
const _gardenPlantsKey = localGardenPlantsKey;
const _journalKey = localJournalKey;
const _varietiesKey = localVarietiesKey;

final localGardenStoreProvider = Provider<LocalGardenStore>((ref) {
  return LocalGardenStore();
});

class LocalGardenStore {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    final prefs = await _prefs;
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> rows) async {
    final prefs = await _prefs;
    await prefs.setString(key, jsonEncode(rows));
  }

  String newId() => const Uuid().v4();

  Future<List<Garden>> gardens() async {
    final rows = await _readList(_gardensKey);
    return rows.map(Garden.fromJson).toList();
  }

  Future<Garden> createGarden({
    required String name,
    required String emoji,
    String? zip,
    String? zone,
    String? location,
    String? coverPhotoUrl,
  }) async {
    final garden = Garden(
      id: newId(),
      userId: guestUserId,
      name: name,
      emoji: emoji,
      zip: zip,
      zone: zone,
      location: location,
      coverPhotoUrl: coverPhotoUrl,
      createdAt: DateTime.now(),
    );
    final rows = await _readList(_gardensKey);
    rows.add(garden.toJson());
    await _writeList(_gardensKey, rows);
    return garden;
  }

  Future<void> updateGarden({required String gardenId, required String name}) async {
    final rows = await _readList(_gardensKey);
    for (final row in rows) {
      if (row['id'] == gardenId) {
        row['name'] = name;
      }
    }
    await _writeList(_gardensKey, rows);
  }

  Future<void> deleteGarden(String gardenId) async {
    final gardens = await _readList(_gardensKey)
      ..removeWhere((row) => row['id'] == gardenId);
    await _writeList(_gardensKey, gardens);

    final plants = await _readList(_gardenPlantsKey)
      ..removeWhere((row) => row['gardenId'] == gardenId);
    await _writeList(_gardenPlantsKey, plants);

    final journal = await _readList(_journalKey)
      ..removeWhere((row) => row['gardenId'] == gardenId);
    await _writeList(_journalKey, journal);
    await ProGardenStore().deleteBedsForGarden(gardenId);
  }

  Future<List<Map<String, dynamic>>> gardenPlants(String gardenId) async {
    final rows = await _readList(_gardenPlantsKey);
    return rows.where((row) => row['gardenId'] == gardenId).toList();
  }

  Future<List<String>> gardenPlantIds(String gardenId) async {
    final plants = await gardenPlants(gardenId);
    return plants.map((row) => row['plantId'] as String).toList();
  }

  Future<Map<String, dynamic>> addPlant({
    required String gardenId,
    required String plantId,
    required String commonName,
    required String latinName,
    required String emoji,
  }) async {
    final rows = await _readList(_gardenPlantsKey);
    final existing = rows.where(
      (row) => row['gardenId'] == gardenId && row['plantId'] == plantId,
    );
    if (existing.isNotEmpty) return existing.first;

    final record = {
      'id': newId(),
      'gardenId': gardenId,
      'plantId': plantId,
      'status': 'planning',
      'plantedDate': null,
      'customName': null,
      'notes': null,
      'photoUrls': <String>[],
      'plants': {
        'id': plantId,
        'common_name': commonName,
        'latin_name': latinName,
        'emoji': emoji,
      },
    };
    rows.add(record);
    await _writeList(_gardenPlantsKey, rows);
    return record;
  }

  Future<void> removePlant({
    required String gardenId,
    required String plantId,
  }) async {
    final rows = await _readList(_gardenPlantsKey)
      ..removeWhere(
        (row) => row['gardenId'] == gardenId && row['plantId'] == plantId,
      );
    await _writeList(_gardenPlantsKey, rows);
  }

  Future<Map<String, dynamic>?> gardenPlantInstance(String gardenPlantId) async {
    final rows = await _readList(_gardenPlantsKey);
    for (final row in rows) {
      if (row['id'] == gardenPlantId) {
        return {
          'id': row['id'],
          'garden_id': row['gardenId'],
          'plant_id': row['plantId'],
          'status': row['status'] ?? 'planning',
          'planted_date': row['plantedDate'],
          'custom_name': row['customName'],
          'notes': row['notes'],
          'photo_urls': List<String>.from(row['photoUrls'] ?? const []),
        };
      }
    }
    return null;
  }

  Future<void> updateGardenPlant({
    required String gardenPlantId,
    String? notes,
    String? customName,
    String? status,
    String? plantedDate,
    List<String>? photoUrls,
  }) async {
    final rows = await _readList(_gardenPlantsKey);
    for (final row in rows) {
      if (row['id'] == gardenPlantId) {
        row['notes'] = notes;
        row['customName'] = customName;
        row['status'] = status;
        row['plantedDate'] = plantedDate;
        if (photoUrls != null) row['photoUrls'] = photoUrls;
      }
    }
    await _writeList(_gardenPlantsKey, rows);
  }

  Future<List<JournalEntry>> journalEntries(String gardenId) async {
    final rows = await _readList(_journalKey);
    final entries = rows
        .where((row) => row['gardenId'] == gardenId)
        .map(JournalEntry.fromJson)
        .toList();
    entries.sort((a, b) => b.entryDate.compareTo(a.entryDate));
    return entries;
  }

  Future<JournalEntry> addJournalEntry({
    required String gardenId,
    String? plantId,
    required DateTime entryDate,
    String? note,
    int? wateringMl,
    String? photoUrl,
    List<String> tags = const [],
  }) async {
    final entry = JournalEntry(
      id: newId(),
      gardenId: gardenId,
      plantId: plantId,
      entryDate: entryDate,
      note: note,
      wateringMl: wateringMl,
      photoUrl: photoUrl,
      tags: tags,
      createdAt: DateTime.now(),
    );
    final rows = await _readList(_journalKey);
    rows.add(entry.toJson());
    await _writeList(_journalKey, rows);
    return entry;
  }

  Future<void> deleteJournalEntry(String id) async {
    final rows = await _readList(_journalKey)..removeWhere((row) => row['id'] == id);
    await _writeList(_journalKey, rows);
  }

  Future<List<CustomVariety>> customVarieties() async {
    final rows = await _readList(_varietiesKey);
    return rows.map(CustomVariety.fromJson).toList();
  }

  Future<CustomVariety> saveCustomVariety(CustomVariety variety) async {
    final rows = await _readList(_varietiesKey);
    rows.removeWhere((row) => row['id'] == variety.id);
    rows.add(variety.toJson());
    await _writeList(_varietiesKey, rows);
    return variety;
  }

  Future<void> deleteCustomVariety(String id) async {
    final rows = await _readList(_varietiesKey)..removeWhere((row) => row['id'] == id);
    await _writeList(_varietiesKey, rows);
  }

  Future<CustomVariety?> customVarietyById(String id) async {
    final varieties = await customVarieties();
    for (final variety in varieties) {
      if (variety.id == id) return variety;
    }
    return null;
  }

  Future<String> persistMediaFile(File file, {required String folder}) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/omnigarden/$folder');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final ext = file.path.split('.').last;
    final dest = File('${dir.path}/${newId()}.$ext');
    await file.copy(dest.path);
    return dest.path;
  }

  Future<List<Map<String, dynamic>>> allGardenRows() => _readList(_gardensKey);

  Future<List<Map<String, dynamic>>> allGardenPlantRows() =>
      _readList(_gardenPlantsKey);

  Future<List<Map<String, dynamic>>> allJournalRows() => _readList(_journalKey);

  Future<List<Map<String, dynamic>>> allVarietyRows() =>
      _readList(_varietiesKey);

  Future<void> replaceAllLocalData({
    required List<Map<String, dynamic>> gardens,
    required List<Map<String, dynamic>> gardenPlants,
    required List<Map<String, dynamic>> journalEntries,
    required List<Map<String, dynamic>> customVarieties,
  }) async {
    await _writeList(_gardensKey, gardens);
    await _writeList(_gardenPlantsKey, gardenPlants);
    await _writeList(_journalKey, journalEntries);
    await _writeList(_varietiesKey, customVarieties);
  }

  Future<Map<String, dynamic>?> gardenRow(String gardenId) async {
    final rows = await _readList(_gardensKey);
    for (final row in rows) {
      if (row['id'] == gardenId) return row;
    }
    return null;
  }

  Future<void> updateGardenFields(
    String gardenId,
    Map<String, dynamic> fields,
  ) async {
    final rows = await _readList(_gardensKey);
    for (final row in rows) {
      if (row['id'] == gardenId) {
        row.addAll(fields);
      }
    }
    await _writeList(_gardensKey, rows);
  }

  Future<void> markGardenOwner(String userId) async {
    final rows = await _readList(_gardensKey);
    for (final row in rows) {
      row['userId'] = userId;
    }
    await _writeList(_gardensKey, rows);
  }

  Future<void> clearAllLocalGardenData() async {
    await replaceAllLocalData(
      gardens: const [],
      gardenPlants: const [],
      journalEntries: const [],
      customVarieties: const [],
    );
    await ProGardenStore().clearAll();
  }
}

final _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool isUuid(String? value) =>
    value != null && _uuidPattern.hasMatch(value);

/// Cloud garden rows use UUID ids. Older guest rows used timestamps.
/// Rewrite those ids, and every plant, journal, and task reference, before sync.
Future<void> remapLocalIdsForCloud(LocalGardenStore store) async {
  final gardens = await store.allGardenRows();
  final plants = await store.allGardenPlantRows();
  final journal = await store.allJournalRows();
  final varieties = await store.allVarietyRows();
  final idMap = <String, String>{};

  String mapped(String? id) {
    if (id == null || id.isEmpty) return id ?? '';
    if (isUuid(id)) return id;
    return idMap.putIfAbsent(id, () => const Uuid().v4());
  }

  var changed = false;
  for (final garden in gardens) {
    final oldId = garden['id'] as String?;
    final next = mapped(oldId);
    if (oldId != next) {
      garden['id'] = next;
      changed = true;
    }
  }
  for (final plant in plants) {
    final oldId = plant['id'] as String?;
    final next = mapped(oldId);
    if (oldId != next) {
      plant['id'] = next;
      changed = true;
    }
    final gardenId = plant['gardenId'] as String? ?? plant['garden_id'] as String?;
    final nextGarden = mapped(gardenId);
    if (gardenId != nextGarden) {
      plant['gardenId'] = nextGarden;
      plant['garden_id'] = nextGarden;
      changed = true;
    }
  }
  for (final entry in journal) {
    final oldId = entry['id'] as String?;
    final next = mapped(oldId);
    if (oldId != next) {
      entry['id'] = next;
      changed = true;
    }
    final gardenId = entry['gardenId'] as String?;
    final nextGarden = mapped(gardenId);
    if (gardenId != nextGarden) {
      entry['gardenId'] = nextGarden;
      changed = true;
    }
  }

  if (!changed && idMap.isEmpty) return;

  await store.replaceAllLocalData(
    gardens: gardens,
    gardenPlants: plants,
    journalEntries: journal,
    customVarieties: varieties,
  );
  await ProGardenStore().remapIds(idMap);

  if (idMap.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  final completed = prefs.getStringList('completed_garden_tasks') ?? <String>[];
  final rewritten = completed.map((taskId) {
    var next = taskId;
    idMap.forEach((oldId, newId) {
      next = next.replaceAll(oldId, newId);
    });
    return next;
  }).toList();
  await prefs.setStringList('completed_garden_tasks', rewritten);
}

List<JournalEntry> journalTimelineForPlant(
  List<JournalEntry> entries,
  String plantId,
) {
  final filtered = entries.where((entry) => entry.plantId == plantId).toList();
  filtered.sort((a, b) => a.entryDate.compareTo(b.entryDate));
  return filtered;
}

List<String> reusableJournalPhotos(List<JournalEntry> entries) {
  final seen = <String>{};
  final photos = <String>[];
  for (final entry in entries) {
    final urls = entry.photoUrl == null
        ? const <String>[]
        : _photoUrls(entry.photoUrl!);
    for (final url in urls) {
      if (seen.add(url)) photos.add(url);
    }
  }
  return photos;
}

List<String> _photoUrls(String photoUrl) {
  final trimmed = photoUrl.trim();
  if (trimmed.startsWith('[')) {
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded.map((item) => item.toString()).toList();
      }
    } catch (_) {}
  }
  return trimmed.isEmpty ? const [] : [trimmed];
}
