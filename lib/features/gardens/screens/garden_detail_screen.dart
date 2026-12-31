import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/og_widgets.dart';
import '../../../shared/utils/storage_service.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../garden_display.dart';
import '../journal_media.dart';
import '../models/garden.dart';
import '../providers/garden_provider.dart';
import 'garden_plan_screen.dart';
import 'garden_lunar_screen.dart';

// ── Main Screen ────────────────────────────────────────────────────

class GardenDetailScreen extends ConsumerStatefulWidget {
  const GardenDetailScreen({super.key, required this.gardenId});
  final String gardenId;

  @override
  ConsumerState<GardenDetailScreen> createState() => _GardenDetailScreenState();
}

class _GardenDetailScreenState extends ConsumerState<GardenDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  Future<void> _refresh() async {
    ref.invalidate(journalEntriesProvider(widget.gardenId));
    ref.invalidate(gardenPlantIdsProvider(widget.gardenId));
  }

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gardensAsync = ref.watch(gardenNotifierProvider);
    final gardenName = gardensAsync.maybeWhen(
      data: (gardens) => gardenDisplayName(
        gardenId: widget.gardenId,
        passedName: widget.gardenId,
        gardens: gardens,
      ),
      orElse: () => 'Garden',
    );

    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: BackButton(color: AppColors.cream),
        title: Text('Garden', style: AppTypography.displayM(color: AppColors.cream)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            color: AppColors.warmGray,
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: AppColors.terracotta,
          labelColor: AppColors.cream,
          unselectedLabelColor: AppColors.warmGray,
          tabs: const [
            Tab(text: 'Plants'),
            Tab(text: 'Journal'),
            Tab(text: 'Plan'),
            Tab(text: '🌕 Lunar'),
          ],
        ),
      ),
      floatingActionButton: AnimatedBuilder(
        animation: _tabs,
        builder: (_, __) => _tabs.index >= 2
      ? const SizedBox.shrink()
      : FloatingActionButton(
          backgroundColor: AppColors.terracotta,
          child: Icon(
            _tabs.index == 0 ? Icons.search : Icons.add,
            color: Colors.white,
          ),
          onPressed: () {
            if (_tabs.index == 0) {
              context.push('/garden-plant-search');
            } else {
              _showAddEntrySheet();
            }
          },
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _PlantsTab(
            gardenId: widget.gardenId,
            gardenName: gardenName,
            onRefresh: _refresh,
          ),
          _JournalTab(
            gardenId: widget.gardenId,
            onAddEntry: _showAddEntrySheet,
            onRefresh: _refresh,
          ),
          GardenPlanScreen(
            gardenId: widget.gardenId,
            gardenName: gardenName,
          ),
          GardenLunarScreen(gardenId: widget.gardenId),
        ],
      ),
    );
  }

  void _showAddEntrySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddEntrySheet(gardenId: widget.gardenId, ref: ref),
    );
  }
}

// ── Plants Tab ────────────────────────────────────────────

