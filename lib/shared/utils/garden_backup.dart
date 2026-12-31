import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/calendar/frost_dates.dart';
import '../../features/calendar/garden_task_store.dart';
import '../../features/gardens/journal_media.dart';
import '../../features/settings/notification_preferences.dart';
import 'local_garden_store.dart';
import 'pro_garden_store.dart';
import '../../features/pro/pro_features.dart';

const gardenBackupFormat = 'omnigarden-backup';
const gardenBackupVersion = 2;
const gardenBackupFileName = 'omnigarden-garden-backup.zip';

class GardenBackupException implements Exception {
  GardenBackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

class GardenBackupSnapshot {
  const GardenBackupSnapshot({
    required this.manifest,
    required this.mediaFiles,
  });

  final Map<String, dynamic> manifest;
  final Map<String, Uint8List> mediaFiles;
}

/// Builds and restores a single zip of everything saved on this phone.
class GardenBackupService {
  GardenBackupService({
    LocalGardenStore? store,
    Future<Directory> Function()? documentsDirectory,
    Future<Directory> Function()? temporaryDirectory,
  })  : _store = store ?? LocalGardenStore(),
        _documentsDirectory =
            documentsDirectory ?? getApplicationDocumentsDirectory,
        _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  final LocalGardenStore _store;
  final ProGardenStore _proStore = ProGardenStore();
  final Future<Directory> Function() _documentsDirectory;
  final Future<Directory> Function() _temporaryDirectory;

  Future<File> createBackupFile() async {
    final bytes = await createBackupBytes();
    final dir = await _temporaryDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File('${dir.path}/omnigarden-garden-backup-$stamp.zip');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<Uint8List> createBackupBytes() async {
    final prefs = await SharedPreferences.getInstance();
    final gardens = await _store.allGardenRows();
    final plants = await _store.allGardenPlantRows();
    final journal = await _store.allJournalRows();
    final varieties = await _store.allVarietyRows();
    final beds = await _proStore.allBeds();
    final seeds = await _proStore.allSeedRows();
    final seasons = await _proStore.allSeasons();

    final mediaFiles = <String, Uint8List>{};
    final mediaIndex = <Map<String, dynamic>>[];
    final pathToArchive = <String, String>{};

    Future<void> collectPath(String? path) async {
      if (path == null) return;
      final trimmed = path.trim();
      if (trimmed.isEmpty || isRemoteMedia(trimmed)) return;
      if (pathToArchive.containsKey(trimmed)) return;
      final file = File(trimmed);
      if (!await file.exists()) return;
      final folder = _mediaFolderFor(trimmed);
      final name = _safeFileName(trimmed);
      var archivePath = 'media/$folder/$name';
      var n = 1;
      while (mediaFiles.containsKey(archivePath)) {
        archivePath = 'media/$folder/${n}_$name';
        n += 1;
      }
      mediaFiles[archivePath] = await file.readAsBytes();
      pathToArchive[trimmed] = archivePath;
      mediaIndex.add({
        'originalPath': trimmed,
        'archivePath': archivePath,
      });
    }

    for (final garden in gardens) {
      await collectPath(garden['coverPhotoUrl'] as String?);
    }
    for (final plant in plants) {
      final urls = plant['photoUrls'];
      if (urls is List) {
        for (final url in urls) {
          await collectPath(url?.toString());
        }
      }
    }
    for (final entry in journal) {
      for (final url in journalPhotoUrls(entry['photoUrl'] as String?)) {
        await collectPath(url);
      }
    }

    final rewrittenGardens = gardens
        .map((row) => _rewriteGarden(row, pathToArchive))
        .toList();
    final rewrittenPlants =
        plants.map((row) => _rewritePlant(row, pathToArchive)).toList();
    final rewrittenJournal =
        journal.map((row) => _rewriteJournal(row, pathToArchive)).toList();

    final manifest = <String, dynamic>{
      'format': gardenBackupFormat,
      'version': gardenBackupVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'profile': {
        'zip': prefs.getString('user_zip'),
        'zone': prefs.getString('user_zone'),
        'location': prefs.getString('user_location'),
        'isGuest': prefs.getBool('is_guest') ?? true,
        'areaSkipped': prefs.getBool('area_setup_skipped') ?? false,
      },
      'gardens': rewrittenGardens,
      'gardenPlants': rewrittenPlants,
      'journalEntries': rewrittenJournal,
      'customVarieties': varieties,
      'gardenBeds': beds,
      'seedInventory': seeds,
      'pastSeasons': seasons,
      'proFeaturesEnabled': prefs.getBool(proFeaturesEnabledKey) ?? true,
      'completedTaskIds':
          prefs.getStringList(completedGardenTasksKey) ?? <String>[],
      'frostOverrides': {
        'zone': prefs.getString(frostOverrideZoneKey),
        'last': prefs.getString(frostOverrideLastKey),
        'first': prefs.getString(frostOverrideFirstKey),
      },
      'reminders': {
        'indoorStart':
            prefs.getBool(NotificationPreferences.indoorStartKey) ?? true,
        'transplant':
            prefs.getBool(NotificationPreferences.transplantKey) ?? true,
        'harvest': prefs.getBool(NotificationPreferences.harvestKey) ?? true,
        'weekly': prefs.getBool(NotificationPreferences.weeklyKey) ?? true,
        'frost': prefs.getBool(NotificationPreferences.frostKey) ?? true,
      },
      'themeMode': prefs.getString('theme_mode'),
      'media': mediaIndex,
    };

    final archive = Archive();
    final manifestBytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );
    for (final entry in mediaFiles.entries) {
      archive.addFile(
        ArchiveFile(entry.key, entry.value.length, entry.value),
      );
    }

    final encoded = ZipEncoder().encode(archive);
    if (encoded.isEmpty) {
      throw GardenBackupException(
        'The backup file could not be created. Your garden was not changed.',
      );
    }
    return Uint8List.fromList(encoded);
  }

