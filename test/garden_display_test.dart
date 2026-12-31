import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/gardens/garden_display.dart';
import 'package:omnigarden/features/gardens/models/garden.dart';

void main() {
  test('garden plant pages show the garden name instead of the id', () {
    const gardens = [
      Garden(
        id: '1798714614436986',
        userId: 'guest-local',
        name: 'Test Garden',
        emoji: '🌱',
      ),
    ];

    expect(
      gardenDisplayName(
        gardenId: '1798714614436986',
        passedName: '1798714614436986',
        gardens: gardens,
      ),
      'Test Garden',
    );
    expect(
      gardenDisplayName(
        gardenId: '1798714614436986',
        passedName: '1798714614436986',
      ),
      'Garden',
    );
  });
}
