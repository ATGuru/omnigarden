import 'models/plant.dart';
import 'zone_browse.dart';

// ── Search Filters Model ───────────────────────────────────────

class SearchFilters {
  final List<String> categories;
  final String? sunRequirement;
  final String? waterNeed;
  final List<String> plantingMethods;
  final int minDaysToHarvest;
  final int maxDaysToHarvest;
  final String companionPlants;
  final bool zoneCompatibleOnly;
  final String? harvestSeason;
  final String? harvestPace;

  const SearchFilters({
    this.categories = const [],
    this.sunRequirement,
    this.waterNeed,
    this.plantingMethods = const [],
    this.minDaysToHarvest = 0,
    this.maxDaysToHarvest = 365,
    this.companionPlants = '',
    this.zoneCompatibleOnly = false,
    this.harvestSeason,
    this.harvestPace,
  });

  bool get hasActiveFilters =>
      categories.isNotEmpty ||
      sunRequirement != null ||
      waterNeed != null ||
      plantingMethods.isNotEmpty ||
      minDaysToHarvest > 0 ||
      maxDaysToHarvest < 365 ||
      companionPlants.isNotEmpty ||
      zoneCompatibleOnly ||
      harvestSeason != null ||
      harvestPace != null;

  int get activeCount {
    int count = 0;
    if (categories.isNotEmpty) count++;
    if (sunRequirement != null) count++;
    if (waterNeed != null) count++;
    if (plantingMethods.isNotEmpty) count++;
    if (minDaysToHarvest > 0 || maxDaysToHarvest < 365 || harvestPace != null) {
      count++;
    }
    if (companionPlants.isNotEmpty) count++;
    if (zoneCompatibleOnly) count++;
    if (harvestSeason != null) count++;
    return count;
  }

  SearchFilters copyWith({
    List<String>? categories,
    String? sunRequirement,
    bool clearSun = false,
    String? waterNeed,
    bool clearWater = false,
    List<String>? plantingMethods,
    int? minDaysToHarvest,
    int? maxDaysToHarvest,
    String? companionPlants,
    bool? zoneCompatibleOnly,
    String? harvestSeason,
    bool clearSeason = false,
    String? harvestPace,
    bool clearPace = false,
  }) {
    return SearchFilters(
      categories: categories ?? this.categories,
      sunRequirement: clearSun ? null : sunRequirement ?? this.sunRequirement,
      waterNeed: clearWater ? null : waterNeed ?? this.waterNeed,
      plantingMethods: plantingMethods ?? this.plantingMethods,
      minDaysToHarvest: minDaysToHarvest ?? this.minDaysToHarvest,
      maxDaysToHarvest: maxDaysToHarvest ?? this.maxDaysToHarvest,
      companionPlants: companionPlants ?? this.companionPlants,
      zoneCompatibleOnly: zoneCompatibleOnly ?? this.zoneCompatibleOnly,
      harvestSeason: clearSeason ? null : harvestSeason ?? this.harvestSeason,
      harvestPace: clearPace ? null : harvestPace ?? this.harvestPace,
    );
  }
}

({int min, int max}) daysRangeForPace(String pace) {
  switch (pace) {
    case 'Quick':
      return (min: 0, max: 49);
    case 'Season':
      return (min: 50, max: 80);
    case 'Long':
      return (min: 81, max: 365);
    default:
      return (min: 0, max: 365);
  }
}

/// Keep plants whose details match every active filter group.
/// Choices inside one group (for example two categories) are combined with OR.
List<Plant> applySearchFilters(
  List<Plant> plants,
  SearchFilters filters, {
  String zone = 'Zone 6a',
}) {
  if (!filters.hasActiveFilters) {
    return plants;
  }
  return plants
      .where((plant) => plantMatchesFilters(plant, filters, zone: zone))
      .toList();
}

