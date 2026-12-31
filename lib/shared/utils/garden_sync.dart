import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/calendar/frost_dates.dart';
import '../../features/calendar/garden_task_store.dart';
import '../../features/gardens/journal_media.dart';
import '../../features/gardens/models/garden.dart';
import '../../features/plants/custom_variety.dart';
import '../../features/plants/local_catalog.dart';
import 'cloud_errors.dart';
import 'local_garden_store.dart';
import 'pro_garden_store.dart';

const pendingGardenDeletesKey = 'pending_garden_deletes';
const pendingPlantDeletesKey = 'pending_plant_deletes';
const pendingJournalDeletesKey = 'pending_journal_deletes';
const pendingVarietyDeletesKey = 'pending_variety_deletes';
const pendingBedDeletesKey = 'pending_bed_deletes';
const pendingSeedDeletesKey = 'pending_seed_deletes';
const pendingSeasonDeletesKey = 'pending_season_deletes';
const lastCloudSyncErrorKey = 'last_cloud_sync_error';

final gardenSyncProvider = Provider<GardenSyncService>((ref) {
  return GardenSyncService();
});

final cloudSyncErrorProvider = StateProvider<String?>((ref) => null);

class GardenSyncService {
  GardenSyncService({
    LocalGardenStore? store,
    SupabaseClient? client,
  })  : _store = store ?? LocalGardenStore(),
        _client = client ?? Supabase.instance.client;

  final LocalGardenStore _store;
  final ProGardenStore _pro = ProGardenStore();
  final SupabaseClient _client;

  String? get _userId => _client.auth.currentUser?.id;