class _PlantsTab extends ConsumerWidget {
  const _PlantsTab({
    required this.gardenId,
    required this.gardenName,
    required this.onRefresh,
  });
  final String gardenId;
  final String gardenName;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plantsAsync = ref.watch(gardenPlantRecordsProvider(gardenId));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return plantsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => OGErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(gardenPlantRecordsProvider(gardenId)),
      ),
      data: (plants) => plants.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🌱', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 16),
                  Text('No plants yet',
                      style: AppTypography.displayM(color: AppColors.warmGray)),
                  const SizedBox(height: 8),
                  Text(
                    'Tap 🔍 to search and add plants\nto this garden.',
                    style: AppTypography.bodyS(),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              color: AppColors.terracotta,
              backgroundColor: AppColors.charcoal,
              onRefresh: () async => onRefresh(),
              child: ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: plants.length,
                itemBuilder: (_, i) {
                  final item  = plants[i];
                  final plant = item['plants'] as Map<String, dynamic>;
                  final status = item['status'] as String? ?? 'planning';
                  return GestureDetector(
                    onTap: () => context.push(
                      '/garden-plant/${item['id']}',
                      extra: {
                        'plantId': item['plant_id'] as String,
                        'gardenName': gardenName,
                        'gardenId': gardenId,
                      },
                    ),
                    onLongPress: () => _confirmRemove(context, ref, item['plant_id']),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                        border: Border.all(
                          color: isDark ? AppColors.borderDark : AppColors.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.fern.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                            ),
                            child: Center(
                              child: Text(
                                plant['emoji'] ?? '🌱',
                                style: const TextStyle(fontSize: 20),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  plant['common_name'],
                                  style: AppTypography.labelM(
                                    color: isDark ? AppColors.cream : AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  plant['latin_name'] ?? '',
                                  style: AppTypography.bodyS().copyWith(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (status != 'planning') ...[
                            Text(
                              _statusEmoji(status),
                              style: const TextStyle(fontSize: 16),
                            ),
                            const SizedBox(width: 6),
                          ],
                          const Icon(Icons.chevron_right,
                              color: AppColors.warmGray, size: 18),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  void _confirmRemove(BuildContext context, WidgetRef ref, String plantId) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: Text('Remove plant?', style: AppTypography.sectionTitle()),
        content: Text('This removes it from the garden but not the database.',
            style: AppTypography.bodyS()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref
                  .read(gardenPlantNotifierProvider(gardenId).notifier)
                  .removePlant(plantId);
            },
            child: const Text('Remove', style: TextStyle(color: AppColors.rust)),
          ),
        ],
      ),
    );
  }
}

String _statusEmoji(String status) {
  switch (status) {
    case 'started':    return '🌱';
    case 'growing':    return '🌿';
    case 'flowering':  return '🌸';
    case 'harvesting': return '🌾';
    case 'done':       return '✅';
    default:           return '';
  }
}

// ── Journal Tab ───────────────────────────────────────────

class _JournalTab extends ConsumerWidget {
  const _JournalTab({required this.gardenId, required this.onAddEntry, required this.onRefresh});
  final String gardenId;
  final VoidCallback onAddEntry;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(journalNotifierProvider(gardenId));

    return entriesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => OGErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(journalNotifierProvider(gardenId)),
      ),
      data: (entries) => entries.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('📓', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 16),
                  Text('No entries yet',
                      style: AppTypography.displayM(color: AppColors.warmGray)),
                  const SizedBox(height: 8),
                  Text('Tap + to log your first entry.',
                      style: AppTypography.bodyS()),
                ],
              ),
            )
          : _JournalTimeline(
              gardenId: gardenId,
              entries: entries,
              onRefresh: onRefresh,
            ),
    );
  }

}

class _JournalTimeline extends ConsumerStatefulWidget {
  const _JournalTimeline({
    required this.gardenId,
    required this.entries,
    required this.onRefresh,
  });

  final String gardenId;
  final List<JournalEntry> entries;
  final VoidCallback onRefresh;

  @override
  ConsumerState<_JournalTimeline> createState() => _JournalTimelineState();
}

class _JournalTimelineState extends ConsumerState<_JournalTimeline> {
  String? _plantId;

