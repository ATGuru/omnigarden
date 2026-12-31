import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../../shared/widgets/og_widgets.dart';
import '../custom_variety.dart';
import '../models/plant.dart';
import '../providers/plant_providers.dart';
import '../../../shared/utils/supabase_service.dart';

class CustomVarietyScreen extends ConsumerStatefulWidget {
  const CustomVarietyScreen({super.key, this.basePlantId});

  final String? basePlantId;

  @override
  ConsumerState<CustomVarietyScreen> createState() => _CustomVarietyScreenState();
}

class _CustomVarietyScreenState extends ConsumerState<CustomVarietyScreen> {
  final _nameCtrl = TextEditingController();
  final _daysCtrl = TextEditingController(text: '60');
  final _notesCtrl = TextEditingController();
  String _category = 'Vegetables';
  String _sun = 'Full Sun';
  String _water = 'Medium';
  Plant? _basePlant;
  bool _saving = false;

  static const _categories = [
    'Vegetables',
    'Fruits',
    'Herbs',
    'Flowers',
    'Trees',
    'Shrubs',
    'Vines',
    'Cover Crops',
  ];

  @override
  void initState() {
    super.initState();
    _loadBase();
  }

  Future<void> _loadBase() async {
    final id = widget.basePlantId;
    if (id == null || id.isEmpty) return;
    try {
      final plant = await ref.read(plantServiceProvider).getPlant(id);
      if (!mounted) return;
      setState(() {
        _basePlant = plant;
        _category = plant.category.isEmpty ? _category : plant.category;
        _sun = plant.sunRequirement;
        _water = plant.waterNeeds;
        _daysCtrl.text = '${plant.daysToMaturity}';
        if (_nameCtrl.text.isEmpty) {
          _nameCtrl.text = '${plant.commonName} variety';
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _daysCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);
    final store = ref.read(localGardenStoreProvider);
    final id = '$customVarietyPrefix${store.newId()}';
    final days = int.tryParse(_daysCtrl.text.trim()) ?? 60;
    final notes = _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim();
    final variety = _basePlant == null
        ? freeformVariety(
            id: id,
            name: name,
            category: _category,
            sunRequirement: _sun,
            waterNeeds: _water,
            daysToMaturity: days,
            notes: notes,
          )
        : varietyFromCatalogPlant(
            id: id,
            name: name,
            base: _basePlant!,
            notes: notes,
            daysToMaturity: days,
          );
    await store.saveCustomVariety(variety);
    await syncGardenAfterLocalChange();
    ref.invalidate(customVarietiesProvider);
    ref.invalidate(catalogPlantsProvider);
    ref.invalidate(plantSearchResultsProvider);
    if (!mounted) return;
    setState(() => _saving = false);
    if (context.canPop()) {
      context.pop();
    }
    context.push('/plant/$id');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: BackButton(color: AppColors.cream),
        title: Text(
          'My variety',
          style: AppTypography.displayM(color: AppColors.cream),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            _basePlant == null
                ? 'Add a plant that is not in the catalog, such as a named tomato you grow.'
                : 'Based on ${_basePlant!.commonName}. You can change the name and days to harvest.',
            style: AppTypography.bodyM(
              color: isDark ? AppColors.cream : AppColors.ink,
            ),
          ),
          const SizedBox(height: 20),
          OGTextField(controller: _nameCtrl, hint: 'Variety name'),
          const SizedBox(height: 12),
          OGTextField(
            controller: _daysCtrl,
            hint: 'Days to harvest',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          Text('CATEGORY', style: AppTypography.monoS(color: AppColors.warmGray)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _categories.map((cat) {
              final selected = _category == cat;
              return ChoiceChip(
                label: Text(cat),
                selected: selected,
                onSelected: (_) => setState(() => _category = cat),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text('SUN', style: AppTypography.monoS(color: AppColors.warmGray)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['Full Sun', 'Part Shade', 'Full Shade'].map((sun) {
              return ChoiceChip(
                label: Text(sun),
                selected: _sun == sun,
                onSelected: (_) => setState(() => _sun = sun),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _notesCtrl,
            maxLines: 4,
            style: AppTypography.bodyM(
              color: isDark ? AppColors.cream : AppColors.ink,
            ),
            decoration: const InputDecoration(
              hintText: 'Notes, such as flavor or where the seed came from',
            ),
          ),
          const SizedBox(height: 24),
          OGButton(
            label: 'Save variety',
            onPressed: _saving ? null : _save,
            isLoading: _saving,
          ),
        ],
      ),
    );
  }
}
