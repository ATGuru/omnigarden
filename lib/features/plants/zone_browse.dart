import '../../core/constants/app_constants.dart';
import 'models/plant.dart';

/// USDA zones covered by the app's frost-date table, coldest first.
const usdaZones = [
  'Zone 3a',
  'Zone 3b',
  'Zone 4a',
  'Zone 4b',
  'Zone 5a',
  'Zone 5b',
  'Zone 6a',
  'Zone 6b',
  'Zone 7a',
  'Zone 7b',
  'Zone 8a',
  'Zone 8b',
  'Zone 9a',
  'Zone 9b',
];

String normalizeZone(String? zone) {
  if (zone == null || zone.trim().isEmpty) return '';
  final trimmed = zone.trim();
  if (trimmed.toLowerCase().startsWith('zone ')) return trimmed;
  return 'Zone $trimmed';
}

/// The zones immediately colder and warmer than [zone], when they exist.
List<String> neighboringZones(String zone) {
  final current = normalizeZone(zone);
  final index = usdaZones.indexOf(current);
  if (index < 0) return const [];
  return [
    if (index > 0) usdaZones[index - 1],
    if (index < usdaZones.length - 1) usdaZones[index + 1],
  ];
}

/// User zone first, then the neighboring zones.
List<String> browseZonesFor(String zone) {
  final current = normalizeZone(zone);
  if (current.isEmpty) return const [];
  return [current, ...neighboringZones(current)];
}

PlantCalendar? calendarForZone(Plant plant, String zone) {
  final current = normalizeZone(zone);
  return plant.calendarByZone[current] ?? plant.calendarByZone[zone];
}

bool plantHasZone(Plant plant, String zone) => calendarForZone(plant, zone) != null;

int? monthFromCalendarDate(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.toUpperCase() == 'N/A') return null;
  const months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
  final lower = trimmed.toLowerCase();
  for (final entry in months.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  return null;
}

String? harvestSeasonFor(Plant plant, {String zone = ''}) {
  final calendar = calendarForZone(plant, zone);
  final month = monthFromCalendarDate(calendar?.harvest);
  if (month == null) return null;
  if (month >= 3 && month <= 5) return 'Spring';
  if (month >= 6 && month <= 8) return 'Summer';
  if (month >= 9 && month <= 11) return 'Fall';
  return 'Winter';
}

bool zoneIsCovered(String zone) =>
    AppConstants.frostDates.containsKey(normalizeZone(zone));
