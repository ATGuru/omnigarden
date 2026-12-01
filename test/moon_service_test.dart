import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/shared/utils/moon_service.dart';

void main() {
  test('reference new moon lands in the new-moon window', () {
    final date = DateTime.utc(2000, 1, 6, 18, 14);
    final age = MoonService.moonAge(date);

    expect(age, inInclusiveRange(0, 29.53058867));
    expect(age < 1.85 || age > 29.0, isTrue);

    final phase = MoonService.forDate(date);
    expect(phase.name, 'New Moon');
    expect(phase.emoji, '🌑');
    expect(phase.illumination, inInclusiveRange(0, 100));
  });

  test('age and illumination stay in range across a month', () {
    final start = DateTime.utc(2026, 6, 1);
    for (var i = 0; i < 30; i++) {
      final date = start.add(Duration(days: i));
      final age = MoonService.moonAge(date);
      final phase = MoonService.forDate(date);

      expect(age, inInclusiveRange(0, 29.53058867));
      expect(phase.illumination, inInclusiveRange(0, 100));
      expect(phase.name, isNotEmpty);
      expect(phase.recommendation, isNotEmpty);
    }
  });

  test('a full moon recommends planting root crops', () {
    MoonPhase? full;
    final start = DateTime.utc(2026, 1, 1);
    for (var i = 0; i < 40; i++) {
      final phase = MoonService.forDate(start.add(Duration(days: i)));
      if (phase.name == 'Full Moon') {
        full = phase;
        break;
      }
    }

    expect(full, isNotNull);
    expect(full!.recommendation, 'Plant Root Crops');
    expect(full.illumination, greaterThan(90));
  });

  test('next30Days returns one entry per day', () {
    final days = MoonService.next30Days();
    expect(days, hasLength(30));
    expect(days.first['phase'], isA<MoonPhase>());
    expect(days.first['date'], isA<DateTime>());
  });
}