bool plantMatchesFilters(
  Plant plant,
  SearchFilters filters, {
  String zone = 'Zone 6a',
}) {
  if (filters.categories.isNotEmpty) {
    final category = resolvePlantCategory(plant);
    final selected = filters.categories.map(normalizeCategory).toSet();
    if (category.isEmpty || !selected.contains(category)) return false;
  }

  if (filters.sunRequirement != null &&
      !sunMatches(plant.sunRequirement, filters.sunRequirement!)) {
    return false;
  }

  if (filters.waterNeed != null &&
      !waterMatches(plant.waterNeeds, filters.waterNeed!)) {
    return false;
  }

  if (filters.plantingMethods.isNotEmpty) {
    final methods = plantingMethodsFor(plant, zone: zone);
    final selected = filters.plantingMethods.map(_normalizeToken).toSet();
    if (methods.isEmpty ||
        !methods.map(_normalizeToken).any(selected.contains)) {
      return false;
    }
  }

  var minDays = filters.minDaysToHarvest;
  var maxDays = filters.maxDaysToHarvest;
  if (filters.harvestPace != null) {
    final range = daysRangeForPace(filters.harvestPace!);
    minDays = range.min;
    maxDays = range.max;
  }
  if (minDays > 0 || maxDays < 365) {
    if (plant.daysToMaturity < minDays || plant.daysToMaturity > maxDays) {
      return false;
    }
  }

  if (filters.harvestSeason != null) {
    final season = harvestSeasonFor(plant, zone: zone);
    if (season != filters.harvestSeason) return false;
  }

  if (filters.companionPlants.trim().isNotEmpty) {
    final needle = filters.companionPlants.trim().toLowerCase();
    final hasCompanion = plant.companions.any(
      (c) => c.toLowerCase().contains(needle),
    );
    if (!hasCompanion) return false;
  }

  if (filters.zoneCompatibleOnly && !plantHasZone(plant, zone)) {
    return false;
  }

  return true;
}

String resolvePlantCategory(Plant plant) {
  final stored = normalizeCategory(plant.category);
  if (stored.isNotEmpty) return stored;
  return inferPlantCategory(plant);
}

String normalizeCategory(String raw) {
  final token = _normalizeToken(raw);
  const aliases = {
    'vegetable': 'vegetables',
    'vegetables': 'vegetables',
    'veg': 'vegetables',
    'fruit': 'fruits',
    'fruits': 'fruits',
    'herb': 'herbs',
    'herbs': 'herbs',
    'flower': 'flowers',
    'flowers': 'flowers',
    'tree': 'trees',
    'trees': 'trees',
    'shrub': 'shrubs',
    'shrubs': 'shrubs',
    'vine': 'vines',
    'vines': 'vines',
    'covercrop': 'covercrops',
    'covercrops': 'covercrops',
  };
  return aliases[token] ?? token;
}

String inferPlantCategory(Plant plant) {
  final hay = '${plant.commonName} ${plant.latinName}'.toLowerCase();

  bool hasAny(List<String> needles) =>
      needles.any((n) => hay.contains(n));

  if (hasAny(_coverCropNames)) return 'covercrops';
  if (hasAny(_herbNames)) return 'herbs';
  if (hasAny(_flowerNames)) return 'flowers';
  if (hasAny(_vineNames)) return 'vines';
  if (hasAny(_treeNames)) return 'trees';
  if (hasAny(_shrubNames)) return 'shrubs';
  if (hasAny(_fruitNames)) return 'fruits';
  if (hasAny(_vegetableNames)) return 'vegetables';
  return '';
}

List<String> plantingMethodsFor(Plant plant, {String zone = 'Zone 6a'}) {
  final methods = <String>{};
  final zoneCalendar = calendarForZone(plant, zone);
  final calendars = zoneCalendar != null
      ? [zoneCalendar]
      : plant.calendarByZone.values;

  for (final calendar in calendars) {
    final indoor = _hasCalendarDate(calendar.indoorStart);
    final transplant = _hasCalendarDate(calendar.transplant);
    if (indoor) methods.add('Start Indoors');
    if (transplant) methods.add('Transplant');
    if (!indoor) methods.add('Direct Sow');
  }

  final tips = (plant.propagationTips ?? '').toLowerCase();
  if (tips.contains('direct sow') || tips.contains('direct-sow')) {
    methods.add('Direct Sow');
  }
  if (tips.contains('indoor')) methods.add('Start Indoors');
  if (tips.contains('transplant')) methods.add('Transplant');

  return methods.toList();
}

