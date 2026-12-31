import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/calendar/frost_dates.dart';
import 'package:omnigarden/features/calendar/garden_task_store.dart';
import 'package:omnigarden/features/calendar/garden_tasks.dart';
import 'package:omnigarden/features/plants/models/plant.dart';
import 'package:omnigarden/shared/utils/local_garden_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

GardenTaskPlant _tomato({
  String gardenId = 'g1',
  String gardenName = 'Back Bed',
  String gardenPlantId = 'gp1',
}) {
  return GardenTaskPlant(
    gardenId: gardenId,
    gardenName: gardenName,
    gardenEmoji: '🌿',
    gardenPlantId: gardenPlantId,
    plantId: 'local-tomato',
    displayName: 'Tomato',
    emoji: '🍅',
    calendar: const PlantCalendar(
      indoorStart: 'Mar 7',
      transplant: 'Apr 25',
      harvest: 'Jul 9',
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('week starts on Sunday and labels the range', () {
    final thursday = DateTime(2026, 12, 31);
    expect(startOfWeek(thursday), DateTime(2026, 12, 27));
    expect(endOfWeek(thursday), DateTime(2027, 1, 2));
    expect(weekRangeLabel(thursday), 'Dec 27 – Jan 2, 2027');
  });

  test('this week lists sow, transplant, and harvest jobs sorted by date', () {
    final frost = defaultFrostDatesForZone('Zone 6a');
    final tasks = buildGardenTasks(
      plants: [_tomato()],
      frost: frost,
      weekStart: DateTime(2026, 4, 22),
      weeklyReminderEnabled: false,
    );

    expect(tasks, isNotEmpty);
    expect(tasks.first.kind, GardenTaskKind.transplant);
    expect(tasks.first.title, contains('Tomato'));
    expect(
      tasks.map((task) => task.date).toList(),
      orderedEquals(
        [...tasks.map((task) => task.date)]..sort(),
      ),
    );
  });

  test('tasks group by garden and keep reminders in their own group', () {
    final frost = defaultFrostDatesForZone('Zone 6a');
    final tasks = buildGardenTasks(
      plants: [
        _tomato(),
        _tomato(
          gardenId: 'g2',
          gardenName: 'Patio',
          gardenPlantId: 'gp2',
        ),
      ],
      frost: frost,
      weekStart: DateTime(2026, 4, 19),
    );
    final groups = groupTasksByGarden(tasks);
    expect(groups.map((group) => group.gardenName), containsAll(['Back Bed', 'Patio']));
    expect(groups.last.gardenName, 'Reminders');
  });

  test('marking a task done is stored on the phone', () async {
    final store = GardenTaskStore();
    await store.setDone('transplant|g1|gp1|2026', true);
    expect(await store.completedIds(), contains('transplant|g1|gp1|2026'));
    await store.setDone('transplant|g1|gp1|2026', false);
    expect(await store.completedIds(), isEmpty);
  });

  test('deleting a plant or garden drops its completed tasks', () async {
    final gardens = LocalGardenStore();
    final garden = await gardens.createGarden(name: 'Back Bed', emoji: '🌿');
    final plant = await gardens.addPlant(
      gardenId: garden.id,
      plantId: 'local-tomato',
      commonName: 'Tomato',
      latinName: 'Solanum lycopersicum',
      emoji: '🍅',
    );
    final taskId = gardenTaskId(
      kind: GardenTaskKind.transplant,
      gardenId: garden.id,
      gardenPlantId: plant['id'] as String,
      year: 2026,
    );
    final tasks = GardenTaskStore();
    await tasks.setDone(taskId, true);

    await gardens.removePlant(gardenId: garden.id, plantId: 'local-tomato');
    final afterPlant = await tasks.pruneToLiveGardens(gardens);
    expect(afterPlant, isEmpty);

    await tasks.setDone(taskId, true);
    await gardens.deleteGarden(garden.id);
    final afterGarden = await tasks.pruneToLiveGardens(gardens);
    expect(afterGarden, isEmpty);
  });

  test('stale tasks are filtered out when the plant is gone', () {
    final live = tasksForLiveGardens(
      tasks: [
        GardenTask(
          id: 'transplant|g1|gp1|2026',
          kind: GardenTaskKind.transplant,
          title: 'Transplant Tomato',
          detail: 'Move outside',
          date: DateTime(2026, 4, 25),
          gardenId: 'g1',
          gardenName: 'Back Bed',
          gardenEmoji: '🌿',
          gardenPlantId: 'gp1',
        ),
      ],
      liveGardenIds: {'g1'},
      liveGardenPlantIds: {},
    );
    expect(live, isEmpty);
  });

  test('frost override moves transplant tasks to the new week', () async {
    await FrostDatesStore.save(
      zone: 'Zone 6a',
      last: 'May 2',
      first: 'Oct 25',
    );
    final frost = await FrostDatesStore.load('Zone 6a');
    final shifted = shiftPlantCalendar(
      const PlantCalendar(
        indoorStart: 'Mar 7',
        transplant: 'Apr 25',
        harvest: 'Jul 9',
      ),
      frost.lastFrostShiftDays(year: 2026),
      year: 2026,
    );

    final originalWeek = buildGardenTasks(
      plants: [_tomato()],
      frost: defaultFrostDatesForZone('Zone 6a'),
      weekStart: DateTime(2026, 4, 22),
      weeklyReminderEnabled: false,
    );
    expect(
      originalWeek.any((task) => task.kind == GardenTaskKind.transplant),
      isTrue,
    );

    final moved = buildGardenTasks(
      plants: [
        GardenTaskPlant(
          gardenId: 'g1',
          gardenName: 'Back Bed',
          gardenEmoji: '🌿',
          gardenPlantId: 'gp1',
          plantId: 'local-tomato',
          displayName: 'Tomato',
          emoji: '🍅',
          calendar: shifted,
        ),
      ],
      frost: frost,
      weekStart: DateTime(2026, 4, 22),
      weeklyReminderEnabled: false,
    );
    expect(
      moved.any((task) => task.kind == GardenTaskKind.transplant),
      isFalse,
    );
  });
}
