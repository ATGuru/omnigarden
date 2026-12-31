import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('published copy no longer uses the old catalog size or download link', () {
    final files = [
      File('README.md'),
      ...Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .where((file) => !file.path.endsWith('.g.dart'))
          .where((file) => !file.path.endsWith('.freezed.dart')),
    ];

    final stale = <String>[];
    for (final file in files) {
      final text = file.readAsStringSync();
      const needles = [
        '2,200',
        'v1.0.0-beta',
        '1.0.0 Beta',
        'omnigarden.app',
        'Play Store',
        'Google Play',
        'Midwest',
        'Skip — use default (Zone 6a)',
        "Skip — use default (Zone 6a)",
      ];
      for (final needle in needles) {
        if (text.contains(needle)) {
          stale.add('${file.path}: $needle');
        }
      }
    }

    expect(stale, isEmpty);
  });

  test('settings version matches pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final settings =
        File('lib/features/settings/screens/settings_screen.dart').readAsStringSync();
    final readme = File('README.md').readAsStringSync();

    expect(pubspec, contains('version: 1.0.1+1'));
    expect(settings, contains('1.0.1 (Beta)'));
    expect(readme, contains('v1.0.1-beta/omnigarden-v1.0.1.apk'));
    expect(readme, contains('1,700+'));
  });
}