  GardenBackupSnapshot readBackupBytes(List<int> bytes) {
    if (bytes.isEmpty) {
      throw GardenBackupException(
        'That file is empty. Your current garden was not changed.',
      );
    }

    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (_) {
      throw GardenBackupException(
        'That file is not a complete OmniGarden backup. Your current garden was not changed.',
      );
    }

    ArchiveFile? manifestFile;
    final mediaFiles = <String, Uint8List>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = file.name.replaceAll('\\', '/');
      if (name.contains('..') || name.startsWith('/')) {
        throw GardenBackupException(
          'That backup file looks damaged. Your current garden was not changed.',
        );
      }
      if (name == 'manifest.json') {
        manifestFile = file;
        continue;
      }
      if (name.startsWith('media/')) {
        mediaFiles[name] = Uint8List.fromList(file.content as List<int>);
      }
    }

    if (manifestFile == null) {
      throw GardenBackupException(
        'That backup is missing its garden list. Your current garden was not changed.',
      );
    }

    Map<String, dynamic> manifest;
    try {
      final decoded = jsonDecode(utf8.decode(manifestFile.content as List<int>));
      if (decoded is! Map) {
        throw const FormatException('manifest');
      }
      manifest = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw GardenBackupException(
        'That backup is incomplete or damaged. Your current garden was not changed.',
      );
    }

    _validateManifest(manifest, mediaFiles);
    return GardenBackupSnapshot(manifest: manifest, mediaFiles: mediaFiles);
  }

  Future<GardenBackupSnapshot> readBackupFile(File file) async {
    if (!await file.exists()) {
      throw GardenBackupException(
        'That backup file could not be opened. Your current garden was not changed.',
      );
    }
    return readBackupBytes(await file.readAsBytes());
  }

  /// Restores after the file has already been validated. If writing fails,
  /// the previous phone data is put back.
  Future<void> restoreSnapshot(GardenBackupSnapshot snapshot) async {
    final previous = await _captureCurrentState();
    try {
      await _applySnapshot(snapshot);
    } catch (_) {
      await _restoreCapturedState(previous);
      throw GardenBackupException(
        'The backup could not be restored. Your current garden was left as it was.',
      );
    }
  }

  Future<void> restoreFromBytes(List<int> bytes) async {
    final snapshot = readBackupBytes(bytes);
    await restoreSnapshot(snapshot);
  }

