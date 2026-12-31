import 'local_catalog.dart';
import 'models/plant.dart';

const customVarietyPrefix = 'custom:';

bool isCustomVarietyId(String id) => id.startsWith(customVarietyPrefix);

class CustomVariety {
  final String id;
  final String name;
  final String? basedOnPlantId;
  final String latinName;
  final String emoji;
  final String category;
  final String sunRequirement;
  final String waterNeeds;
  final String matureHeight;
  final int daysToMaturity;
  final String? notes;
  final Map<String, PlantCalendar> calendarByZone;

  const CustomVariety({
    required this.id,
    required this.name,
    this.basedOnPlantId,
    this.latinName = '',
    this.emoji = '🌱',
    this.category = '',
    this.sunRequirement = 'Full Sun',
    this.waterNeeds = 'Medium',
    this.matureHeight = 'Varies',
    this.daysToMaturity = 60,
    this.notes,
    this.calendarByZone = const {},
  });

  CustomVariety copyWith({
    String? name,
    String? notes,
    int? daysToMaturity,
  }) {
    return CustomVariety(
      id: id,
      name: name ?? this.name,
      basedOnPlantId: basedOnPlantId,
      latinName: latinName,
      emoji: emoji,
      category: category,
      sunRequirement: sunRequirement,
      waterNeeds: waterNeeds,
      matureHeight: matureHeight,
      daysToMaturity: daysToMaturity ?? this.daysToMaturity,
      notes: notes ?? this.notes,
      calendarByZone: calendarByZone,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'basedOnPlantId': basedOnPlantId,
        'latinName': latinName,
        'emoji': emoji,
        'category': category,
        'sunRequirement': sunRequirement,
        'waterNeeds': waterNeeds,
        'matureHeight': matureHeight,
        'daysToMaturity': daysToMaturity,
        'notes': notes,
        'calendarByZone': calendarByZone.map(
          (zone, calendar) => MapEntry(zone, calendar.toJson()),
        ),
      };

  factory CustomVariety.fromJson(Map<String, dynamic> json) {
    final rawCalendar = json['calendarByZone'];
    final calendar = <String, PlantCalendar>{};
    if (rawCalendar is Map) {
      rawCalendar.forEach((key, value) {
        if (value is Map) {
          calendar[key.toString()] = PlantCalendar.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }
    return CustomVariety(
      id: json['id'] as String,
      name: json['name'] as String,
      basedOnPlantId: json['basedOnPlantId'] as String?,
      latinName: (json['latinName'] as String?) ?? '',
      emoji: (json['emoji'] as String?) ?? '🌱',
      category: (json['category'] as String?) ?? '',
      sunRequirement: (json['sunRequirement'] as String?) ?? 'Full Sun',
      waterNeeds: (json['waterNeeds'] as String?) ?? 'Medium',
      matureHeight: (json['matureHeight'] as String?) ?? 'Varies',
      daysToMaturity: (json['daysToMaturity'] as num?)?.toInt() ?? 60,
      notes: json['notes'] as String?,
      calendarByZone: calendar,
    );
  }

  Map<String, PlantCalendar> resolvedCalendar() {
    if (calendarByZone.isNotEmpty) return calendarByZone;
    return calendarsForDaysToHarvest(
      daysToMaturity: daysToMaturity,
      category: category,
    );
  }

  Plant toPlant() {
    return Plant(
      id: id,
      commonName: name,
      latinName: latinName,
      emoji: emoji,
      sunRequirement: sunRequirement,
      waterNeeds: waterNeeds,
      matureHeight: matureHeight,
      category: category,
      daysToMaturity: daysToMaturity,
      funFact: notes,
      calendarByZone: resolvedCalendar(),
      varieties: [
        PlantVariety(
          id: id,
          name: name,
          description: notes,
          daysToMaturity: '$daysToMaturity days',
        ),
      ],
    );
  }
}

CustomVariety varietyFromCatalogPlant({
  required String id,
  required String name,
  required Plant base,
  String? notes,
  int? daysToMaturity,
}) {
  return CustomVariety(
    id: id,
    name: name,
    basedOnPlantId: base.id,
    latinName: base.latinName,
    emoji: base.emoji,
    category: base.category,
    sunRequirement: base.sunRequirement,
    waterNeeds: base.waterNeeds,
    matureHeight: base.matureHeight,
    daysToMaturity: daysToMaturity ?? base.daysToMaturity,
    notes: notes,
    calendarByZone: base.calendarByZone,
  );
}

CustomVariety freeformVariety({
  required String id,
  required String name,
  String category = 'Vegetables',
  String sunRequirement = 'Full Sun',
  String waterNeeds = 'Medium',
  int daysToMaturity = 60,
  String? notes,
  Map<String, PlantCalendar> calendarByZone = const {},
}) {
  return CustomVariety(
    id: id,
    name: name,
    category: category,
    sunRequirement: sunRequirement,
    waterNeeds: waterNeeds,
    daysToMaturity: daysToMaturity,
    notes: notes,
    calendarByZone: calendarByZone.isNotEmpty
        ? calendarByZone
        : calendarsForDaysToHarvest(
            daysToMaturity: daysToMaturity,
            category: category,
          ),
  );
}

List<Plant> mergeCustomVarieties(List<Plant> catalog, List<CustomVariety> custom) {
  final extras = custom.map((variety) => variety.toPlant()).toList();
  return [...extras, ...catalog];
}

List<Plant> searchCustomVarieties(List<CustomVariety> custom, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) {
    return custom.map((variety) => variety.toPlant()).toList();
  }
  return custom
      .where((variety) {
        return variety.name.toLowerCase().contains(needle) ||
            variety.latinName.toLowerCase().contains(needle) ||
            variety.category.toLowerCase().contains(needle);
      })
      .map((variety) => variety.toPlant())
      .toList();
}
