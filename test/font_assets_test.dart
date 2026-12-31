import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bundled display fonts are real TrueType files', () {
    const required = [
      'assets/fonts/PlayfairDisplay-BoldItalic.ttf',
      'assets/fonts/PlayfairDisplay-BlackItalic.ttf',
      'assets/fonts/DMSans-SemiBold.ttf',
      'assets/fonts/DMSans-Regular.ttf',
    ];

    for (final path in required) {
      final bytes = File(path).readAsBytesSync();
      expect(bytes.length, greaterThan(10000), reason: path);
      expect(bytes.sublist(0, 4), [0, 1, 0, 0], reason: path);
    }
  });
}
