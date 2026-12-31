import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';

const journalPhotosBucket = 'journal-photos';

final _signedJournalUrls = <String, _SignedJournalUrl>{};

class _SignedJournalUrl {
  const _SignedJournalUrl(this.url, this.expiresAt);
  final String url;
  final DateTime expiresAt;
}

/// Object path inside journal-photos, from a stored public URL, signed URL,
/// or a bare `<user id>/...` path. Local file paths return null.
String? journalPhotoObjectPath(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.startsWith('/')) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    final segments = uri.pathSegments;
    final bucketIndex = segments.indexOf(journalPhotosBucket);
    if (bucketIndex < 0 || bucketIndex >= segments.length - 1) return null;
    final path = segments.sublist(bucketIndex + 1).join('/');
    return path.isEmpty ? null : path;
  }

  if (trimmed.contains('/')) return trimmed;
  return null;
}

/// Turns a stored journal photo reference into a URL the phone can open.
/// Private bucket files use a short-lived signed URL. Local files stay as-is.
Future<String> resolveJournalMediaUrl(String value) async {
  final path = journalPhotoObjectPath(value);
  if (path == null) return value;

  final cached = _signedJournalUrls[path];
  if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
    return cached.url;
  }

  final client = Supabase.instance.client;
  if (client.auth.currentSession == null) return value;

  final signed = await client.storage
      .from(journalPhotosBucket)
      .createSignedUrl(path, 60 * 60);
  _signedJournalUrls[path] = _SignedJournalUrl(
    signed,
    DateTime.now().add(const Duration(minutes: 50)),
  );
  return signed;
}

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

  if (isRemoteMedia(url) || journalPhotoObjectPath(url) != null) {
    return _SignedJournalImage(
      url: url,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      fallback: fallback,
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

class _SignedJournalImage extends StatefulWidget {
  const _SignedJournalImage({
    required this.url,
    required this.fit,
    required this.cacheWidth,
    required this.fallback,
    this.width,
    this.height,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int cacheWidth;
  final Widget Function() fallback;

  @override
  State<_SignedJournalImage> createState() => _SignedJournalImageState();
}

class _SignedJournalImageState extends State<_SignedJournalImage> {
  late Future<String> _resolved = resolveJournalMediaUrl(widget.url);

  @override
  void didUpdateWidget(covariant _SignedJournalImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _resolved = resolveJournalMediaUrl(widget.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _resolved,
      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          if (snapshot.connectionState != ConnectionState.done) {
            return SizedBox(
              width: widget.width ?? double.infinity,
              height: widget.height ?? 220,
            );
          }
          return widget.fallback();
        }
        return Image.network(
          snapshot.data!,
          width: widget.width ?? double.infinity,
          height: widget.height,
          fit: widget.fit,
          cacheWidth: widget.cacheWidth,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => widget.fallback(),
        );
      },
    );
  }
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
