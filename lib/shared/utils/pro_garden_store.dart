import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../features/seeds/seed_inventory.dart';

const localGardenBedsKey = 'local_garden_beds';
const localSeedInventoryKey = 'local_seed_inventory';
const localPastSeasonsKey = 'local_past_seasons';

class ProGardenStore {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  String newId() => const Uuid().v4();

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

  Future<List<Map<String, dynamic>>> allBeds() => _readList(localGardenBedsKey);

  Future<List<Map<String, dynamic>>> bedsForGarden(String gardenId) async {
    final rows = await allBeds();
    return rows.where((row) => row['gardenId'] == gardenId).toList();
  }

  Future<Map<String, dynamic>> saveBed(Map<String, dynamic> bed) async {
    final rows = await allBeds();
    rows.removeWhere((row) => row['id'] == bed['id']);
    rows.add(bed);
    await _writeList(localGardenBedsKey, rows);
    return bed;
  }

  Future<void> deleteBed(String id) async {
    final rows = await allBeds()..removeWhere((row) => row['id'] == id);
    await _writeList(localGardenBedsKey, rows);
  }

  Future<void> deleteBedsForGarden(String gardenId) async {
    final rows = await allBeds()
      ..removeWhere((row) => row['gardenId'] == gardenId);
    await _writeList(localGardenBedsKey, rows);
  }

  Future<List<SeedPacket>> seeds() async {
    final rows = await _readList(localSeedInventoryKey);
    return rows.map(SeedPacket.fromJson).toList();
  }

  Future<List<Map<String, dynamic>>> allSeedRows() =>
      _readList(localSeedInventoryKey);

  Future<SeedPacket> saveSeed(SeedPacket packet) async {
    final rows = await allSeedRows();
    rows.removeWhere((row) => row['id'] == packet.id);
    rows.add(packet.toJson());
    await _writeList(localSeedInventoryKey, rows);
    return packet;
  }

  Future<void> deleteSeed(String id) async {
    final rows = await allSeedRows()..removeWhere((row) => row['id'] == id);
    await _writeList(localSeedInventoryKey, rows);
  }

  Future<List<Map<String, dynamic>>> allSeasons() =>
      _readList(localPastSeasonsKey);

  Future<Map<String, dynamic>> saveSeason(Map<String, dynamic> season) async {
    final rows = await allSeasons();
    rows.removeWhere((row) => row['id'] == season['id']);
    rows.add(season);
    await _writeList(localPastSeasonsKey, rows);
    return season;
  }

  Future<void> deleteSeason(String id) async {
    final rows = await allSeasons()..removeWhere((row) => row['id'] == id);
    await _writeList(localPastSeasonsKey, rows);
  }

  Future<void> replaceAll({
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> seeds,
    required List<Map<String, dynamic>> seasons,
  }) async {
    await _writeList(localGardenBedsKey, beds);
    await _writeList(localSeedInventoryKey, seeds);
    await _writeList(localPastSeasonsKey, seasons);
  }

  Future<void> clearAll() async {
    await replaceAll(beds: const [], seeds: const [], seasons: const []);
  }

  Future<void> remapIds(Map<String, String> idMap) async {
    if (idMap.isEmpty) return;
    String mapped(String? id) {
      if (id == null || id.isEmpty) return id ?? '';
      return idMap[id] ?? id;
    }

    final beds = await allBeds();
    for (final bed in beds) {
      bed['id'] = mapped(bed['id'] as String?);
      bed['gardenId'] = mapped(bed['gardenId'] as String?);
    }
    final seeds = await allSeedRows();
    for (final seed in seeds) {
      seed['id'] = mapped(seed['id'] as String?);
    }
    final seasons = await allSeasons();
    for (final season in seasons) {
      season['id'] = mapped(season['id'] as String?);
    }
    await replaceAll(beds: beds, seeds: seeds, seasons: seasons);
  }
}
