import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../../shared/utils/pro_garden_store.dart';
import '../../pro/pro_gate.dart';
import '../seed_inventory.dart';

class SeedInventoryScreen extends ConsumerStatefulWidget {
  const SeedInventoryScreen({super.key});

  @override
  ConsumerState<SeedInventoryScreen> createState() => _SeedInventoryScreenState();
}

class _SeedInventoryScreenState extends ConsumerState<SeedInventoryScreen> {
  final _pro = ProGardenStore();
  List<SeedPacket> _seeds = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seeds = await _pro.seeds();
    seeds.sort((a, b) => a.varietyName.compareTo(b.varietyName));
    if (!mounted) return;
    setState(() {
      _seeds = seeds;
      _loading = false;
    });
  }

  Future<void> _edit([SeedPacket? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.varietyName ?? '');
    final qtyCtrl = TextEditingController(text: '${existing?.quantity ?? 1}');
    final sourceCtrl = TextEditingController(text: existing?.source ?? '');
    final yearCtrl = TextEditingController(
      text: existing?.packedYear?.toString() ?? '${DateTime.now().year}',
    );
    final dateCtrl = TextEditingController(text: existing?.packedDate ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          title: Text(
            existing == null ? 'Add seeds' : 'Edit seeds',
            style: AppTypography.sectionTitle(),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: AppColors.cream),
                  decoration: const InputDecoration(labelText: 'Variety'),
                ),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: AppColors.cream),
                  decoration: const InputDecoration(labelText: 'Quantity'),
                ),
                TextField(
                  controller: sourceCtrl,
                  style: const TextStyle(color: AppColors.cream),
                  decoration: const InputDecoration(labelText: 'Source'),
                ),
                TextField(
                  controller: yearCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: AppColors.cream),
                  decoration: const InputDecoration(labelText: 'Year'),
                ),
                TextField(
                  controller: dateCtrl,
                  style: const TextStyle(color: AppColors.cream),
                  decoration: const InputDecoration(
                    labelText: 'Packed date (YYYY-MM-DD)',
                  ),
                ),
                TextField(
                  controller: notesCtrl,
                  style: const TextStyle(color: AppColors.cream),
                  decoration: const InputDecoration(labelText: 'Notes'),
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
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (saved != true) return;
    final packet = SeedPacket(
      id: existing?.id ?? _pro.newId(),
      varietyName: nameCtrl.text.trim().isEmpty ? 'Seed' : nameCtrl.text.trim(),
      plantId: existing?.plantId,
      quantity: int.tryParse(qtyCtrl.text.trim()) ?? 0,
      source: sourceCtrl.text.trim().isEmpty ? null : sourceCtrl.text.trim(),
      packedYear: int.tryParse(yearCtrl.text.trim()),
      packedDate: dateCtrl.text.trim().isEmpty ? null : dateCtrl.text.trim(),
      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
    );
    await _pro.saveSeed(packet);
    await syncGardenAfterLocalChange();
    await _load();
  }

  Future<void> _plant(SeedPacket packet) async {
    if (packet.quantity <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No seeds left in this packet.')),
      );
      return;
    }
    final store = LocalGardenStore();
    final gardens = await store.gardens();
    if (!mounted) return;
    if (gardens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a garden before planting seeds.')),
      );
      return;
    }
    final gardenId = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.charcoal,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final garden in gardens)
                ListTile(
                  title: Text(
                    '${garden.emoji} ${garden.name}',
                    style: const TextStyle(color: AppColors.cream),
                  ),
                  onTap: () => Navigator.pop(context, garden.id),
                ),
            ],
          ),
        );
      },
    );
    if (gardenId == null) return;
    final plantId = packet.plantId ?? 'seed:${packet.id}';
    await store.addPlant(
      gardenId: gardenId,
      plantId: plantId,
      commonName: packet.varietyName,
      latinName: '',
      emoji: '🌱',
    );
    final plants = await store.gardenPlants(gardenId);
    final match = plants.cast<Map<String, dynamic>?>().firstWhere(
          (row) => row?['plantId'] == plantId,
          orElse: () => null,
        );
    if (match != null) {
      await store.updateGardenPlant(
        gardenPlantId: match['id'] as String,
        notes: packet.notes,
        customName: packet.varietyName,
        status: 'planning',
        plantedDate: DateTime.now().toIso8601String().split('T').first,
      );
    }
    await _pro.saveSeed(packet.copyWith(quantity: packet.quantity - 1));
    await syncGardenAfterLocalChange();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Planted ${packet.varietyName} from inventory.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ProGate(
      featureName: 'Seed inventory',
      child: Scaffold(
        backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
        appBar: AppBar(
          backgroundColor: AppColors.bark,
          leading: const BackButton(color: AppColors.cream),
          title: Text(
            'Seed inventory',
            style: AppTypography.displayM(color: AppColors.cream),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppColors.terracotta,
          onPressed: () => _edit(),
          child: const Icon(Icons.add, color: Colors.white),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 88),
                children: [
                  Text(
                    'Track packets you own. Planting from inventory adds the variety to a garden and lowers the count.',
                    style: AppTypography.bodyS(),
                  ),
                  const SizedBox(height: 12),
                  if (_seeds.isEmpty)
                    Text('No seeds saved yet.', style: AppTypography.bodyM(
                      color: isDark ? AppColors.cream : AppColors.ink,
                    )),
                  for (final seed in _seeds) ...[
                    Container(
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
                          Text(
                            seed.varietyName,
                            style: AppTypography.labelM(
                              color: isDark ? AppColors.cream : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Qty ${seed.quantity}'
                            '${seed.source == null ? '' : ' · ${seed.source}'}'
                            '${seed.packedYear == null ? '' : ' · ${seed.packedYear}'}'
                            '${seed.packedDate == null ? '' : ' · packed ${seed.packedDate}'}',
                            style: AppTypography.bodyS(),
                          ),
                          if (seed.notes != null) ...[
                            const SizedBox(height: 4),
                            Text(seed.notes!, style: AppTypography.bodyS()),
                          ],
                          if (seed.hint() != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              seed.hint()!,
                              style: AppTypography.labelM(color: AppColors.rust),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ElevatedButton(
                                onPressed: () => _plant(seed),
                                child: const Text('Plant from inventory'),
                              ),
                              OutlinedButton(
                                onPressed: () => _edit(seed),
                                child: const Text('Edit'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await _pro.deleteSeed(seed.id);
                                  await GardenSyncService()
                                      .rememberDelete(pendingSeedDeletesKey, seed.id);
                                  await syncGardenAfterLocalChange();
                                  await _load();
                                },
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
      ),
    );
  }
}
