import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../../shared/utils/pro_garden_store.dart';
import '../../../shared/utils/supabase_service.dart';
import '../../plants/models/plant.dart';
import '../../pro/pro_gate.dart';
import '../bed_spacing.dart';

class BedPlannerScreen extends ConsumerStatefulWidget {
  const BedPlannerScreen({super.key});

  @override
  ConsumerState<BedPlannerScreen> createState() => _BedPlannerScreenState();
}

class _BedPlannerScreenState extends ConsumerState<BedPlannerScreen> {
  final _store = LocalGardenStore();
  final _pro = ProGardenStore();
  List<Map<String, dynamic>> _gardens = [];
  List<Map<String, dynamic>> _beds = [];
  String? _gardenId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gardens = await _store.allGardenRows();
    final gardenId = _gardenId ??
        (gardens.isEmpty ? null : gardens.first['id'] as String);
    final beds = gardenId == null ? <Map<String, dynamic>>[] : await _pro.bedsForGarden(gardenId);
    if (!mounted) return;
    setState(() {
      _gardens = gardens;
      _gardenId = gardenId;
      _beds = beds;
      _loading = false;
    });
  }

  Future<void> _addBed() async {
    if (_gardenId == null) return;
    final nameCtrl = TextEditingController(text: 'Bed ${_beds.length + 1}');
    final widthCtrl = TextEditingController(text: '4');
    final lengthCtrl = TextEditingController(text: '8');
    final rowsCtrl = TextEditingController(text: '4');
    var mode = 'grid';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              backgroundColor: AppColors.charcoal,
              title: Text('New bed', style: AppTypography.sectionTitle()),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppColors.cream),
                      decoration: const InputDecoration(labelText: 'Bed name'),
                    ),
                    TextField(
                      controller: widthCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: AppColors.cream),
                      decoration: const InputDecoration(labelText: 'Width (ft)'),
                    ),
                    TextField(
                      controller: lengthCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: AppColors.cream),
                      decoration: const InputDecoration(labelText: 'Length (ft)'),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Grid'),
                          selected: mode == 'grid',
                          onSelected: (_) => setDialog(() => mode = 'grid'),
                        ),
                        ChoiceChip(
                          label: const Text('Rows'),
                          selected: mode == 'rows',
                          onSelected: (_) => setDialog(() => mode = 'rows'),
                        ),
                      ],
                    ),
                    if (mode == 'rows')
                      TextField(
                        controller: rowsCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: AppColors.cream),
                        decoration: const InputDecoration(labelText: 'Number of rows'),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Save bed'),
                ),
              ],
            );
          },
        );
      },
    );
    if (saved != true) return;
    final width = double.tryParse(widthCtrl.text.trim()) ?? 4;
    final length = double.tryParse(lengthCtrl.text.trim()) ?? 8;
    await _pro.saveBed({
      'id': _pro.newId(),
      'gardenId': _gardenId,
      'name': nameCtrl.text.trim().isEmpty ? 'Bed' : nameCtrl.text.trim(),
      'widthFt': width,
      'lengthFt': length,
      'layoutMode': mode,
      'rowCount': int.tryParse(rowsCtrl.text.trim()) ?? 4,
      'placements': <Map<String, dynamic>>[],
    });
    await syncGardenAfterLocalChange();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ProGate(
      featureName: 'Bed planner',
      child: Scaffold(
        backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
        appBar: AppBar(
          backgroundColor: AppColors.bark,
          leading: const BackButton(color: AppColors.cream),
          title: Text('Bed planner', style: AppTypography.displayM(color: AppColors.cream)),
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppColors.terracotta,
          onPressed: _gardenId == null ? null : _addBed,
          child: const Icon(Icons.add, color: Colors.white),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 88),
                children: [
                  Text(
                    'Lay out beds, then place plants with spacing from the catalog.',
                    style: AppTypography.bodyS(),
                  ),
                  const SizedBox(height: 12),
                  if (_gardens.isEmpty)
                    Text(
                      'Create a garden first, then add beds here.',
                      style: AppTypography.bodyM(
                        color: isDark ? AppColors.cream : AppColors.ink,
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: _gardenId,
                      items: [
                        for (final garden in _gardens)
                          DropdownMenuItem(
                            value: garden['id'] as String,
                            child: Text(garden['name']?.toString() ?? 'Garden'),
                          ),
                      ],
                      onChanged: (value) async {
                        setState(() => _gardenId = value);
                        await _load();
                      },
                      decoration: const InputDecoration(labelText: 'Garden'),
                    ),
                  const SizedBox(height: 16),
                  if (_beds.isEmpty && _gardenId != null)
                    Text('No beds yet. Tap + to add one.', style: AppTypography.bodyS()),
                  for (final bed in _beds) ...[
                    _BedCard(
                      bed: bed,
                      gardenId: _gardenId!,
                      onChanged: _load,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
      ),
    );
  }
}

class _BedCard extends StatefulWidget {
  const _BedCard({
    required this.bed,
    required this.gardenId,
    required this.onChanged,
  });

  final Map<String, dynamic> bed;
  final String gardenId;
  final Future<void> Function() onChanged;

  @override
  State<_BedCard> createState() => _BedCardState();
}

class _BedCardState extends State<_BedCard> {
  PlantSpacing? _guidance;
  String? _guidancePlant;

  int get _cols {
    final width = (widget.bed['widthFt'] as num?)?.toDouble() ?? 4;
    return width.round().clamp(1, 12);
  }

  int get _rows {
    if ((widget.bed['layoutMode'] ?? 'grid') == 'rows') {
      return ((widget.bed['rowCount'] as num?)?.toInt() ?? 4).clamp(1, 12);
    }
    final length = (widget.bed['lengthFt'] as num?)?.toDouble() ?? 8;
    return length.round().clamp(1, 12);
  }

  Map<String, dynamic>? _placementAt(int row, int col) {
    final placements = (widget.bed['placements'] as List?) ?? const [];
    for (final item in placements) {
      if (item is Map && item['row'] == row && item['col'] == col) {
        return Map<String, dynamic>.from(item);
      }
    }
    return null;
  }

  Future<void> _place(int row, int col) async {
    final store = LocalGardenStore();
    final plants = await store.gardenPlants(widget.gardenId);
    if (!mounted) return;
    if (plants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add plants to this garden first.')),
      );
      return;
    }
    final chosen = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: AppColors.charcoal,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final plant in plants)
                ListTile(
                  title: Text(
                    '${(plant['plants'] is Map ? (plant['plants'] as Map)['emoji'] : '🌱')} ${plant['customName'] ?? (plant['plants'] is Map ? (plant['plants'] as Map)['common_name'] : 'Plant')}',
                    style: const TextStyle(color: AppColors.cream),
                  ),
                  onTap: () => Navigator.pop(context, plant),
                ),
            ],
          ),
        );
      },
    );
    if (chosen == null) return;
    final plantId = (chosen['plantId'] ?? chosen['plant_id']) as String;
    PlantSpacing spacing;
    try {
      final plant = await PlantService().getPlant(plantId);
      spacing = spacingForPlant(plant);
    } catch (_) {
      spacing = spacingForPlant(
        Plant(
          id: plantId,
          commonName: 'Plant',
          latinName: '',
          emoji: '🌱',
          sunRequirement: 'Full Sun',
          waterNeeds: 'Medium',
          matureHeight: 'Varies',
          daysToMaturity: 60,
        ),
      );
    }
    final placements = [
      for (final item in (widget.bed['placements'] as List? ?? const []))
        if (item is Map && !(item['row'] == row && item['col'] == col))
          Map<String, dynamic>.from(item),
    ];
    final nested = chosen['plants'] is Map
        ? Map<String, dynamic>.from(chosen['plants'] as Map)
        : <String, dynamic>{};
    placements.add({
      'id': ProGardenStore().newId(),
      'plantId': plantId,
      'name': chosen['customName'] ?? nested['common_name'] ?? 'Plant',
      'emoji': nested['emoji'] ?? '🌱',
      'row': row,
      'col': col,
      'spacing': spacing.label,
    });
    final next = Map<String, dynamic>.from(widget.bed)..['placements'] = placements;
    await ProGardenStore().saveBed(next);
    await syncGardenAfterLocalChange();
    setState(() {
      _guidance = spacing;
      _guidancePlant = (chosen['customName'] ?? nested['common_name'] ?? 'Plant').toString();
    });
    await widget.onChanged();
  }

  Future<void> _clear(int row, int col) async {
    final placements = [
      for (final item in (widget.bed['placements'] as List? ?? const []))
        if (item is Map && !(item['row'] == row && item['col'] == col))
          Map<String, dynamic>.from(item),
    ];
    final next = Map<String, dynamic>.from(widget.bed)..['placements'] = placements;
    await ProGardenStore().saveBed(next);
    await syncGardenAfterLocalChange();
    await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mode = widget.bed['layoutMode'] ?? 'grid';
    return Container(
      padding: const EdgeInsets.all(14),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.bed['name']?.toString() ?? 'Bed',
                  style: AppTypography.labelM(
                    color: isDark ? AppColors.cream : AppColors.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete bed',
                onPressed: () async {
                  final id = widget.bed['id'] as String;
                  await ProGardenStore().deleteBed(id);
                  await GardenSyncService().rememberDelete(pendingBedDeletesKey, id);
                  await syncGardenAfterLocalChange();
                  await widget.onChanged();
                },
                icon: const Icon(Icons.delete_outline, color: AppColors.warmGray),
              ),
            ],
          ),
          Text(
            '${widget.bed['widthFt']} ft × ${widget.bed['lengthFt']} ft · ${mode == 'rows' ? '${widget.bed['rowCount']} rows' : 'square grid'}',
            style: AppTypography.bodyS(),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap a square to place a plant. Long-press to clear it.',
            style: AppTypography.bodyS(),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              children: [
                for (var r = 0; r < _rows; r++)
                  Row(
                    children: [
                      for (var c = 0; c < _cols; c++)
                        GestureDetector(
                          onTap: () => _place(r, c),
                          onLongPress: () => _clear(r, c),
                          child: Container(
                            width: 52,
                            height: 52,
                            margin: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: _placementAt(r, c) == null
                                  ? (isDark ? AppColors.soil : AppColors.parchment)
                                  : AppColors.fern.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _placementAt(r, c)?['emoji']?.toString() ?? '·',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (_guidance != null) ...[
            const SizedBox(height: 8),
            Text(
              'Spacing for $_guidancePlant: ${_guidance!.label}',
              style: AppTypography.bodyS(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