  void _validateManifest(
    Map<String, dynamic> manifest,
    Map<String, Uint8List> mediaFiles,
  ) {
    if (manifest['format'] != gardenBackupFormat) {
      throw GardenBackupException(
        'That file is not an OmniGarden garden backup. Your current garden was not changed.',
      );
    }
    final version = manifest['version'];
    if (version is! num) {
      throw GardenBackupException(
        'That backup is missing its version number. Your current garden was not changed.',
      );
    }
    if (version.toInt() > gardenBackupVersion) {
      throw GardenBackupException(
        'This backup was made by a newer OmniGarden. Update the app, then try again. Your current garden was not changed.',
      );
    }
    if (version.toInt() < 1) {
      throw GardenBackupException(
        'That backup version cannot be read. Your current garden was not changed.',
      );
    }

    for (final key in [
      'gardens',
      'gardenPlants',
      'journalEntries',
      'customVarieties',
    ]) {
      final value = manifest[key];
      if (value is! List) {
        throw GardenBackupException(
          'That backup is incomplete. Your current garden was not changed.',
        );
      }
      for (final row in value) {
        if (row is! Map) {
          throw GardenBackupException(
            'That backup is incomplete. Your current garden was not changed.',
          );
        }
      }
    }

    final media = manifest['media'];
    if (media is! List) {
      throw GardenBackupException(
        'That backup is incomplete. Your current garden was not changed.',
      );
    }
    for (final item in media) {
      if (item is! Map) {
        throw GardenBackupException(
          'That backup is incomplete. Your current garden was not changed.',
        );
      }
      final archivePath = item['archivePath']?.toString() ?? '';
      if (archivePath.isEmpty || !mediaFiles.containsKey(archivePath)) {
        throw GardenBackupException(
          'That backup is missing a photo or video. Your current garden was not changed.',
        );
      }
    }
  }