  Future<void> rememberDelete(String key, String id) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = {...?prefs.getStringList(key), id};
    await prefs.setStringList(key, ids.toList());
  }

  Future<String?> syncIfSignedIn() async {
    if (_userId == null) return null;
    try {
      await remapLocalIdsForCloud(_store);
      await _store.markGardenOwner(_userId!);
      await _pushDeletes();
      await _pushLocal();
      await _pullRemote();
      await _clearError();
      return null;
    } catch (error) {
      final message = friendlyCloudError(
        error,
        fallback: cloudUnreachableMessage,
      );
      await _saveError(message);
      return message;
    }
  }

  /// First sign-in: keep the guest garden, attach it to the account, then sync.
  Future<String?> migrateGuestGardenAndSync() async {
    final userId = _userId;
    if (userId == null) return null;
    await remapLocalIdsForCloud(_store);
    await _store.markGardenOwner(userId);
    return syncIfSignedIn();
  }

  Future<void> _pushDeletes() async {
    final prefs = await SharedPreferences.getInstance();
    Future<void> flush(String key, Future<void> Function(String id) remove) async {
      final ids = prefs.getStringList(key) ?? <String>[];
      for (final id in ids) {
        await remove(id);
      }
      await prefs.remove(key);
    }

    await flush(pendingJournalDeletesKey, (id) async {
      if (!isUuid(id)) return;
      await _client.from('journal_entries').delete().eq('id', id);
    });
    await flush(pendingPlantDeletesKey, (id) async {
      if (!isUuid(id)) return;
      await _client.from('garden_plants').delete().eq('id', id);
    });
    await flush(pendingGardenDeletesKey, (id) async {
      if (!isUuid(id)) return;
      await _client.from('gardens').delete().eq('id', id).eq('user_id', _userId!);
    });
    await flush(pendingVarietyDeletesKey, (id) async {
      await _client
          .from('custom_varieties')
          .delete()
          .eq('id', id)
          .eq('user_id', _userId!);
    });
    await flush(pendingBedDeletesKey, (id) async {
      if (!isUuid(id)) return;
      await _client.from('garden_beds').delete().eq('id', id).eq('user_id', _userId!);
    });
    await flush(pendingSeedDeletesKey, (id) async {
      if (!isUuid(id)) return;
      await _client
          .from('seed_inventory')
          .delete()
          .eq('id', id)
          .eq('user_id', _userId!);
    });
    await flush(pendingSeasonDeletesKey, (id) async {
      if (!isUuid(id)) return;
      await _client.from('past_seasons').delete().eq('id', id).eq('user_id', _userId!);
    });
  }

  Future<void> _pushLocal() async {
    final userId = _userId!;
    final prefs = await SharedPreferences.getInstance();

    await _client.from('profiles').upsert({
      'id': userId,
      'zip': prefs.getString('user_zip'),
      'zone': prefs.getString('user_zone'),
      'location': prefs.getString('user_location'),
      'frost_override_zone': prefs.getString(frostOverrideZoneKey),
      'frost_override_last': prefs.getString(frostOverrideLastKey),
      'frost_override_first': prefs.getString(frostOverrideFirstKey),
    });

    final gardens = await _store.allGardenRows();
    for (final garden in gardens) {
      final gardenId = garden['id'] as String;
      if (!isUuid(gardenId)) continue;
      final cover = await _syncMediaPath(
        garden['coverPhotoUrl'] as String?,
        gardenId: gardenId,
      );
      if (cover != garden['coverPhotoUrl']) {
        garden['coverPhotoUrl'] = cover;
      }
      await _client.from('gardens').upsert({
        'id': gardenId,
        'user_id': userId,
        'name': garden['name'],
        'emoji': garden['emoji'] ?? '🌿',
        'zip': garden['zip'],
        'zone': garden['zone'],
        'location': garden['location'],
        'cover_photo_url': cover,
        'bed_width_ft': garden['bedWidthFt'] ?? garden['bed_width_ft'],
        'bed_length_ft': garden['bedLengthFt'] ?? garden['bed_length_ft'],
        'layout_plan': garden['layoutPlan'] ?? garden['layout_plan'],
        'created_at': garden['createdAt'],
      });
    }
    await _store.replaceAllLocalData(
      gardens: gardens,
      gardenPlants: await _store.allGardenPlantRows(),
      journalEntries: await _store.allJournalRows(),
      customVarieties: await _store.allVarietyRows(),
    );

    final plants = await _store.allGardenPlantRows();
    for (final plant in plants) {
      final plantRowId = plant['id'] as String?;
      final gardenId = plant['gardenId'] as String? ?? plant['garden_id'] as String?;
      if (!isUuid(plantRowId) || !isUuid(gardenId)) continue;
      final photoUrls = <String>[];
      for (final url in List<String>.from(plant['photoUrls'] ?? plant['photo_urls'] ?? const [])) {
        final synced = await _syncMediaPath(url, gardenId: gardenId!);
        if (synced != null) photoUrls.add(synced);
      }
      plant['photoUrls'] = photoUrls;
      await _client.from('garden_plants').upsert({
        'id': plantRowId,
        'garden_id': gardenId,
        'plant_id': plant['plantId'] ?? plant['plant_id'],
        'status': plant['status'] ?? 'planning',
        'planted_date': plant['plantedDate'] ?? plant['planted_date'],
        'custom_name': plant['customName'] ?? plant['custom_name'],
        'notes': plant['notes'],
        'photo_urls': photoUrls,
      });
    }

    final journal = await _store.allJournalRows();
    for (final entry in journal) {
      final entryId = entry['id'] as String?;
      final gardenId = entry['gardenId'] as String?;
      if (!isUuid(entryId) || !isUuid(gardenId)) continue;
      final urls = journalPhotoUrls(entry['photoUrl'] as String?);
      final syncedUrls = <String>[];
      for (final url in urls) {
        final synced = await _syncMediaPath(url, gardenId: gardenId!);
        if (synced != null) syncedUrls.add(synced);
      }
      final encoded = encodeJournalPhotos(syncedUrls);
      entry['photoUrl'] = encoded;
      await _client.from('journal_entries').upsert({
        'id': entryId,
        'garden_id': gardenId,
        'plant_id': entry['plantId'],
        'entry_date': (entry['entryDate'] as String?)?.split('T').first,
        'note': entry['note'],
        'watering_ml': entry['wateringMl'],
        'photo_url': encoded,
        'tags': entry['tags'] ?? <String>[],
        'created_at': entry['createdAt'],
      });
    }

    await _store.replaceAllLocalData(
      gardens: await _store.allGardenRows(),
      gardenPlants: plants,
      journalEntries: journal,
      customVarieties: await _store.allVarietyRows(),
    );

    final varieties = await _store.customVarieties();
    for (final variety in varieties) {
      await _client.from('custom_varieties').upsert({
        'id': variety.id,
        'user_id': userId,
        'name': variety.name,
        'based_on_plant_id': variety.basedOnPlantId,
        'latin_name': variety.latinName,
        'emoji': variety.emoji,
        'category': variety.category,
        'sun_requirement': variety.sunRequirement,
        'water_needs': variety.waterNeeds,
        'mature_height': variety.matureHeight,
        'days_to_maturity': variety.daysToMaturity,
        'notes': variety.notes,
        'calendar_by_zone': variety.toJson()['calendarByZone'],
      });
    }

    final completed = prefs.getStringList(completedGardenTasksKey) ?? <String>[];
    if (completed.isNotEmpty) {
      await _client.from('garden_task_completions').upsert([
        for (final taskId in completed)
          {
            'user_id': userId,
            'task_id': taskId,
            'done': true,
          },
      ]);
    }

    final beds = await _pro.allBeds();
    for (final bed in beds) {
      final bedId = bed['id'] as String?;
      final gardenId = bed['gardenId'] as String?;
      if (!isUuid(bedId) || !isUuid(gardenId)) continue;
      await _client.from('garden_beds').upsert({
        'id': bedId,
        'user_id': userId,
        'garden_id': gardenId,
        'name': bed['name'] ?? 'Bed',
        'width_ft': bed['widthFt'],
        'length_ft': bed['lengthFt'],
        'layout_mode': bed['layoutMode'] ?? 'grid',
        'row_count': bed['rowCount'] ?? 1,
        'placements': bed['placements'] ?? <Map<String, dynamic>>[],
      });
    }

    final seeds = await _pro.allSeedRows();
    for (final seed in seeds) {
      final seedId = seed['id'] as String?;
      if (!isUuid(seedId)) continue;
      await _client.from('seed_inventory').upsert({
        'id': seedId,
        'user_id': userId,
        'variety_name': seed['varietyName'] ?? seed['variety_name'],
        'plant_id': seed['plantId'] ?? seed['plant_id'],
        'quantity': seed['quantity'] ?? 0,
        'source': seed['source'],
        'packed_year': seed['packedYear'] ?? seed['packed_year'],
        'packed_date': seed['packedDate'] ?? seed['packed_date'],
        'notes': seed['notes'],
      });
    }

    final seasons = await _pro.allSeasons();
    for (final season in seasons) {
      final seasonId = season['id'] as String?;
      if (!isUuid(seasonId)) continue;
      await _client.from('past_seasons').upsert({
        'id': seasonId,
        'user_id': userId,
        'name': season['name'] ?? 'Season',
        'year': season['year'],
        'archived_at': season['archivedAt'] ?? season['archived_at'],
        'snapshot': {
          'gardens': season['gardens'] ?? [],
          'gardenPlants': season['gardenPlants'] ?? [],
          'journalEntries': season['journalEntries'] ?? [],
          'harvestNotes': season['harvestNotes'] ?? [],
        },
      });
    }
  }

  Future<void> _pullRemote() async {
    final userId = _userId!;
    final prefs = await SharedPreferences.getInstance();

    final profile = await _client
        .from('profiles')
        .select(
          'zip, zone, location, frost_override_zone, frost_override_last, frost_override_first',
        )
        .eq('id', userId)
        .maybeSingle();
    if (profile != null) {
      final zip = profile['zip'] as String?;
      final zone = profile['zone'] as String?;
      final location = profile['location'] as String?;
      if (zip != null && zip.isNotEmpty) await prefs.setString('user_zip', zip);
      if (zone != null && zone.isNotEmpty) await prefs.setString('user_zone', zone);
      if (location != null && location.isNotEmpty) {
        await prefs.setString('user_location', location);
      }
      final frostZone = profile['frost_override_zone'] as String?;
      final frostLast = profile['frost_override_last'] as String?;
      final frostFirst = profile['frost_override_first'] as String?;
      if (frostZone != null) {
        await prefs.setString(frostOverrideZoneKey, frostZone);
      }
      if (frostLast != null) {
        await prefs.setString(frostOverrideLastKey, frostLast);
      }
      if (frostFirst != null) {
        await prefs.setString(frostOverrideFirstKey, frostFirst);
      }
    }

    final remoteGardens = List<Map<String, dynamic>>.from(
      await _client.from('gardens').select().eq('user_id', userId) as List,
    );
    final localGardens = await _store.allGardenRows();
    final gardensById = {
      for (final row in localGardens) row['id'] as String: row,
    };
    for (final remote in remoteGardens) {
      final id = remote['id'] as String;
      gardensById[id] = {
        ...?gardensById[id],
        'id': id,
        'userId': remote['user_id'],
        'name': remote['name'],
        'emoji': remote['emoji'] ?? '🌿',
        'zip': remote['zip'],
        'zone': remote['zone'],
        'location': remote['location'],
        'coverPhotoUrl': remote['cover_photo_url'],
        'createdAt': remote['created_at'],
        'bedWidthFt': remote['bed_width_ft'],
        'bedLengthFt': remote['bed_length_ft'],
        'layoutPlan': remote['layout_plan'],
      };
    }

    final gardenIds = gardensById.keys.toList();
    final remoteVarieties = List<Map<String, dynamic>>.from(
      await _client.from('custom_varieties').select().eq('user_id', userId) as List,
    );
    final localPlants = await _store.allGardenPlantRows();
    final plantsById = {
      for (final row in localPlants) row['id'] as String: row,
    };
    if (gardenIds.isNotEmpty) {
      final remotePlants = List<Map<String, dynamic>>.from(
        await _client
            .from('garden_plants')
            .select()
            .inFilter('garden_id', gardenIds) as List,
      );
      final plantLookup = await _plantDisplayLookup(
        remotePlants
            .map((row) => row['plant_id']?.toString())
            .whereType<String>()
            .toSet(),
        remoteVarieties,
      );
      for (final remote in remotePlants) {
        final id = remote['id'] as String;
        final plantId = remote['plant_id']?.toString();
        final existingPlant = plantsById[id]?['plants'];
        plantsById[id] = {
          ...?plantsById[id],
          'id': id,
          'gardenId': remote['garden_id'],
          'plantId': plantId,
          'status': remote['status'] ?? 'planning',
          'plantedDate': remote['planted_date'],
          'customName': remote['custom_name'],
          'notes': remote['notes'],
          'photoUrls': List<String>.from(remote['photo_urls'] ?? const []),
          'plants': _resolvedPlantDisplay(
            plantId: plantId,
            customName: remote['custom_name'] as String?,
            existing: existingPlant is Map
                ? Map<String, dynamic>.from(existingPlant)
                : null,
            lookup: plantLookup,
          ),
        };
      }
    }

    final localJournal = await _store.allJournalRows();
    final journalById = {
      for (final row in localJournal) row['id'] as String: row,
    };
    if (gardenIds.isNotEmpty) {
      final remoteJournal = List<Map<String, dynamic>>.from(
        await _client
            .from('journal_entries')
            .select()
            .inFilter('garden_id', gardenIds) as List,
      );
      for (final remote in remoteJournal) {
        final id = remote['id'] as String;
        journalById[id] = JournalEntry(
          id: id,
          gardenId: remote['garden_id'] as String,
          plantId: remote['plant_id']?.toString(),
          entryDate: DateTime.parse(remote['entry_date'] as String),
          note: remote['note'] as String?,
          wateringMl: remote['watering_ml'] as int?,
          photoUrl: remote['photo_url'] as String?,
          tags: List<String>.from(remote['tags'] ?? const []),
          createdAt: DateTime.tryParse(remote['created_at'] ?? ''),
        ).toJson();
      }
    }

    final varietiesById = {
      for (final row in await _store.allVarietyRows()) row['id'] as String: row,
    };
    for (final remote in remoteVarieties) {
      varietiesById[remote['id'] as String] = CustomVariety(
        id: remote['id'] as String,
        name: remote['name'] as String,
        basedOnPlantId: remote['based_on_plant_id'] as String?,
        latinName: remote['latin_name'] as String? ?? '',
        emoji: remote['emoji'] as String? ?? '🌱',
        category: remote['category'] as String? ?? '',
        sunRequirement: remote['sun_requirement'] as String? ?? 'Full Sun',
        waterNeeds: remote['water_needs'] as String? ?? 'Medium',
        matureHeight: remote['mature_height'] as String? ?? 'Varies',
        daysToMaturity: (remote['days_to_maturity'] as num?)?.toInt() ?? 60,
        notes: remote['notes'] as String?,
        calendarByZone: const {},
      ).toJson()
        ..['calendarByZone'] = remote['calendar_by_zone'] ?? {};
    }

    await _store.replaceAllLocalData(
      gardens: gardensById.values.toList(),
      gardenPlants: plantsById.values.toList(),
      journalEntries: journalById.values.toList(),
      customVarieties: varietiesById.values.toList(),
    );

    final remoteTasks = List<Map<String, dynamic>>.from(
      await _client
          .from('garden_task_completions')
          .select('task_id, done')
          .eq('user_id', userId) as List,
    );
    final completed = {
      ...?prefs.getStringList(completedGardenTasksKey),
      for (final row in remoteTasks)
        if (row['done'] == true) row['task_id'] as String,
    };
    await prefs.setStringList(
      completedGardenTasksKey,
      completed.toList()..sort(),
    );

    final remoteBeds = List<Map<String, dynamic>>.from(
      await _client.from('garden_beds').select().eq('user_id', userId) as List,
    );
    final bedsById = {
      for (final row in await _pro.allBeds()) row['id'] as String: row,
    };
    for (final remote in remoteBeds) {
      final id = remote['id'] as String;
      bedsById[id] = {
        'id': id,
        'gardenId': remote['garden_id'],
        'name': remote['name'] ?? 'Bed',
        'widthFt': remote['width_ft'],
        'lengthFt': remote['length_ft'],
        'layoutMode': remote['layout_mode'] ?? 'grid',
        'rowCount': remote['row_count'] ?? 1,
        'placements': remote['placements'] ?? [],
      };
    }

    final remoteSeeds = List<Map<String, dynamic>>.from(
      await _client.from('seed_inventory').select().eq('user_id', userId) as List,
    );
    final seedsById = {
      for (final row in await _pro.allSeedRows()) row['id'] as String: row,
    };
    for (final remote in remoteSeeds) {
      seedsById[remote['id'] as String] = {
        'id': remote['id'],
        'varietyName': remote['variety_name'],
        'plantId': remote['plant_id'],
        'quantity': remote['quantity'] ?? 0,
        'source': remote['source'],
        'packedYear': remote['packed_year'],
        'packedDate': remote['packed_date'],
        'notes': remote['notes'],
      };
    }

    final remoteSeasons = List<Map<String, dynamic>>.from(
      await _client.from('past_seasons').select().eq('user_id', userId) as List,
    );
    final seasonsById = {
      for (final row in await _pro.allSeasons()) row['id'] as String: row,
    };
    for (final remote in remoteSeasons) {
      final snapshot = remote['snapshot'];
      final snap = snapshot is Map
          ? Map<String, dynamic>.from(snapshot)
          : <String, dynamic>{};
      seasonsById[remote['id'] as String] = {
        'id': remote['id'],
        'name': remote['name'],
        'year': remote['year'],
        'archivedAt': remote['archived_at'],
        'gardens': snap['gardens'] ?? [],
        'gardenPlants': snap['gardenPlants'] ?? [],
        'journalEntries': snap['journalEntries'] ?? [],
        'harvestNotes': snap['harvestNotes'] ?? [],
      };
    }

    await _pro.replaceAll(
      beds: bedsById.values.toList(),
      seeds: seedsById.values.toList(),
      seasons: seasonsById.values.toList(),
    );
  }

  Future<Map<String, Map<String, dynamic>>> _plantDisplayLookup(
    Set<String> plantIds,
    List<Map<String, dynamic>> remoteVarieties,
  ) async {
    final lookup = <String, Map<String, dynamic>>{};
    for (final id in plantIds) {
      final local = localCatalogPlantById(id);
      if (local != null) {
        lookup[id] = {
          'id': local.id,
          'common_name': local.commonName,
          'latin_name': local.latinName,
          'emoji': local.emoji,
        };
      }
    }
    for (final variety in remoteVarieties) {
      final id = variety['id'] as String?;
      if (id == null) continue;
      lookup[id] = {
        'id': id,
        'common_name': variety['name'] ?? 'Plant',
        'latin_name': variety['latin_name'] ?? '',
        'emoji': variety['emoji'] ?? '🌱',
      };
    }
    final missing = plantIds
        .where((id) => !lookup.containsKey(id) && isUuid(id))
        .toList();
    if (missing.isEmpty) return lookup;
    try {
      final rows = List<Map<String, dynamic>>.from(
        await _client
            .from('plants')
            .select('id, common_name, latin_name, emoji')
            .inFilter('id', missing) as List,
      );
      for (final row in rows) {
        final id = row['id'] as String?;
        if (id == null) continue;
        lookup[id] = {
          'id': id,
          'common_name': row['common_name'] ?? 'Plant',
          'latin_name': row['latin_name'] ?? '',
          'emoji': row['emoji'] ?? '🌱',
        };
      }
    } catch (_) {}
    return lookup;
  }

  Map<String, dynamic> _resolvedPlantDisplay({
    required String? plantId,
    required String? customName,
    required Map<String, dynamic>? existing,
    required Map<String, Map<String, dynamic>> lookup,
  }) {
    final lookedUp = plantId == null ? null : lookup[plantId];
    final existingName = existing?['common_name']?.toString();
    if (existingName != null &&
        existingName.isNotEmpty &&
        existingName != 'Plant') {
      return existing!;
    }
    if (lookedUp != null) return lookedUp;
    return {
      'id': plantId,
      'common_name': (customName != null && customName.isNotEmpty)
          ? customName
          : 'Plant',
      'latin_name': '',
      'emoji': '🌱',
    };
  }

  Future<String?> _syncMediaPath(String? path, {required String gardenId}) async {
    if (path == null) return null;
    final trimmed = path.trim();
    if (trimmed.isEmpty) return null;
    if (isRemoteMedia(trimmed)) return trimmed;
    final file = File(trimmed);
    if (!await file.exists()) return trimmed;
    final userId = _userId;
    if (userId == null) return trimmed;
    try {
      final ext = trimmed.split('.').last;
      final objectPath =
          '$userId/$gardenId/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await _client.storage.from('journal-photos').upload(
            objectPath,
            file,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
          );
      return _client.storage.from('journal-photos').getPublicUrl(objectPath);
    } catch (_) {
      return trimmed;
    }
  }

  Future<void> _saveError(String message) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(lastCloudSyncErrorKey, message);
  }

  Future<void> _clearError() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(lastCloudSyncErrorKey);
  }
}

Future<void> syncGardenAfterLocalChange() async {
  try {
    await GardenSyncService().syncIfSignedIn();
  } catch (_) {}
}
