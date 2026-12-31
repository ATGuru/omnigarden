import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../plants/models/plant.dart';
import '../plants/zone_browse.dart';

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

const frostOverrideLastKey = 'frost_override_last';
const frostOverrideFirstKey = 'frost_override_first';
const frostOverrideZoneKey = 'frost_override_zone';

/// Last spring frost and first fall frost used to build the planting calendar.
class FrostDates {
  const FrostDates({
    required this.zone,
    required this.defaultLast,
    required this.defaultFirst,
    this.overrideLast,
    this.overrideFirst,
  });

  final String zone;
  final String defaultLast;
  final String defaultFirst;
  final String? overrideLast;
  final String? overrideFirst;

  String get last => overrideLast ?? defaultLast;
  String get first => overrideFirst ?? defaultFirst;

  bool get isOverridden =>
      (overrideLast != null && overrideLast != defaultLast) ||
      (overrideFirst != null && overrideFirst != defaultFirst);

  int lastFrostShiftDays({int? year}) {
    final y = year ?? DateTime.now().year;
    final defaults = parseFrostDate(defaultLast, year: y);
    final current = parseFrostDate(last, year: y);
    if (defaults == null || current == null) return 0;
    return current.difference(defaults).inDays;
  }

  FrostDates copyWith({
    String? overrideLast,
    String? overrideFirst,
    bool clearOverrides = false,
  }) {
    return FrostDates(
      zone: zone,
      defaultLast: defaultLast,
      defaultFirst: defaultFirst,
      overrideLast: clearOverrides ? null : (overrideLast ?? this.overrideLast),
      overrideFirst:
          clearOverrides ? null : (overrideFirst ?? this.overrideFirst),
    );
  }
}

FrostDates defaultFrostDatesForZone(String zone) {
  final normalized = normalizeZone(zone);
  final table = AppConstants.frostDates[normalized];
  if (table == null) {
    return FrostDates(
      zone: normalized,
      defaultLast: '—',
      defaultFirst: '—',
    );
  }
  return FrostDates(
    zone: normalized,
    defaultLast: table['last']!,
    defaultFirst: table['first']!,
  );
}

DateTime? parseFrostDate(String? value, {int? year}) {
  return parseCalendarDate(value, year: year ?? DateTime.now().year);
}

DateTime? parseCalendarDate(String? value, {required int year}) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.toUpperCase() == 'N/A') return null;
  final first = trimmed.split(RegExp(r'[–-]')).first.trim();
  final parts = first.split(RegExp(r'\s+'));
  if (parts.length < 2) return null;
  final month = monthFromCalendarDate(parts[0]);
  final day = int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), ''));
  if (month == null || day == null) return null;
  return DateTime(year, month, day);
}

String formatFrostDate(DateTime date) =>
    '${_monthNames[date.month - 1]} ${date.day}';

String? shiftCalendarDate(String? value, int days, {required int year}) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.toUpperCase() == 'N/A') return value;
  if (days == 0) return value;

  final rangeParts = trimmed.split(RegExp(r'\s*[–-]\s*'));
  if (rangeParts.length == 2 &&
      parseCalendarDate(rangeParts[0], year: year) != null &&
      parseCalendarDate(rangeParts[1], year: year) != null) {
    final start = parseCalendarDate(rangeParts[0], year: year)!
        .add(Duration(days: days));
    final end =
        parseCalendarDate(rangeParts[1], year: year)!.add(Duration(days: days));
    return '${formatFrostDate(start)}–${formatFrostDate(end)}';
  }

  final parsed = parseCalendarDate(trimmed, year: year);
  if (parsed == null) return value;
  return formatFrostDate(parsed.add(Duration(days: days)));
}

PlantCalendar shiftPlantCalendar(
  PlantCalendar calendar,
  int days, {
  int? year,
}) {
  final y = year ?? DateTime.now().year;
  return PlantCalendar(
    indoorStart: shiftCalendarDate(calendar.indoorStart, days, year: y) ??
        calendar.indoorStart,
    transplant:
        shiftCalendarDate(calendar.transplant, days, year: y) ?? calendar.transplant,
    harvest: shiftCalendarDate(calendar.harvest, days, year: y) ?? calendar.harvest,
  );
}

/// Calendar dates for [zone]. Frost overrides apply only to the user's own zone.
PlantCalendar? calendarWithFrost({
  required Plant plant,
  required String zone,
  required String userZone,
  required FrostDates frost,
  int? year,
}) {
  final base = calendarForZone(plant, zone);
  if (base == null) return null;
  if (normalizeZone(zone) != normalizeZone(userZone)) return base;
  return shiftPlantCalendar(base, frost.lastFrostShiftDays(year: year), year: year);
}

class FrostDatesStore {
  static Future<FrostDates> load(String zone) async {
    final defaults = defaultFrostDatesForZone(zone);
    final prefs = await SharedPreferences.getInstance();
    final storedZone = prefs.getString(frostOverrideZoneKey);
    if (storedZone != null && normalizeZone(storedZone) != defaults.zone) {
      return defaults;
    }
    return FrostDates(
      zone: defaults.zone,
      defaultLast: defaults.defaultLast,
      defaultFirst: defaults.defaultFirst,
      overrideLast: prefs.getString(frostOverrideLastKey),
      overrideFirst: prefs.getString(frostOverrideFirstKey),
    );
  }

  static Future<FrostDates> save({
    required String zone,
    required String last,
    required String first,
  }) async {
    final defaults = defaultFrostDatesForZone(zone);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(frostOverrideZoneKey, defaults.zone);
    if (last == defaults.defaultLast) {
      await prefs.remove(frostOverrideLastKey);
    } else {
      await prefs.setString(frostOverrideLastKey, last);
    }
    if (first == defaults.defaultFirst) {
      await prefs.remove(frostOverrideFirstKey);
    } else {
      await prefs.setString(frostOverrideFirstKey, first);
    }
    return load(zone);
  }

  static Future<FrostDates> reset(String zone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(frostOverrideLastKey);
    await prefs.remove(frostOverrideFirstKey);
    await prefs.remove(frostOverrideZoneKey);
    return defaultFrostDatesForZone(zone);
  }
}

final frostDatesProvider = FutureProvider<FrostDates>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final zone = prefs.getString('user_zone');
  if (zone == null || zone.isEmpty) {
    return const FrostDates(
      zone: '',
      defaultLast: '—',
      defaultFirst: '—',
    );
  }
  return FrostDatesStore.load(zone);
});