  @override
  Widget build(BuildContext context) {
    final plantsAsync = ref.watch(gardenPlantRecordsProvider(widget.gardenId));
    final visible = _plantId == null
        ? widget.entries
        : journalTimelineForPlant(widget.entries, _plantId!).reversed.toList();

    return Column(
      children: [
        plantsAsync.maybeWhen(
          data: (plants) {
            if (plants.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All plants'),
                    selected: _plantId == null,
                    onSelected: (_) => setState(() => _plantId = null),
                  ),
                  ...plants.map((item) {
                    final plant = item['plants'] as Map<String, dynamic>? ?? {};
                    final id = item['plant_id'] as String;
                    return ChoiceChip(
                      label: Text(plant['common_name']?.toString() ?? 'Plant'),
                      selected: _plantId == id,
                      onSelected: (_) => setState(() => _plantId = id),
                    );
                  }),
                ],
              ),
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.terracotta,
            backgroundColor: AppColors.charcoal,
            onRefresh: () async => widget.onRefresh(),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
              itemCount: visible.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _JournalEntryCard(
                entry: visible[i],
                onDelete: () {},
                onTap: () => context.push('/journal-entry/${visible[i].id}', extra: {
                  'entry': visible[i],
                }),
                gardenId: widget.gardenId,
                onDeleted: () =>
                    ref.invalidate(journalEntriesProvider(widget.gardenId)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Journal Entry Card ────────────────────────────────────

class _JournalEntryCard extends StatelessWidget {
  const _JournalEntryCard({
    required this.entry, 
    required this.onDelete, 
    required this.onTap,
    required this.gardenId,
    required this.onDeleted,
  });
  final JournalEntry entry;
  final VoidCallback onDelete;
  final VoidCallback onTap;
  final String gardenId;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateStr =
        '${entry.entryDate.month}/${entry.entryDate.day}/${entry.entryDate.year}';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (journalPhotoUrls(entry.photoUrl).isNotEmpty)
            journalPhotoUrls(entry.photoUrl).length == 1
                ? journalMediaImage(journalPhotoUrls(entry.photoUrl).first)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: journalPhotoStrip(journalPhotoUrls(entry.photoUrl), height: 120),
                  )
          else
            Container(
              height: 60,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [AppColors.fern, AppColors.moss]),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppTheme.radiusMD)),
              ),
              child: const Center(
                child: Text('📓', style: TextStyle(fontSize: 24)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(dateStr,
                        style: AppTypography.monoS(color: AppColors.warmGray)),
                    const Spacer(),
                    IconButton(
  icon: const Icon(Icons.delete_outline, color: AppColors.warmGray, size: 20),
  onPressed: () async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: Text('Delete entry?', style: AppTypography.sectionTitle()),
        content: Text('This cannot be undone.', style: AppTypography.bodyS()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: AppColors.warmGray)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: TextStyle(color: AppColors.rust)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ProviderScope.containerOf(context)
          .read(journalNotifierProvider(gardenId).notifier)
          .deleteEntry(entry.id, gardenId);
      onDeleted();
    }
  },
),
                  ],
                ),
                if (entry.note != null && entry.note!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    entry.note!,
                    style: AppTypography.bodyM(
                      color: isDark ? AppColors.cream : AppColors.ink,
                    ).copyWith(height: 1.5),
                  ),
                ],
                if (entry.wateringMl != null) ...[
                  const SizedBox(height: 8),
                  Text('💧 ${entry.wateringMl}ml',
                      style: AppTypography.bodyS(color: AppColors.frost)),
                ],
                if (entry.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: entry.tags.map((t) => OGTag(label: t)).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

// ── Add Entry Sheet ───────────────────────────────────────

class _AddEntrySheet extends StatefulWidget {
  const _AddEntrySheet({required this.gardenId, required this.ref});
  final String gardenId;
  final WidgetRef ref;

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  final _noteCtrl  = TextEditingController();
  final _tagCtrl   = TextEditingController();
  final _waterCtrl = TextEditingController();
  DateTime _date   = DateTime.now();
  bool _saving     = false;
  bool _uploadingPhoto = false;
  final List<String> _tags = [];
  List<Map<String, dynamic>> _selectedMedia = [];
  String? _uploadedPhotoUrl;
  final List<String> _uploadedPhotoUrls = [];
  String? _plantId;
  final _picker = ImagePicker();

  @override
  void dispose() {
    _noteCtrl.dispose();
    _tagCtrl.dispose();
    _waterCtrl.dispose();
    super.dispose();
  }


  Future<void> _pickMedia(ImageSource source) async {
    final pickedPhotos = source == ImageSource.camera
        ? [
            if (await _picker.pickImage(
                  source: ImageSource.camera,
                  maxWidth: 1920,
                  maxHeight: 1920,
                  imageQuality: 85,
                )
                case final photo?)
              photo,
          ]
        : await _picker.pickMultipleMedia(
            maxWidth: 1920,
            maxHeight: 1920,
            imageQuality: 85,
          );

    setState(() {
      _uploadingPhoto = true;
      _selectedMedia = pickedPhotos.map((media) => {
        'path': media.path,
        'type': (media.mimeType ?? '').startsWith('video/') ? 'video' : 'photo',
      }).toList();
    });
    
    try {
      final urls = await Future.wait(
        pickedPhotos.map((media) async {
          try {
            if ((media.mimeType ?? '').startsWith('video/')) {
              return await widget.ref
                  .read(storageServiceProvider)
                  .uploadJournalVideo(
                    file: File(media.path),
                    gardenId: widget.gardenId,
                  );
            } else {
              return await widget.ref
                  .read(storageServiceProvider)
                  .uploadJournalPhoto(
                    file: File(media.path),
                    gardenId: widget.gardenId,
                  );
            }
          } catch (e) {
            debugPrint('Upload error: $e');
            return null;
          }
        }),
      );
      
      final validUrls = urls.whereType<String>().toList();
      setState(() {
        _uploadedPhotoUrls
          ..clear()
          ..addAll(validUrls);
        _uploadedPhotoUrl = encodeJournalPhotos(_uploadedPhotoUrls);
        _uploadingPhoto = false;
      });
      
      debugPrint('📸 Uploaded photo URL: $_uploadedPhotoUrl');
    } catch (e) {
      setState(() => _uploadingPhoto = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    }
  }

  void _pickVideo(ImageSource source) async {
    final pickedVideo = await _picker.pickVideo(
      source: source,
      maxDuration: const Duration(minutes: 5),
    );
    
    if (pickedVideo == null) return;
    
    setState(() {
      _uploadingPhoto = true;
      _selectedMedia = [
        {
          'path': pickedVideo.path,
          'type': 'video',
        }
      ];
    });
    
    try {
      final url = await widget.ref
          .read(storageServiceProvider)
          .uploadJournalVideo(
            file: File(pickedVideo.path),
            gardenId: widget.gardenId,
          );
      
      setState(() {
        _uploadedPhotoUrls
          ..clear()
          ..addAll([if (url != null) url]);
        _uploadedPhotoUrl = encodeJournalPhotos(_uploadedPhotoUrls);
        _uploadingPhoto = false;
      });
    } catch (e) {
      setState(() => _uploadingPhoto = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    }
  }

  void _showMediaSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Text('📷', style: TextStyle(fontSize: 22)),
              title: Text('Take Photo', style: AppTypography.bodyM()),
              onTap: () {
                Navigator.pop(context);
                _pickMedia(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Text('🎥', style: TextStyle(fontSize: 22)),
              title: Text('Take Video', style: AppTypography.bodyM()),
              onTap: () {
                Navigator.pop(context);
                _pickVideo(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Text('🖼️', style: TextStyle(fontSize: 22)),
              title: Text('Choose Photo', style: AppTypography.bodyM()),
              onTap: () {
                Navigator.pop(context);
                _pickMedia(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Text('🎬', style: TextStyle(fontSize: 22)),
              title: Text('Choose Video', style: AppTypography.bodyM()),
              onTap: () {
                Navigator.pop(context);
                _pickVideo(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Text('📎', style: TextStyle(fontSize: 22)),
              title: Text('Reuse a journal photo', style: AppTypography.bodyM()),
              onTap: () {
                Navigator.pop(context);
                _reuseExistingPhoto();
              },
            ),
            if (_selectedMedia.isNotEmpty || _uploadedPhotoUrls.isNotEmpty)
              ListTile(
                leading: const Text('🗑️', style: TextStyle(fontSize: 22)),
                title: Text('Remove media',
                    style: AppTypography.bodyM()),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _selectedMedia.clear();
                    _uploadedPhotoUrl = null;
                    _uploadedPhotoUrls.clear();
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _reuseExistingPhoto() async {
    final entries = await widget.ref.read(journalEntriesProvider(widget.gardenId).future);
    final photos = reusableJournalPhotos(entries);
    if (!mounted) return;
    if (photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No earlier journal photos to reuse yet.')),
      );
      return;
    }
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.charcoal,
      builder: (_) => SafeArea(
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: photos.length,
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => Navigator.pop(context, photos[i]),
            child: journalMediaImage(photos[i], height: 90),
          ),
        ),
      ),
    );
    if (chosen == null) return;
    setState(() {
      if (!_uploadedPhotoUrls.contains(chosen)) {
        _uploadedPhotoUrls.add(chosen);
      }
      _uploadedPhotoUrl = encodeJournalPhotos(_uploadedPhotoUrls);
      _selectedMedia = _uploadedPhotoUrls
          .map((url) => {'path': url, 'type': 'photo'})
          .toList();
    });
  }

  void _addTag() {
    final t = _tagCtrl.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _tags.add(t);
      _tagCtrl.clear();
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.ref
          .read(journalNotifierProvider(widget.gardenId).notifier)
          .addEntry(
            gardenId: widget.gardenId,
            entryDate: _date,
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            wateringMl: int.tryParse(_waterCtrl.text),
            plantId: _plantId,
            photoUrl: encodeJournalPhotos(_uploadedPhotoUrls),
            tags: _tags,
          );
      // Refresh the journal list immediately
      widget.ref.invalidate(journalNotifierProvider(widget.gardenId));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('New Entry', style: AppTypography.displayM()),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: _showMediaSourceSheet,
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.surfaceDark,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  border: Border.all(color: AppColors.borderDark),
                ),
                child: _uploadingPhoto
                    ? const Center(child: CircularProgressIndicator())
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('📷', style: TextStyle(fontSize: 28)),
                          const SizedBox(height: 6),
                          Text('Tap to add media',
                              style: AppTypography.bodyS()),
                        ],
                      ),
              ),
            ),
            _buildMediaPreview(),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _date = picked);
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceDark,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  border: Border.all(color: AppColors.borderDark),
                ),
                child: Row(
                  children: [
                    const Text('📅', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 10),
                    Text(
                      '${_date.month}/${_date.day}/${_date.year}',
                      style: AppTypography.bodyM(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _PlantPicker(
              gardenId: widget.gardenId,
              selectedPlantId: _plantId,
              onChanged: (id) => setState(() => _plantId = id),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              minLines: 4,
              maxLines: 8,
              style: AppTypography.bodyM().copyWith(height: 1.5),
              decoration: const InputDecoration(
                  hintText: 'What happened today in the garden?'),
            ),
            const SizedBox(height: 12),
            OGTextField(
              controller: _waterCtrl,
              hint: 'Water amount (ml) — optional',
              prefixEmoji: '💧',
              keyboardType: TextInputType.number,
              hintMaxLines: 3,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OGTextField(
                    controller: _tagCtrl,
                    hint: 'Add tag (e.g. aphids, transplant)',
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTag(),
                    hintMaxLines: 3,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _addTag,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.leaf,
                      borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                    ),
                    child: const Icon(Icons.add, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
            if (_tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _tags
                    .map((t) => GestureDetector(
                          onTap: () => setState(() => _tags.remove(t)),
                          child: OGTag(label: '$t ✕'),
                        ))
                    .toList(),
              ),
            ],
            const SizedBox(height: 20),
            OGButton(
              label: 'Save Entry',
              onPressed: _saving ? null : _save,
              isLoading: _saving,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaPreview() {
    if (_selectedMedia.isEmpty) return const SizedBox.shrink();
    
    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _selectedMedia.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final media = _selectedMedia[i];
          final isVideo = (media['type'] as String? ?? '') == 'video';
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: isVideo
              ? Container(
                  width: 80,
                  height: 80,
                  color: AppColors.surfaceDark,
                  child: const Center(
                    child: Icon(Icons.videocam, color: AppColors.leaf, size: 32),
                  ),
                )
              : journalMediaImage(
                  media['path'] as String,
                  width: 80,
                  height: 80,
                ),
          );
        },
      ),
    );
  }
}

class _PlantPicker extends ConsumerWidget {
  const _PlantPicker({
    required this.gardenId,
    required this.selectedPlantId,
    required this.onChanged,
  });

  final String gardenId;
  final String? selectedPlantId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plantsAsync = ref.watch(gardenPlantRecordsProvider(gardenId));
    return plantsAsync.maybeWhen(
      data: (plants) {
        if (plants.isEmpty) return const SizedBox.shrink();
        return DropdownButtonFormField<String>(
          value: selectedPlantId,
          decoration: const InputDecoration(hintText: 'Link to a plant (optional)'),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('Whole garden'),
            ),
            ...plants.where((item) => item['plant_id'] is String).map((item) {
              final plant = item['plants'] as Map<String, dynamic>? ?? {};
              return DropdownMenuItem<String>(
                value: item['plant_id'] as String,
                child: Text(plant['common_name']?.toString() ?? 'Plant'),
              );
            }),
          ],
          onChanged: onChanged,
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
