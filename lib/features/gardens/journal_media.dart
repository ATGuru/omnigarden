import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Journal entries store one photo URL, or a JSON list when several photos
/// are attached. Older entries keep a plain URL string.
List<String> journalPhotoUrls(String? photoUrl) {
  if (photoUrl == null) return const [];
  final trimmed = photoUrl.trim();
  if (trimmed.isEmpty) return const [];
  if (trimmed.startsWith('[')) {
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded
            .map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList();
      }
    } catch (_) {
      return [trimmed];
    }
  }
  return [trimmed];
}

String? encodeJournalPhotos(List<String> urls) {
  final cleaned = urls.map((url) => url.trim()).where((url) => url.isNotEmpty).toList();
  if (cleaned.isEmpty) return null;
  if (cleaned.length == 1) return cleaned.first;
  return jsonEncode(cleaned);
}

bool isVideoPath(String url) {
  final lower = url.toLowerCase();
  return lower.contains('.mp4') || lower.contains('.mov') || lower.contains('.avi');
}

bool isRemoteMedia(String url) =>
    url.startsWith('http://') || url.startsWith('https://');

Widget journalMediaImage(
  String url, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
}) {
  if (isVideoPath(url)) {
    return Container(
      width: width ?? double.infinity,
      height: height ?? 220,
      color: Colors.black,
      child: const Center(
        child: Icon(Icons.play_circle_fill, color: AppColors.leaf, size: 64),
      ),
    );
  }

  Widget fallback() => Container(
        width: width ?? double.infinity,
        height: height ?? 220,
        color: AppColors.surfaceDark,
        child: const Center(child: Text('📷', style: TextStyle(fontSize: 40))),
      );

  if (isRemoteMedia(url)) {
    return Image.network(
      url,
      width: width ?? double.infinity,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback(),
    );
  }

  final file = File(url);
  return Image.file(
    file,
    width: width ?? double.infinity,
    height: height,
    fit: fit,
    errorBuilder: (_, __, ___) => fallback(),
  );
}
