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

int journalImageCacheWidth({double? width, double? height}) {
  final longest = [
    if (width != null && width.isFinite) width,
    if (height != null && height.isFinite) height,
  ];
  if (longest.isEmpty) return 1080;
  final pixels = (longest.reduce((a, b) => a > b ? a : b) * 2).round();
  if (pixels < 80) return 80;
  if (pixels > 1080) return 1080;
  return pixels;
}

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

  // Decode near the on-screen size so journal typing is not blocked by
  // full-resolution photos on the UI thread.
  final cacheWidth = journalImageCacheWidth(width: width, height: height);

  if (isRemoteMedia(url)) {
    return Image.network(
      url,
      width: width ?? double.infinity,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => fallback(),
    );
  }

  final file = File(url);
  return Image.file(
    file,
    width: width ?? double.infinity,
    height: height,
    fit: fit,
    cacheWidth: cacheWidth,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, __, ___) => fallback(),
  );
}

/// Thumbnail strip used on plant timelines. Shows every photo, plus a count
/// when more than one photo is attached.
Widget journalPhotoStrip(
  List<String> photos, {
  double height = 88,
}) {
  if (photos.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 12),
          itemCount: photos.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: journalMediaImage(
              photos[i],
              width: height,
              height: height,
            ),
          ),
        ),
      ),
      if (photos.length > 1) ...[
        const SizedBox(height: 6),
        Text(
          '${photos.length} photos',
          style: const TextStyle(fontSize: 12, color: AppColors.warmGray),
        ),
      ],
    ],
  );
}
