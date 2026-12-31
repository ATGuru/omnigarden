import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../../shared/utils/pro_garden_store.dart';
import '../../pro/pro_gate.dart';
import '../season_archive.dart';

class PastSeasonsScreen extends ConsumerStatefulWidget {
  const PastSeasonsScreen({super.key});

  @override
  ConsumerState<PastSeasonsScreen> createState() => _PastSeasonsScreenState();
}

class _PastSeasonsScreenState extends ConsumerState<PastSeasonsScreen> {
  final _pro = ProGardenStore();
  List<Map<String, dynamic>> _seasons = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seasons = await _pro.allSeasons();
    seasons.sort((a, b) => (b['archivedAt'] ?? '').toString().compareTo(
          (a['archivedAt'] ?? '').toString(),
        ));
    if (!mounted) return;
    setState(() {
      _seasons = seasons;
      _loading = false;
    });
  }

  Future<void> _archive({required bool startClean}) async {
    final nameCtrl = TextEditingController(text: '${DateTime.now().year} season');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          title: Text(
            startClean ? 'Start a new season' : 'Archive this season',
            style: AppTypography.sectionTitle(),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                startClean
                    ? 'This saves the current plants, journal, and harvest notes, then clears them so the new season starts empty. Gardens, beds, and seeds stay.'
                    : 'This saves a copy of the current plants, journal, and harvest notes. The current season stays as it is.',
                style: AppTypography.bodyS(),
              ),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: AppColors.cream),
                decoration: const InputDecoration(labelText: 'Season name'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(startClean ? 'Archive and start clean' : 'Archive'),
            ),
          ],
        );
      },
    );
    if (ok != true) return;
    await SeasonArchiveService().archiveCurrentSeason(
      name: nameCtrl.text,
      startClean: startClean,
    );
    await syncGardenAfterLocalChange();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ProGate(
      featureName: 'Past seasons',
      child: Scaffold(
        backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
        appBar: AppBar(
          backgroundColor: AppColors.bark,
          leading: const BackButton(color: AppColors.cream),
          title: Text(
            'Past seasons',
            style: AppTypography.displayM(color: AppColors.cream),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  Text(
                    'Archive a season to keep its plants, journal, and harvest notes. Start a new season when you want a clean slate.',
                    style: AppTypography.bodyS(),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => _archive(startClean: false),
                    child: const Text('Archive current season'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => _archive(startClean: true),
                    child: const Text('Start a new season'),
                  ),
                  const SizedBox(height: 20),
                  if (_seasons.isEmpty)
                    Text('No past seasons yet.', style: AppTypography.bodyS()),
                  for (final season in _seasons) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        season['name']?.toString() ?? 'Season',
                        style: AppTypography.labelM(
                          color: isDark ? AppColors.cream : AppColors.ink,
                        ),
                      ),
                      subtitle: Text(
                        '${season['year'] ?? ''} · ${(season['gardenPlants'] as List?)?.length ?? 0} plants',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/season/${season['id']}'),
                    ),
                    const Divider(),
                  ],
                ],
              ),
      ),
    );
  }
}

class PastSeasonDetailScreen extends StatefulWidget {
  const PastSeasonDetailScreen({super.key, required this.seasonId});
  final String seasonId;

  @override
  State<PastSeasonDetailScreen> createState() => _PastSeasonDetailScreenState();
}

class _PastSeasonDetailScreenState extends State<PastSeasonDetailScreen> {
  Map<String, dynamic>? _season;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seasons = await ProGardenStore().allSeasons();
    Map<String, dynamic>? match;
    for (final season in seasons) {
      if (season['id'] == widget.seasonId) match = season;
    }
    if (!mounted) return;
    setState(() => _season = match);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final season = _season;
    return ProGate(
      featureName: 'Past seasons',
      child: Scaffold(
        backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
        appBar: AppBar(
          backgroundColor: AppColors.bark,
          leading: const BackButton(color: AppColors.cream),
          title: Text(
            season?['name']?.toString() ?? 'Season',
            style: AppTypography.displayM(color: AppColors.cream),
          ),
        ),
        body: season == null
            ? const Center(child: Text('Season not found'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  Text('Plants', style: AppTypography.sectionTitle()),
                  const SizedBox(height: 8),
                  ..._plantTiles(season, isDark),
                  const SizedBox(height: 16),
                  Text('Journal', style: AppTypography.sectionTitle()),
                  const SizedBox(height: 8),
                  ..._journalTiles(season, isDark),
                  const SizedBox(height: 16),
                  Text('Harvest notes', style: AppTypography.sectionTitle()),
                  const SizedBox(height: 8),
                  ..._harvestTiles(season, isDark),
                ],
              ),
      ),
    );
  }

  List<Widget> _plantTiles(Map<String, dynamic> season, bool isDark) {
    final plants = (season['gardenPlants'] as List?) ?? const [];
    if (plants.isEmpty) {
      return [Text('No plants in this season.', style: AppTypography.bodyS())];
    }
    return [
      for (final plant in plants)
        if (plant is Map)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${plant['customName'] ?? (plant['plants'] is Map ? (plant['plants'] as Map)['common_name'] : 'Plant')} · ${plant['status'] ?? ''}',
              style: AppTypography.bodyM(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
          ),
    ];
  }

  List<Widget> _journalTiles(Map<String, dynamic> season, bool isDark) {
    final entries = (season['journalEntries'] as List?) ?? const [];
    if (entries.isEmpty) {
      return [Text('No journal notes in this season.', style: AppTypography.bodyS())];
    }
    return [
      for (final entry in entries)
        if (entry is Map)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${(entry['entryDate'] ?? '').toString().split('T').first}: ${entry['note'] ?? ''}',
              style: AppTypography.bodyS(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
          ),
    ];
  }

  List<Widget> _harvestTiles(Map<String, dynamic> season, bool isDark) {
    final notes = (season['harvestNotes'] as List?) ?? const [];
    if (notes.isEmpty) {
      return [Text('No harvest notes in this season.', style: AppTypography.bodyS())];
    }
    return [
      for (final note in notes)
        if (note is Map)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              note['note']?.toString() ??
                  '${note['name'] ?? 'Plant'}: ${note['notes'] ?? note['status'] ?? ''}',
              style: AppTypography.bodyS(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
          ),
    ];
  }
}