  Future<void> _applySnapshot(GardenBackupSnapshot snapshot) async {
    final docs = await _documentsDirectory();
    final archiveToLocal = <String, String>{};

    for (final item in snapshot.manifest['media'] as List) {
      final row = Map<String, dynamic>.from(item as Map);
      final archivePath = row['archivePath'] as String;
      final bytes = snapshot.mediaFiles[archivePath]!;
      final folder = archivePath.split('/').length >= 2
          ? archivePath.split('/')[1]
          : 'journal';
      final dir = Directory('${docs.path}/omnigarden/$folder');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final dest = File('${dir.path}/${_safeFileName(archivePath)}');
      await dest.writeAsBytes(bytes, flush: true);
      archiveToLocal[archivePath] = dest.path;
    }

    List<Map<String, dynamic>> rows(String key) {
      return (snapshot.manifest[key] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    }

    final gardens =
        rows('gardens').map((row) => _rewriteGarden(row, archiveToLocal)).toList();
    final plants = rows('gardenPlants')
        .map((row) => _rewritePlant(row, archiveToLocal))
        .toList();
    final journal = rows('journalEntries')
        .map((row) => _rewriteJournal(row, archiveToLocal))
        .toList();
    final varieties = rows('customVarieties');
    List<Map<String, dynamic>> optionalRows(String key) {
      final value = snapshot.manifest[key];
      if (value is! List) return [];
      return value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }

    await _store.replaceAllLocalData(
      gardens: gardens,
      gardenPlants: plants,
      journalEntries: journal,
      customVarieties: varieties,
    );
    await _proStore.replaceAll(
      beds: optionalRows('gardenBeds'),
      seeds: optionalRows('seedInventory'),
      seasons: optionalRows('pastSeasons'),
    );

    final prefs = await SharedPreferences.getInstance();
    final profile = snapshot.manifest['profile'];
    if (profile is Map) {
      await _writeOptionalString(prefs, 'user_zip', profile['zip']);
      await _writeOptionalString(prefs, 'user_zone', profile['zone']);
      await _writeOptionalString(prefs, 'user_location', profile['location']);
      await prefs.setBool('is_guest', profile['isGuest'] != false);
      await prefs.setBool(
        'area_setup_skipped',
        profile['areaSkipped'] == true &&
            (profile['zone'] == null || profile['zone'].toString().isEmpty),
      );
    }

    final completed = snapshot.manifest['completedTaskIds'];
    if (completed is List) {
      await prefs.setStringList(
        completedGardenTasksKey,
        completed.map((id) => id.toString()).toList(),
      );
    } else {
      await prefs.remove(completedGardenTasksKey);
    }

    final frost = snapshot.manifest['frostOverrides'];
    if (frost is Map) {
      await _writeOptionalString(prefs, frostOverrideZoneKey, frost['zone']);
      await _writeOptionalString(prefs, frostOverrideLastKey, frost['last']);
      await _writeOptionalString(prefs, frostOverrideFirstKey, frost['first']);
    } else {
      await prefs.remove(frostOverrideZoneKey);
      await prefs.remove(frostOverrideLastKey);
      await prefs.remove(frostOverrideFirstKey);
    }

    final reminders = snapshot.manifest['reminders'];
    if (reminders is Map) {
      await prefs.setBool(
        NotificationPreferences.indoorStartKey,
        reminders['indoorStart'] != false,
      );
      await prefs.setBool(
        NotificationPreferences.transplantKey,
        reminders['transplant'] != false,
      );
      await prefs.setBool(
        NotificationPreferences.harvestKey,
        reminders['harvest'] != false,
      );
      await prefs.setBool(
        NotificationPreferences.weeklyKey,
        reminders['weekly'] != false,
      );
      await prefs.setBool(
        NotificationPreferences.frostKey,
        reminders['frost'] != false,
      );
    }

    if (snapshot.manifest.containsKey('proFeaturesEnabled')) {
      await prefs.setBool(
        proFeaturesEnabledKey,
        snapshot.manifest['proFeaturesEnabled'] != false,
      );
    }

    await _writeOptionalString(prefs, 'theme_mode', snapshot.manifest['themeMode']);
  }

  Future<_CapturedGardenState> _captureCurrentState() async {
    final prefs = await SharedPreferences.getInstance();
    return _CapturedGardenState(
      gardens: await _store.allGardenRows(),
      gardenPlants: await _store.allGardenPlantRows(),
      journalEntries: await _store.allJournalRows(),
      customVarieties: await _store.allVarietyRows(),
      zip: prefs.getString('user_zip'),
      zone: prefs.getString('user_zone'),
      location: prefs.getString('user_location'),
      isGuest: prefs.getBool('is_guest'),
      completedTaskIds: prefs.getStringList(completedGardenTasksKey),
      frostZone: prefs.getString(frostOverrideZoneKey),
      frostLast: prefs.getString(frostOverrideLastKey),
      frostFirst: prefs.getString(frostOverrideFirstKey),
      indoorStart: prefs.getBool(NotificationPreferences.indoorStartKey),
      transplant: prefs.getBool(NotificationPreferences.transplantKey),
      harvest: prefs.getBool(NotificationPreferences.harvestKey),
      weekly: prefs.getBool(NotificationPreferences.weeklyKey),
      frost: prefs.getBool(NotificationPreferences.frostKey),
      proFeaturesEnabled: prefs.getBool(proFeaturesEnabledKey),
      beds: await _proStore.allBeds(),
      seeds: await _proStore.allSeedRows(),
      seasons: await _proStore.allSeasons(),
      themeMode: prefs.getString('theme_mode'),
    );
  }

  Future<void> _restoreCapturedState(_CapturedGardenState previous) async {
    await _store.replaceAllLocalData(
      gardens: previous.gardens,
      gardenPlants: previous.gardenPlants,
      journalEntries: previous.journalEntries,
      customVarieties: previous.customVarieties,
    );
    await _proStore.replaceAll(
      beds: previous.beds,
      seeds: previous.seeds,
      seasons: previous.seasons,
    );
    final prefs = await SharedPreferences.getInstance();
    await _writeOptionalString(prefs, 'user_zip', previous.zip);
    await _writeOptionalString(prefs, 'user_zone', previous.zone);
    await _writeOptionalString(prefs, 'user_location', previous.location);
    if (previous.isGuest == null) {
      await prefs.remove('is_guest');
    } else {
      await prefs.setBool('is_guest', previous.isGuest!);
    }
    if (previous.completedTaskIds == null) {
      await prefs.remove(completedGardenTasksKey);
    } else {
      await prefs.setStringList(
        completedGardenTasksKey,
        previous.completedTaskIds!,
      );
    }
    await _writeOptionalString(prefs, frostOverrideZoneKey, previous.frostZone);
    await _writeOptionalString(prefs, frostOverrideLastKey, previous.frostLast);
    await _writeOptionalString(prefs, frostOverrideFirstKey, previous.frostFirst);
    await _writeOptionalBool(
      prefs,
      NotificationPreferences.indoorStartKey,
      previous.indoorStart,
    );
    await _writeOptionalBool(
      prefs,
      NotificationPreferences.transplantKey,
      previous.transplant,
    );
    await _writeOptionalBool(
      prefs,
      NotificationPreferences.harvestKey,
      previous.harvest,
    );
    await _writeOptionalBool(
      prefs,
      NotificationPreferences.weeklyKey,
      previous.weekly,
    );
    await _writeOptionalBool(
      prefs,
      NotificationPreferences.frostKey,
      previous.frost,
    );
    await _writeOptionalBool(
      prefs,
      proFeaturesEnabledKey,
      previous.proFeaturesEnabled,
    );
    await _writeOptionalString(prefs, 'theme_mode', previous.themeMode);
  }

  Map<String, dynamic> _rewriteGarden(
    Map<String, dynamic> row,
    Map<String, String> pathMap,
  ) {
    final next = Map<String, dynamic>.from(row);
    final cover = next['coverPhotoUrl'] as String?;
    if (cover != null && pathMap.containsKey(cover)) {
      next['coverPhotoUrl'] = pathMap[cover];
    }
    return next;
  }

  Map<String, dynamic> _rewritePlant(
    Map<String, dynamic> row,
    Map<String, String> pathMap,
  ) {
    final next = Map<String, dynamic>.from(row);
    final urls = next['photoUrls'];
    if (urls is List) {
      next['photoUrls'] = urls
          .map((url) => pathMap[url.toString()] ?? url.toString())
          .toList();
    }
    return next;
  }

  Map<String, dynamic> _rewriteJournal(
    Map<String, dynamic> row,
    Map<String, String> pathMap,
  ) {
    final next = Map<String, dynamic>.from(row);
    final urls = journalPhotoUrls(next['photoUrl'] as String?);
    if (urls.isEmpty) return next;
    final rewritten =
        urls.map((url) => pathMap[url] ?? url).toList();
    next['photoUrl'] = encodeJournalPhotos(rewritten);
    return next;
  }

  String _mediaFolderFor(String path) {
    final normalized = path.replaceAll('\\', '/');
    if (normalized.contains('/covers/')) return 'covers';
    return 'journal';
  }

  String _safeFileName(String path) {
    final name = path.replaceAll('\\', '/').split('/').last;
    final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? 'media.bin' : cleaned;
  }

  Future<void> _writeOptionalString(
    SharedPreferences prefs,
    String key,
    Object? value,
  ) async {
    final text = value?.toString();
    if (text == null || text.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, text);
    }
  }

