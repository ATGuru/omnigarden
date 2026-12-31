import '../plants/models/plant.dart';

/// Spacing used by the bed planner. Catalog text wins when it is present.
class PlantSpacing {
  const PlantSpacing({
    required this.label,
    required this.inchesApart,
    required this.rowInches,
    required this.cells,
  });

  final String label;
  final int inchesApart;
  final int rowInches;
  final int cells;
}

PlantSpacing spacingForPlant(Plant plant) {
  final catalog = plant.spacing?.trim();
  if (catalog != null && catalog.isNotEmpty) {
    final inches = _firstInches(catalog) ?? _fallbackInches(plant);
    return PlantSpacing(
      label: catalog,
      inchesApart: inches,
      rowInches: _rowInches(catalog) ?? (inches * 1.5).round(),
      cells: _cellsForInches(inches),
    );
  }
  final inches = _fallbackInches(plant);
  return PlantSpacing(
    label: '$inches inches apart, rows ${(inches * 1.5).round()} inches',
    inchesApart: inches,
    rowInches: (inches * 1.5).round(),
    cells: _cellsForInches(inches),
  );
}

int _cellsForInches(int inches) {
  if (inches >= 24) return 2;
  return 1;
}

int _fallbackInches(Plant plant) {
  final name = plant.commonName.toLowerCase();
  if (name.contains('tomato') ||
      name.contains('pepper') ||
      name.contains('squash') ||
      name.contains('cucumber') ||
      name.contains('corn')) {
    return 24;
  }
  if (name.contains('lettuce') ||
      name.contains('spinach') ||
      name.contains('radish') ||
      name.contains('carrot') ||
      name.contains('bean')) {
    return 6;
  }
  final height = plant.matureHeight.toLowerCase();
  if (height.contains('6') || height.contains('5') || height.contains('tall')) {
    return 24;
  }
  if (height.contains('3') || height.contains('4') || height.contains('2')) {
    return 18;
  }
  return 12;
}

int? _firstInches(String text) {
  final match = RegExp(r'(\d+)\s*(?:–|-|to)?\s*(\d+)?\s*(?:in|inch)',
          caseSensitive: false)
      .firstMatch(text);
  if (match == null) {
    final bare = RegExp(r'(\d+)').firstMatch(text);
    return bare == null ? null : int.tryParse(bare.group(1)!);
  }
  final high = match.group(2);
  if (high != null) return int.tryParse(high);
  return int.tryParse(match.group(1)!);
}

int? _rowInches(String text) {
  final match = RegExp(
    r'rows?\s*(\d+)\s*(?:–|-|to)?\s*(\d+)?\s*(?:in|inch|ft)?',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return null;
  final high = match.group(2) ?? match.group(1);
  final value = int.tryParse(high ?? '');
  if (value == null) return null;
  if (text.toLowerCase().contains('ft') && value <= 6) return value * 12;
  return value;
}

bool isTenderPlant(Plant plant) {
  final frost = (plant.frostTolerance ?? '').toLowerCase();
  if (frost.contains('sensitive') ||
      frost.contains('tender') ||
      frost.contains('after last frost') ||
      frost.contains('after soil')) {
    return true;
  }
  if (frost.contains('hardy') || frost.contains('tolerant')) return false;
  final name = plant.commonName.toLowerCase();
  return name.contains('tomato') ||
      name.contains('pepper') ||
      name.contains('basil') ||
      name.contains('cucumber') ||
      name.contains('squash') ||
      name.contains('bean');
}
