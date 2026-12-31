import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/gardens/journal_media.dart';
import 'local_garden_store.dart';

part 'storage_service.g.dart';

@riverpod
StorageService storageService(StorageServiceRef ref) => StorageService();

class StorageService {
  final _client = Supabase.instance.client;
  final _bucket = 'journal-photos';
  final _local = LocalGardenStore();

  Future<String> uploadJournalPhoto({
    required File file,
    required String gardenId,
  }) async {
    final userId    = _client.auth.currentUser?.id;
    if (userId == null) {
      return _local.persistMediaFile(file, folder: 'journal');
    }
    try {
      final ext      = file.path.split('.').last;
      final fileName = '${userId}/${gardenId}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await _client.storage.from(_bucket).upload(
        fileName,
        file,
        fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
      );

      return _client.storage.from(_bucket).getPublicUrl(fileName);
    } catch (_) {
      return _local.persistMediaFile(file, folder: 'journal');
    }
  }

  Future<String?> uploadGardenCoverPhoto({required File file}) async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) {
        return await _local.persistMediaFile(file, folder: 'covers');
      }
      final fileName = 'garden_cover_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final path = '$userId/gardens/$fileName';
      await Supabase.instance.client.storage
          .from('journal-photos')
          .upload(path, file);
      return Supabase.instance.client.storage
          .from('journal-photos')
          .getPublicUrl(path);
    } catch (_) {
      return null;
    }
  }

  Future<void> deletePhoto(String publicUrl) async {
    final path = journalPhotoObjectPath(publicUrl);
    if (path == null) return;
    await _client.storage.from(_bucket).remove([path]);
  }

  /// Removes every journal photo stored under the signed-in user's folder.
  Future<void> deleteAllPhotosForCurrentUser() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    final paths = await _listAll(userId);
    if (paths.isEmpty) return;
    await _client.storage.from(_bucket).remove(paths);
  }

  Future<List<String>> _listAll(String prefix) async {
    final items = await _client.storage.from(_bucket).list(path: prefix);
    final paths = <String>[];
    for (final item in items) {
      final child = '$prefix/${item.name}';
      if (item.id == null) {
        paths.addAll(await _listAll(child));
      } else {
        paths.add(child);
      }
    }
    return paths;
  }

  Future<String?> uploadJournalVideo({required File file, required String gardenId}) async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) {
        return await _local.persistMediaFile(file, folder: 'journal');
      }
      final fileName = 'video_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final path = '$userId/$gardenId/$fileName';
      await Supabase.instance.client.storage
          .from('journal-photos')
          .upload(path, file,
              fileOptions: const FileOptions(
                contentType: 'video/mp4',
                cacheControl: '3600',
              ));
      return Supabase.instance.client.storage
          .from('journal-photos')
          .getPublicUrl(path);
    } catch (_) {
      try {
        return await _local.persistMediaFile(file, folder: 'journal');
      } catch (_) {
        return null;
      }
    }
  }
}