  Future<void> _writeOptionalBool(
    SharedPreferences prefs,
    String key,
    bool? value,
  ) async {
    if (value == null) {
      await prefs.remove(key);
    } else {
      await prefs.setBool(key, value);
    }
  }
}

class _CapturedGardenState {
  const _CapturedGardenState({
    required this.gardens,
    required this.gardenPlants,
    required this.journalEntries,
    required this.customVarieties,
    required this.zip,
    required this.zone,
    required this.location,
    required this.isGuest,
    required this.completedTaskIds,
    required this.frostZone,
    required this.frostLast,
    required this.frostFirst,
    required this.indoorStart,
    required this.transplant,
    required this.harvest,
    required this.weekly,
    required this.frost,
    required this.proFeaturesEnabled,
    required this.beds,
    required this.seeds,
    required this.seasons,
    required this.themeMode,
  });

  final List<Map<String, dynamic>> gardens;
  final List<Map<String, dynamic>> gardenPlants;
  final List<Map<String, dynamic>> journalEntries;
  final List<Map<String, dynamic>> customVarieties;
  final String? zip;
  final String? zone;
  final String? location;
  final bool? isGuest;
  final List<String>? completedTaskIds;
  final String? frostZone;
  final String? frostLast;
  final String? frostFirst;
  final bool? indoorStart;
  final bool? transplant;
  final bool? harvest;
  final bool? weekly;
  final bool? frost;
  final bool? proFeaturesEnabled;
  final List<Map<String, dynamic>> beds;
  final List<Map<String, dynamic>> seeds;
  final List<Map<String, dynamic>> seasons;
  final String? themeMode;
}
