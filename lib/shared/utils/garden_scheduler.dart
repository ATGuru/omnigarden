import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/calendar/frost_dates.dart';
import '../../features/plants/models/plant.dart';
import '../../features/settings/notification_preferences.dart';
import 'local_garden_store.dart';
import 'notification_service.dart';
import 'supabase_service.dart';

final gardenSchedulerProvider = Provider<GardenScheduler>((ref) {
  return GardenScheduler(
    ref.read(notificationServiceProvider),
    store: ref.read(localGardenStoreProvider),
    plants: ref.read(plantServiceProvider),
  );
});

class _ReminderPlant {
  const _ReminderPlant({
    required this.gardenId,
    required this.gardenPlantId,
    required this.name,
    required this.emoji,
    required this.calendar,
  });

  final String gardenId;
  final String gardenPlantId;
  final String name;
  final String emoji;
  final PlantCalendar calendar;
}

class GardenScheduler {
  GardenScheduler(
    this._notifications, {
    LocalGardenStore? store,
    PlantService? plants,
  })  : _store = store ?? LocalGardenStore(),
        _plants = plants ?? PlantService();

  final NotificationService _notifications;
  final LocalGardenStore _store;
  final PlantService _plants;

  /// Call this on login, guest start, frost-date changes, and after any garden change.
  Future<void> scheduleAll(String userId, String zone) async {
    final reminderPrefs = await NotificationPreferences.load();
    if (reminderPrefs.allDisabled) {
      await _notifications.cancelAll();
      await NotificationPreferences.saveScheduledIds(
        indoorIds: const [],
        transplantIds: const [],
        harvestIds: const [],
        weeklyIds: const [],
      );
      return;
    }

    List<_ReminderPlant> plants;
    try {
      plants = await _loadPlants(userId, zone);
    } catch (_) {
      // Keep the last successful reminders if plants cannot be loaded.
      return;
    }

    final indoorIds = <int>[];
    final transplantIds = <int>[];
    final harvestIds = <int>[];
    final weeklyIds = <int>[];

    await _notifications.cancelAll();

    if (plants.isEmpty) {
      await NotificationPreferences.saveScheduledIds(
        indoorIds: const [],
        transplantIds: const [],
        harvestIds: const [],
        weeklyIds: const [],
      );
      return;
    }

    var notifId = 100;

    for (final plant in plants) {
      final calendar = plant.calendar;
      final indoorStart = calendar.indoorStart;
      final transplant = calendar.transplant;
      final harvest = calendar.harvest;

      if (reminderPrefs.indoorStart && indoorStart != 'N/A') {
        final date = parseCalendarDate(
          indoorStart,
          year: DateTime.now().year,
        );
        final scheduled = _nextOccurrence(date);
        if (scheduled != null) {
          final id = notifId++;
          await _notifications.scheduleNotification(
            id: id,
            title: '${plant.emoji} Time to start ${plant.name} indoors!',
            body: 'Today is the day to sow your ${plant.name} seeds indoors.',
            scheduledDate: scheduled,
          );
          indoorIds.add(id);
        }
      }

      if (reminderPrefs.transplant && transplant != 'N/A') {
        final date = parseCalendarDate(
          transplant,
          year: DateTime.now().year,
        );
        final scheduled = _nextOccurrence(date);
        if (scheduled != null) {
          final id = notifId++;
          await _notifications.scheduleNotification(
            id: id,
            title: '${plant.emoji} Time to transplant ${plant.name}!',
            body: 'Your ${plant.name} seedlings are ready to go outside.',
            scheduledDate: scheduled,
          );
          transplantIds.add(id);
        }
      }

      if (reminderPrefs.harvest && harvest != 'N/A') {
        final date = parseCalendarDate(
          harvest,
          year: DateTime.now().year,
        );
        final scheduled = _nextOccurrence(date);
        if (scheduled != null) {
          final id = notifId++;
          await _notifications.scheduleNotification(
            id: id,
            title: '${plant.emoji} ${plant.name} harvest time!',
            body: 'Check your ${plant.name} — it should be ready to harvest.',
            scheduledDate: scheduled,
          );
          harvestIds.add(id);
        }
      }
    }

    if (reminderPrefs.weekly) {
      await _scheduleWeeklyReminder(notifId);
      weeklyIds.add(notifId);
    }

    await NotificationPreferences.saveScheduledIds(
      indoorIds: indoorIds,
      transplantIds: transplantIds,
      harvestIds: harvestIds,
      weeklyIds: weeklyIds,
    );
  }

