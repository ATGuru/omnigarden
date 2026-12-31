import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/auth/zip_lookup.dart';

void main() {
  test('local ZIP lookup covers several US regions', () {
    expect(localZipLookup('46802')?['zone'], 'Zone 6a');
    expect(localZipLookup('46526')?['zone'], 'Zone 5b');
    expect(localZipLookup('50309')?['zone'], 'Zone 5a');
    expect(localZipLookup('94102')?['zone'], 'Zone 9b');
    expect(localZipLookup('78701')?['zone'], 'Zone 8a');
    expect(localZipLookup('10001')?['zone'], 'Zone 6b');
    expect(localZipLookup('12'), isNull);
  });

  test('an unknown ZIP prefix does not fall back to Zone 6a', () {
    expect(localZipLookup('00000'), isNull);
    expect(_zoneForUnknown(), isNull);
  });
}

String? _zoneForUnknown() => localZipLookup('00000')?['zone'];
