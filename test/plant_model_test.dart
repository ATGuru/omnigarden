import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/plants/models/plant.dart';

void main() {
  test('Plant.fromJson reads nested calendar, stages, and varieties', () {
    final plant = Plant.fromJson({
      'id': 'p1',
      'commonName': 'Tomato',
      'latinName': 'Solanum lycopersicum',
      'emoji': '🍅',
      'sunRequirement': 'Full Sun',
      'waterNeeds': 'Medium',
      'matureHeight': '3–6 ft',
      'daysToMaturity': 80,
      'companions': ['Basil'],
      'stages': [
        {
          'name': 'Seed',
          'emoji': '🌱',
          'weekRange': 'Week 0–2',
          'description': 'Sow indoors',
        },
      ],
      'calendarByZone': {
        'Zone 6a': {
          'indoorStart': 'Mar 1',
          'transplant': 'May 10',
          'harvest': 'Jul 20',
        },
      },
      'varieties': [
        {'id': 'v1', 'name': 'Roma', 'daysToMaturity': '75 days'},
      ],
    });

    expect(plant.commonName, 'Tomato');
    expect(plant.companions, ['Basil']);
    expect(plant.stages.single.weekRange, 'Week 0–2');
    expect(plant.calendarByZone['Zone 6a']!.transplant, 'May 10');
    expect(plant.varieties.single.name, 'Roma');
    expect(plant.toJson()['daysToMaturity'], 80);
  });

  test('omitted plant lists default to empty', () {
    final plant = Plant.fromJson({
      'id': 'p2',
      'commonName': 'Basil',
      'latinName': 'Ocimum basilicum',
      'emoji': '🌿',
      'sunRequirement': 'Full Sun',
      'waterNeeds': 'Medium',
      'matureHeight': '1–2 ft',
      'daysToMaturity': 60,
    });

    expect(plant.companions, isEmpty);
    expect(plant.stages, isEmpty);
    expect(plant.calendarByZone, isEmpty);
    expect(plant.varieties, isEmpty);
    expect(plant.imageUrl, isNull);
    expect(plant.funFact, isNull);
  });
}