  Future<List<_ReminderPlant>> _loadPlants(String userId, String zone) async {
    final frost = await FrostDatesStore.load(zone);
    final plants = <_ReminderPlant>[];

    Future<void> addFromPlant({
      required String gardenId,
      required String gardenPlantId,
      required String plantId,
      String? customName,
    }) async {
      try {
        final plant = await _plants.getPlant(plantId);
        final calendar = calendarWithFrost(
          plant: plant,
          zone: zone,
          userZone: zone,
          frost: frost,
        );
        if (calendar == null) return;
        plants.add(
          _ReminderPlant(
            gardenId: gardenId,
            gardenPlantId: gardenPlantId,
            name: (customName != null && customName.trim().isNotEmpty)
                ? customName
                : plant.commonName,
            emoji: plant.emoji,
            calendar: calendar,
          ),
        );
      } catch (_) {}
    }

    var loadedRemote = false;
    if (userId != guestUserId) {
      try {
        final client = Supabase.instance.client;
        final res = await client
            .from('garden_plants')
            .select('id, garden_id, plant_id, custom_name, gardens!inner(user_id)')
            .eq('gardens.user_id', userId);
        for (final row in res as List) {
          await addFromPlant(
            gardenId: row['garden_id'] as String? ?? '',
            gardenPlantId: row['id'] as String,
            plantId: row['plant_id'] as String,
            customName: row['custom_name'] as String?,
          );
        }
        loadedRemote = (res as List).isNotEmpty;
      } catch (_) {
        loadedRemote = false;
      }
    }

    if (!loadedRemote) {
      plants.clear();
      final gardens = await _store.gardens();
      for (final garden in gardens) {
        final rows = await _store.gardenPlants(garden.id);
        for (final row in rows) {
          await addFromPlant(
            gardenId: garden.id,
            gardenPlantId: row['id'] as String,
            plantId: (row['plantId'] ?? row['plant_id']) as String,
            customName:
                row['customName'] as String? ?? row['custom_name'] as String?,
          );
        }
      }
    }

    return plants;
  }

  DateTime? _nextOccurrence(DateTime? date) {
    if (date == null) return null;
    final now = DateTime.now();
    var scheduled = DateTime(date.year, date.month, date.day, 8);
    if (scheduled.isBefore(now)) {
      scheduled = DateTime(date.year + 1, date.month, date.day, 8);
    }
    return scheduled;
  }

  Future<void> _scheduleWeeklyReminder(int id) async {
    final now = DateTime.now();
    final days = (7 - now.weekday) % 7;
    final next = DateTime(now.year, now.month, now.day + (days == 0 ? 7 : days), 8, 0);

    await _notifications.scheduleNotification(
      id: id,
      title: '🌿 Weekly garden check',
      body: 'How are your plants doing this week?',
      scheduledDate: next,
    );
  }
}

Future<void> rescheduleGardenReminders({
  required GardenScheduler scheduler,
  required String? zone,
  String? userId,
  bool isGuest = false,
}) async {
  final id = userId ?? (isGuest ? guestUserId : null);
  if (id == null || zone == null || zone.isEmpty) return;
  try {
    await scheduler.scheduleAll(id, zone);
  } catch (_) {}
}
