import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/core/constants/app_constants.dart';

void main() {
  test('catalog label is the trimmed v1.0.1 figure', () {
    expect(AppConstants.plantCatalogLabel, '1,700+');
  });

  test('zone coverage label matches the frost-date table', () {
    final zones = AppConstants.frostDates.keys.toList();
    expect(zones.first, 'Zone 3a');
    expect(zones.last, 'Zone 9b');
    expect(AppConstants.zoneCoverageLabel, 'US Zones 3a–9b');
    expect(zones, isNot(contains('Zone 10a')));
    expect(zones, isNot(contains('Zone 10b')));

    for (final dates in AppConstants.frostDates.values) {
      expect(dates['last'], isNotNull);
      expect(dates['first'], isNotNull);
      expect(dates['last']!.isNotEmpty, isTrue);
      expect(dates['first']!.isNotEmpty, isTrue);
    }
  });
}
