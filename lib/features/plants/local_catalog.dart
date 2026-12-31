import '../../core/constants/app_constants.dart';
import 'models/plant.dart';
import 'zone_browse.dart';

class _CatalogSeed {
  const _CatalogSeed({
    required this.id,
    required this.commonName,
    required this.latinName,
    required this.emoji,
    required this.category,
    required this.sunRequirement,
    required this.waterNeeds,
    required this.matureHeight,
    required this.daysToMaturity,
    required this.indoorWeeksBeforeFrost,
    required this.transplantWeeksAfterFrost,
    this.companions = const [],
    this.directSow = false,
  });

  final String id;
  final String commonName;
  final String latinName;
  final String emoji;
  final String category;
  final String sunRequirement;
  final String waterNeeds;
  final String matureHeight;
  final int daysToMaturity;
  final int indoorWeeksBeforeFrost;
  final int transplantWeeksAfterFrost;
  final List<String> companions;
  final bool directSow;
}

const _seeds = [
  _CatalogSeed(
    id: 'local-tomato',
    commonName: 'Tomato',
    latinName: 'Solanum lycopersicum',
    emoji: '🍅',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'High',
    matureHeight: '3–6 ft',
    daysToMaturity: 75,
    indoorWeeksBeforeFrost: 6,
    transplantWeeksAfterFrost: 1,
    companions: ['Basil', 'Marigold'],
  ),
  _CatalogSeed(
    id: 'local-pepper',
    commonName: 'Pepper',
    latinName: 'Capsicum annuum',
    emoji: '🌶️',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '2–3 ft',
    daysToMaturity: 70,
    indoorWeeksBeforeFrost: 8,
    transplantWeeksAfterFrost: 2,
    companions: ['Basil', 'Onion'],
  ),
  _CatalogSeed(
    id: 'local-lettuce',
    commonName: 'Lettuce',
    latinName: 'Lactuca sativa',
    emoji: '🥬',
    category: 'Vegetables',
    sunRequirement: 'Part Shade',
    waterNeeds: 'Medium',
    matureHeight: '6–12 in',
    daysToMaturity: 45,
    indoorWeeksBeforeFrost: 4,
    transplantWeeksAfterFrost: -2,
    companions: ['Carrot', 'Radish'],
  ),
  _CatalogSeed(
    id: 'local-basil',
    commonName: 'Basil',
    latinName: 'Ocimum basilicum',
    emoji: '🌿',
    category: 'Herbs',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '1–2 ft',
    daysToMaturity: 60,
    indoorWeeksBeforeFrost: 6,
    transplantWeeksAfterFrost: 1,
    companions: ['Tomato'],
  ),
  _CatalogSeed(
    id: 'local-carrot',
    commonName: 'Carrot',
    latinName: 'Daucus carota',
    emoji: '🥕',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '6–12 in',
    daysToMaturity: 70,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: -2,
    companions: ['Onion', 'Lettuce'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-bean',
    commonName: 'Bush Bean',
    latinName: 'Phaseolus vulgaris',
    emoji: '🫘',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '1–2 ft',
    daysToMaturity: 55,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: 1,
    companions: ['Corn', 'Cucumber'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-cucumber',
    commonName: 'Cucumber',
    latinName: 'Cucumis sativus',
    emoji: '🥒',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'High',
    matureHeight: 'Vine',
    daysToMaturity: 55,
    indoorWeeksBeforeFrost: 3,
    transplantWeeksAfterFrost: 1,
    companions: ['Bean', 'Corn'],
  ),
  _CatalogSeed(
    id: 'local-zucchini',
    commonName: 'Zucchini',
    latinName: 'Cucurbita pepo',
    emoji: '🥒',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'High',
    matureHeight: '2–3 ft',
    daysToMaturity: 50,
    indoorWeeksBeforeFrost: 3,
    transplantWeeksAfterFrost: 1,
    companions: ['Bean', 'Marigold'],
  ),
  _CatalogSeed(
    id: 'local-kale',
    commonName: 'Kale',
    latinName: 'Brassica oleracea',
    emoji: '🥬',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '1–2 ft',
    daysToMaturity: 55,
    indoorWeeksBeforeFrost: 5,
    transplantWeeksAfterFrost: -2,
    companions: ['Onion', 'Beet'],
  ),
  _CatalogSeed(
    id: 'local-spinach',
    commonName: 'Spinach',
    latinName: 'Spinacia oleracea',
    emoji: '🍃',
    category: 'Vegetables',
    sunRequirement: 'Part Shade',
    waterNeeds: 'Medium',
    matureHeight: '6–12 in',
    daysToMaturity: 40,
    indoorWeeksBeforeFrost: 4,
    transplantWeeksAfterFrost: -3,
    companions: ['Strawberry', 'Radish'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-onion',
    commonName: 'Onion',
    latinName: 'Allium cepa',
    emoji: '🧅',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '1–2 ft',
    daysToMaturity: 100,
    indoorWeeksBeforeFrost: 8,
    transplantWeeksAfterFrost: -2,
    companions: ['Carrot', 'Tomato'],
  ),
  _CatalogSeed(
    id: 'local-garlic',
    commonName: 'Garlic',
    latinName: 'Allium sativum',
    emoji: '🧄',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Low',
    matureHeight: '1–2 ft',
    daysToMaturity: 90,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: 20,
    companions: ['Tomato', 'Rose'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-potato',
    commonName: 'Potato',
    latinName: 'Solanum tuberosum',
    emoji: '🥔',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '1–2 ft',
    daysToMaturity: 90,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: 0,
    companions: ['Bean', 'Corn'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-corn',
    commonName: 'Sweet Corn',
    latinName: 'Zea mays',
    emoji: '🌽',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'High',
    matureHeight: '5–8 ft',
    daysToMaturity: 80,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: 1,
    companions: ['Bean', 'Squash'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-pea',
    commonName: 'Pea',
    latinName: 'Pisum sativum',
    emoji: '🟢',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '2–6 ft',
    daysToMaturity: 60,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: -4,
    companions: ['Carrot', 'Radish'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-strawberry',
    commonName: 'Strawberry',
    latinName: 'Fragaria × ananassa',
    emoji: '🍓',
    category: 'Fruits',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '6–12 in',
    daysToMaturity: 90,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: -1,
    companions: ['Spinach', 'Thyme'],
  ),
  _CatalogSeed(
    id: 'local-marigold',
    commonName: 'Marigold',
    latinName: 'Tagetes',
    emoji: '🌼',
    category: 'Flowers',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Low',
    matureHeight: '6–18 in',
    daysToMaturity: 50,
    indoorWeeksBeforeFrost: 6,
    transplantWeeksAfterFrost: 1,
    companions: ['Tomato', 'Pepper'],
  ),
  _CatalogSeed(
    id: 'local-sunflower',
    commonName: 'Sunflower',
    latinName: 'Helianthus annuus',
    emoji: '🌻',
    category: 'Flowers',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '3–8 ft',
    daysToMaturity: 80,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: 1,
    companions: ['Cucumber'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-mint',
    commonName: 'Mint',
    latinName: 'Mentha',
    emoji: '🌱',
    category: 'Herbs',
    sunRequirement: 'Part Shade',
    waterNeeds: 'High',
    matureHeight: '1–2 ft',
    daysToMaturity: 70,
    indoorWeeksBeforeFrost: 6,
    transplantWeeksAfterFrost: 0,
    companions: ['Cabbage'],
  ),
  _CatalogSeed(
    id: 'local-cilantro',
    commonName: 'Cilantro',
    latinName: 'Coriandrum sativum',
    emoji: '🌿',
    category: 'Herbs',
    sunRequirement: 'Part Shade',
    waterNeeds: 'Medium',
    matureHeight: '1–2 ft',
    daysToMaturity: 45,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: -2,
    companions: ['Tomato'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-blueberry',
    commonName: 'Blueberry',
    latinName: 'Vaccinium',
    emoji: '🫐',
    category: 'Fruits',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '3–6 ft',
    daysToMaturity: 120,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: -2,
    companions: ['Strawberry'],
  ),
  _CatalogSeed(
    id: 'local-broccoli',
    commonName: 'Broccoli',
    latinName: 'Brassica oleracea',
    emoji: '🥦',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '2–3 ft',
    daysToMaturity: 70,
    indoorWeeksBeforeFrost: 6,
    transplantWeeksAfterFrost: -1,
    companions: ['Onion', 'Beet'],
  ),
  _CatalogSeed(
    id: 'local-radish',
    commonName: 'Radish',
    latinName: 'Raphanus sativus',
    emoji: '🔴',
    category: 'Vegetables',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: '6 in',
    daysToMaturity: 28,
    indoorWeeksBeforeFrost: 0,
    transplantWeeksAfterFrost: -3,
    companions: ['Lettuce', 'Pea'],
    directSow: true,
  ),
  _CatalogSeed(
    id: 'local-lavender',
    commonName: 'Lavender',
    latinName: 'Lavandula',
    emoji: '💜',
    category: 'Herbs',
    sunRequirement: 'Full Sun',
    waterNeeds: 'Low',
    matureHeight: '1–3 ft',
    daysToMaturity: 90,
    indoorWeeksBeforeFrost: 8,
    transplantWeeksAfterFrost: 1,
    companions: ['Rose'],
  ),
];

const _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

DateTime? _parseFrostDate(String? value, {int year = 2026}) {
  if (value == null) return null;
  final parts = value.trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return null;
  final month = monthFromCalendarDate(parts[0]);
  final day = int.tryParse(parts[1]);
  if (month == null || day == null) return null;
  return DateTime(year, month, day);
}

String _formatDate(DateTime date) => '${_monthNames[date.month - 1]} ${date.day}';

PlantCalendar calendarFromFrost({
  required String zone,
  required _CatalogSeed seed,
}) {
  final frost = AppConstants.frostDates[zone];
  final lastFrost = _parseFrostDate(frost?['last']);
  if (lastFrost == null) {
    return const PlantCalendar(
      indoorStart: 'N/A',
      transplant: 'N/A',
      harvest: 'N/A',
    );
  }

  final transplant = lastFrost.add(Duration(days: seed.transplantWeeksAfterFrost * 7));
  final indoor = seed.directSow || seed.indoorWeeksBeforeFrost <= 0
      ? null
      : lastFrost.subtract(Duration(days: seed.indoorWeeksBeforeFrost * 7));
  final harvestAnchor = seed.directSow ? transplant : transplant;
  final harvest = harvestAnchor.add(Duration(days: seed.daysToMaturity));

  return PlantCalendar(
    indoorStart: indoor == null ? 'N/A' : _formatDate(indoor),
    transplant: _formatDate(transplant),
    harvest: _formatDate(harvest),
  );
}

Map<String, PlantCalendar> calendarsForSeed(_CatalogSeed seed) {
  return {
    for (final zone in usdaZones) zone: calendarFromFrost(zone: zone, seed: seed),
  };
}

bool _directSowCategory(String category) {
  final lower = category.toLowerCase();
  return lower.contains('herb') ||
      lower.contains('cover') ||
      lower.contains('root');
}

/// Planting windows for a custom variety that has no catalog calendar.
/// Dates follow the same frost offsets as the built-in catalog, using the
/// variety's days-to-harvest value for the harvest date.
Map<String, PlantCalendar> calendarsForDaysToHarvest({
  required int daysToMaturity,
  String category = 'Vegetables',
}) {
  final days = daysToMaturity <= 0 ? 60 : daysToMaturity;
  final seed = _CatalogSeed(
    id: 'custom-calendar',
    commonName: 'Custom',
    latinName: '',
    emoji: '🌱',
    category: category,
    sunRequirement: 'Full Sun',
    waterNeeds: 'Medium',
    matureHeight: 'Varies',
    daysToMaturity: days,
    indoorWeeksBeforeFrost: _directSowCategory(category) ? 0 : 6,
    transplantWeeksAfterFrost: 1,
    directSow: _directSowCategory(category),
  );
  return calendarsForSeed(seed);
}

bool calendarHasDates(PlantCalendar? calendar) {
  if (calendar == null) return false;
  return monthFromCalendarDate(calendar.indoorStart) != null ||
      monthFromCalendarDate(calendar.transplant) != null ||
      monthFromCalendarDate(calendar.harvest) != null;
}

Plant plantFromSeed(_CatalogSeed seed) {
  return Plant(
    id: seed.id,
    commonName: seed.commonName,
    latinName: seed.latinName,
    emoji: seed.emoji,
    sunRequirement: seed.sunRequirement,
    waterNeeds: seed.waterNeeds,
    matureHeight: seed.matureHeight,
    category: seed.category,
    companions: seed.companions,
    daysToMaturity: seed.daysToMaturity,
    calendarByZone: calendarsForSeed(seed),
    propagationTips: seed.directSow
        ? 'Direct sow after the soil can be worked.'
        : 'Start indoors, then transplant after frost.',
    spacing: _localSpacing[seed.commonName],
    frostTolerance: _localFrost[seed.commonName],
  );
}

const _localSpacing = {
  'Tomato': '24 in apart, rows 36 in',
  'Pepper': '18–24 in apart, rows 30 in',
  'Lettuce': '6–12 in apart, rows 12 in',
  'Potato': '12 in apart, rows 30 in',
  'Sweet Corn': '8–12 in apart, rows 30 in',
  'Pea': '2–3 in apart, rows 18 in',
  'Strawberry': '12–18 in apart, rows 24 in',
  'Marigold': '8–10 in apart, rows 12 in',
  'Sunflower': '12–24 in apart, rows 30 in',
  'Mint': '18 in apart, rows 24 in',
  'Cilantro': '6 in apart, rows 12 in',
  'Blueberry': '4–6 ft apart, rows 8 ft',
  'Broccoli': '18 in apart, rows 24 in',
  'Radish': '2–3 in apart, rows 12 in',
  'Lavender': '18–24 in apart, rows 24 in',
};

const _localFrost = {
  'Tomato': 'Frost sensitive; transplant after last frost',
  'Pepper': 'Very frost sensitive; transplant after soil warms',
  'Lettuce': 'Frost hardy; spring and fall crop',
  'Potato': 'Tender foliage; plant after frost danger',
  'Sweet Corn': 'Frost sensitive; sow after last frost',
  'Pea': 'Frost tolerant; sow before last frost',
  'Strawberry': 'Frost hardy once established',
  'Marigold': 'Frost sensitive',
  'Sunflower': 'Frost sensitive seedlings',
  'Mint': 'Frost hardy perennial',
  'Cilantro': 'Tolerates light frost',
  'Blueberry': 'Frost hardy perennial',
  'Broccoli': 'Frost tolerant',
  'Radish': 'Frost tolerant',
  'Lavender': 'Frost hardy once established',
};

List<Plant> localCatalogPlants() => _seeds.map(plantFromSeed).toList();

Plant? localCatalogPlantById(String id) {
  for (final plant in localCatalogPlants()) {
    if (plant.id == id) return plant;
  }
  return null;
}

List<Plant> searchLocalCatalog(String query) {
  final needle = query.trim().toLowerCase();
  final plants = localCatalogPlants();
  if (needle.isEmpty) return plants;
  return plants
      .where((plant) =>
          plant.commonName.toLowerCase().contains(needle) ||
          plant.latinName.toLowerCase().contains(needle) ||
          plant.category.toLowerCase().contains(needle))
      .toList();
}