bool sunMatches(String actual, String expected) {
  final a = _normalizeToken(actual);
  final e = _normalizeToken(expected);
  if (a == e || a.contains(e) || e.contains(a)) return true;

  const aliases = {
    'fullsun': ['fullsun', 'full'],
    'partshade': [
      'partshade',
      'partialshade',
      'partialsun',
      'partsun',
      'halfshade',
      'halfsun',
    ],
    'fullshade': ['fullshade', 'shade'],
  };

  for (final entry in aliases.entries) {
    final group = {entry.key, ...entry.value};
    if (group.contains(e) && group.any(a.contains)) return true;
  }
  return false;
}

bool waterMatches(String actual, String expected) {
  final a = _normalizeToken(actual);
  final e = _normalizeToken(expected);
  if (a == e || a.contains(e) || e.contains(a)) return true;
  if (e == 'medium' && (a.contains('moderate') || a.contains('medium'))) {
    return true;
  }
  return false;
}

bool _hasCalendarDate(String? value) {
  if (value == null) return false;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return false;
  return trimmed.toUpperCase() != 'N/A';
}

String _normalizeToken(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

const _herbNames = [
  'basil',
  'mint',
  'cilantro',
  'coriander',
  'parsley',
  'thyme',
  'rosemary',
  'sage',
  'oregano',
  'dill',
  'chive',
  'lavender',
  'chamomile',
  'fennel',
  'tarragon',
  'lemongrass',
  'lemon balm',
  'marjoram',
  'chervil',
  'bay laurel',
  'stevia',
];

const _flowerNames = [
  'marigold',
  'zinnia',
  'sunflower',
  'cosmos',
  'nasturtium',
  'petunia',
  'pansy',
  'dahlia',
  'lily',
  'tulip',
  'daisy',
  'coneflower',
  'black-eyed susan',
  'calendula',
  'snapdragon',
  'impatiens',
  'begonia',
  'rose',
];

const _fruitNames = [
  'strawberry',
  'blueberry',
  'raspberry',
  'blackberry',
  'apple',
  'pear',
  'peach',
  'plum',
  'cherry',
  'grape',
  'melon',
  'watermelon',
  'cantaloupe',
  'fig',
];

const _vegetableNames = [
  'tomato',
  'pepper',
  'jalapeno',
  'jalapeño',
  'lettuce',
  'spinach',
  'kale',
  'carrot',
  'beet',
  'onion',
  'garlic',
  'potato',
  'broccoli',
  'cabbage',
  'cucumber',
  'squash',
  'pumpkin',
  'zucchini',
  'bean',
  'pea',
  'corn',
  'radish',
  'celery',
  'chard',
  'eggplant',
  'okra',
  'turnip',
  'parsnip',
  'leek',
  'brussels',
  'cauliflower',
  'asparagus',
  'artichoke',
];

const _treeNames = [
  'maple',
  'oak',
  'pine',
  'spruce',
  'birch',
  'willow',
  'cedar',
  'magnolia',
  'dogwood',
  'redbud',
];

const _shrubNames = [
  'hydrangea',
  'lilac',
  'boxwood',
  'holly',
  'azalea',
  'rhododendron',
  'forsythia',
  'spirea',
  'viburnum',
];

const _vineNames = [
  'ivy',
  'clematis',
  'wisteria',
  'honeysuckle',
  'trumpet vine',
  'morning glory',
  'kiwi',
  'hops',
  'passionflower',
];

const _coverCropNames = [
  'clover',
  'vetch',
  'buckwheat',
  'winter rye',
  'crimson clover',
  'hairy vetch',
  'cover crop',
];
