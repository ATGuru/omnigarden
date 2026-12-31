import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/auth/zip_lookup.dart';

void main() {
  test('local ZIP lookup covers Midwest prefixes used by the app', () {
    expect(localZipLookup('46802')?['zone'], 'Zone 6a');
    expect(localZipLookup('46526')?['zone'], 'Zone 5b');
    expect(localZipLookup('50309')?['zone'], 'Zone 5a');
    expect(localZipLookup('12'), isNull);
  });
}
