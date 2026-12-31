import '../plants/models/plant.dart';
import 'frost_dates.dart';

enum GardenTaskKind { sow, transplant, harvest, reminder }

class GardenTaskPlant {
  const GardenTaskPlant({
    required this.gardenId,
    required this.gardenName,
    required this.gardenEmoji,
    required this.gardenPlantId,
    required this.plantId,
    required this.displayName,
    required this.emoji,
    required this.calendar,
  });

  final String gardenId;
  final String gardenName;
  final String gardenEmoji;
  final String gardenPlantId;
  final String plantId;
  final String displayName;
  final String emoji;
  final PlantCalendar? calendar;
}

class GardenTask {
  const GardenTask({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
    required this.date,
    required this.gardenId,
    required this.gardenName,
    required this.gardenEmoji,
    this.gardenPlantId,
    this.plantId,
    this.done = false,
  });

  final String id;
  final GardenTaskKind kind;
  final String title;
  final String detail;
  final DateTime date;
  final String gardenId;
  final String gardenName;
  final String gardenEmoji;
  final String? gardenPlantId;
  final String? plantId;
  final bool done;

  GardenTask copyWith({bool? done}) {
    return GardenTask(
      id: id,
      kind: kind,
      title: title,
      detail: detail,
      date: date,
      gardenId: gardenId,
      gardenName: gardenName,
      gardenEmoji: gardenEmoji,
      gardenPlantId: gardenPlantId,
      plantId: plantId,
      done: done ?? this.done,
    );
  }
}

class GardenTaskGroup {
  const GardenTaskGroup({
    required this.gardenId,
    required this.gardenName,
    required this.gardenEmoji,
    required this.tasks,
  });

  final String gardenId;
  final String gardenName;
  final String gardenEmoji;
  final List<GardenTask> tasks;
}

/// Sunday-start week that contains [date].
DateTime startOfWeek(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday % 7));
}

DateTime endOfWeek(DateTime date) =>
    startOfWeek(date).add(const Duration(days: 6));

bool dateInWeek(DateTime date, DateTime weekStart) {
  final start = startOfWeek(weekStart);
  final end = start.add(const Duration(days: 7));
  final day = DateTime(date.year, date.month, date.day);
  return !day.isBefore(start) && day.isBefore(end);
}

String weekRangeLabel(DateTime weekStart) {
  final start = startOfWeek(weekStart);
  final end = endOfWeek(weekStart);
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  if (start.month == end.month) {
    return '${months[start.month - 1]} ${start.day}–${end.day}, ${start.year}';
  }
  return '${months[start.month - 1]} ${start.day} – ${months[end.month - 1]} ${end.day}, ${end.year}';
}

String taskKindLabel(GardenTaskKind kind) {
  switch (kind) {
    case GardenTaskKind.sow:
      return 'Sow';
    case GardenTaskKind.transplant:
      return 'Transplant';
    case GardenTaskKind.harvest:
      return 'Harvest';
    case GardenTaskKind.reminder:
      return 'Reminder';
  }
}

String gardenTaskId({
  required GardenTaskKind kind,
  required String gardenId,
  required String gardenPlantId,
  required int year,
}) {
  return '${kind.name}|$gardenId|$gardenPlantId|$year';
}

DateTime? _dateInYear(String? value, int year) =>
    parseCalendarDate(value, year: year);

List<GardenTask> buildGardenTasks({
  required List<GardenTaskPlant> plants,
  required FrostDates frost,
  required DateTime weekStart,
  Set<String> completedIds = const {},
  bool weeklyReminderEnabled = true,
}) {
  final start = startOfWeek(weekStart);
  final year = start.year;
  final tasks = <GardenTask>[];

  for (final plant in plants) {
    final calendar = plant.calendar;
    if (calendar == null) continue;

    void addPlantTask({
      required GardenTaskKind kind,
      required String? rawDate,
      required String title,
      required String detail,
    }) {
      var date = _dateInYear(rawDate, year);
      if (date == null) return;
      if (!dateInWeek(date, start) && start.month == 12 && date.month == 1) {
        date = _dateInYear(rawDate, year + 1);
      }
      if (date == null || !dateInWeek(date, start)) {
        final previousYear = _dateInYear(rawDate, year - 1);
        if (previousYear != null && dateInWeek(previousYear, start)) {
          date = previousYear;
        } else {
          return;
        }
      }
      final id = gardenTaskId(
        kind: kind,
        gardenId: plant.gardenId,
        gardenPlantId: plant.gardenPlantId,
        year: date.year,
      );
      tasks.add(
        GardenTask(
          id: id,
          kind: kind,
          title: title,
          detail: detail,
          date: date,
          gardenId: plant.gardenId,
          gardenName: plant.gardenName,
          gardenEmoji: plant.gardenEmoji,
          gardenPlantId: plant.gardenPlantId,
          plantId: plant.plantId,
          done: completedIds.contains(id),
        ),
      );
    }

    final indoor = calendar.indoorStart;
    final transplant = calendar.transplant;
    final harvest = calendar.harvest;
    final hasIndoor = parseCalendarDate(indoor, year: year) != null;

    if (hasIndoor) {
      addPlantTask(
        kind: GardenTaskKind.sow,
        rawDate: indoor,
        title: 'Sow ${plant.displayName} indoors',
        detail: '${plant.emoji} Start seeds inside',
      );
    } else if (parseCalendarDate(transplant, year: year) != null) {
      addPlantTask(
        kind: GardenTaskKind.sow,
        rawDate: transplant,
        title: 'Sow ${plant.displayName}',
        detail: '${plant.emoji} Direct sow or plant out',
      );
    }

    if (hasIndoor && parseCalendarDate(transplant, year: year) != null) {
      addPlantTask(
        kind: GardenTaskKind.transplant,
        rawDate: transplant,
        title: 'Transplant ${plant.displayName}',
        detail: '${plant.emoji} Move outside after frost',
      );
    }

    addPlantTask(
      kind: GardenTaskKind.harvest,
      rawDate: harvest,
      title: 'Harvest ${plant.displayName}',
      detail: '${plant.emoji} Check if it is ready',
    );
  }

  void addReminder({
    required String id,
    required DateTime? date,
    required String title,
    required String detail,
  }) {
    if (date == null || !dateInWeek(date, start)) return;
    tasks.add(
      GardenTask(
        id: id,
        kind: GardenTaskKind.reminder,
        title: title,
        detail: detail,
        date: date,
        gardenId: 'reminders',
        gardenName: 'Reminders',
        gardenEmoji: '🔔',
        done: completedIds.contains(id),
      ),
    );
  }

  addReminder(
    id: 'reminder|last-frost|$year',
    date: parseFrostDate(frost.last, year: year),
    title: 'Last spring frost',
    detail: 'Watch tender plants around ${frost.last}',
  );
  addReminder(
    id: 'reminder|first-frost|$year',
    date: parseFrostDate(frost.first, year: year),
    title: 'First fall frost',
    detail: 'Protect or harvest tender crops around ${frost.first}',
  );

  if (weeklyReminderEnabled) {
    final sunday = start;
    addReminder(
      id: 'reminder|weekly|${sunday.year}-${sunday.month}-${sunday.day}',
      date: sunday,
      title: 'Weekly garden check',
      detail: 'Walk the garden and see what needs doing',
    );
  }

  tasks.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    return a.title.compareTo(b.title);
  });
  return tasks;
}

List<GardenTaskGroup> groupTasksByGarden(List<GardenTask> tasks) {
  final order = <String>[];
  final grouped = <String, List<GardenTask>>{};
  for (final task in tasks) {
    grouped.putIfAbsent(task.gardenId, () {
      order.add(task.gardenId);
      return <GardenTask>[];
    }).add(task);
  }

  final groups = order.map((id) {
    final items = grouped[id]!
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        if (byDate != 0) return byDate;
        return a.title.compareTo(b.title);
      });
    final first = items.first;
    return GardenTaskGroup(
      gardenId: first.gardenId,
      gardenName: first.gardenName,
      gardenEmoji: first.gardenEmoji,
      tasks: items,
    );
  }).toList();

  groups.sort((a, b) {
    if (a.gardenId == 'reminders') return 1;
    if (b.gardenId == 'reminders') return -1;
    return a.gardenName.toLowerCase().compareTo(b.gardenName.toLowerCase());
  });
  return groups;
}

/// Drop completed-task ids that belong to a deleted garden or plant.
Set<String> pruneCompletedTaskIds({
  required Set<String> completedIds,
  required Set<String> liveGardenIds,
  required Set<String> liveGardenPlantIds,
}) {
  return completedIds.where((id) {
    final parts = id.split('|');
    if (parts.isEmpty) return false;
    if (parts.first == 'reminder') return true;
    if (parts.length < 4) return false;
    final gardenId = parts[1];
    final gardenPlantId = parts[2];
    return liveGardenIds.contains(gardenId) &&
        liveGardenPlantIds.contains(gardenPlantId);
  }).toSet();
}

List<GardenTask> tasksForLiveGardens({
  required List<GardenTask> tasks,
  required Set<String> liveGardenIds,
  required Set<String> liveGardenPlantIds,
}) {
  return tasks.where((task) {
    if (task.kind == GardenTaskKind.reminder) return true;
    if (!liveGardenIds.contains(task.gardenId)) return false;
    final plantId = task.gardenPlantId;
    if (plantId == null) return false;
    return liveGardenPlantIds.contains(plantId);
  }).toList();
}
