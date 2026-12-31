import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/utils/notification_service.dart';

/// Local reminder switches. Stored on the phone so they still work
/// when the cloud backend is unavailable.
class NotificationPreferences {
  const NotificationPreferences({
    this.indoorStart = true,
    this.transplant = true,
    this.harvest = true,
    this.weekly = true,
    this.frost = true,
  });

  final bool indoorStart;
  final bool transplant;
  final bool harvest;
  final bool weekly;
  final bool frost;

  static const indoorStartKey = 'notif_indoor_start';
  static const transplantKey = 'notif_transplant';
  static const harvestKey = 'notif_harvest';
  static const weeklyKey = 'notif_weekly';
  static const frostKey = 'notif_frost';

  static const indoorIdsKey = 'scheduled_indoor_ids';
  static const transplantIdsKey = 'scheduled_transplant_ids';
  static const harvestIdsKey = 'scheduled_harvest_ids';
  static const weeklyIdsKey = 'scheduled_weekly_ids';
  static const frostIdsKey = 'scheduled_frost_ids';

  bool get existingRemindersDisabled =>
      !indoorStart && !transplant && !harvest && !weekly;

  bool get allDisabled => existingRemindersDisabled;

  /// Frost alerts follow the frost switch, and stay off when every
  /// existing reminder switch is off.
  bool get frostAlertsEnabled => frost && !existingRemindersDisabled;

  NotificationPreferences copyWith({
    bool? indoorStart,
    bool? transplant,
    bool? harvest,
    bool? weekly,
    bool? frost,
  }) {
    return NotificationPreferences(
      indoorStart: indoorStart ?? this.indoorStart,
      transplant: transplant ?? this.transplant,
      harvest: harvest ?? this.harvest,
      weekly: weekly ?? this.weekly,
      frost: frost ?? this.frost,
    );
  }

  static Future<NotificationPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    return NotificationPreferences(
      indoorStart: prefs.getBool(indoorStartKey) ?? true,
      transplant: prefs.getBool(transplantKey) ?? true,
      harvest: prefs.getBool(harvestKey) ?? true,
      weekly: prefs.getBool(weeklyKey) ?? true,
      frost: prefs.getBool(frostKey) ?? true,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(indoorStartKey, indoorStart);
    await prefs.setBool(transplantKey, transplant);
    await prefs.setBool(harvestKey, harvest);
    await prefs.setBool(weeklyKey, weekly);
    await prefs.setBool(frostKey, frost);
  }

  /// Cancel reminder groups the user has turned off, using IDs saved
  /// the last time reminders were scheduled.
  Future<void> cancelDisabledReminders(NotificationService notifications) async {
    final prefs = await SharedPreferences.getInstance();
    if (!indoorStart) {
      await _cancelIds(notifications, prefs.getStringList(indoorIdsKey));
      await prefs.remove(indoorIdsKey);
    }
    if (!transplant) {
      await _cancelIds(notifications, prefs.getStringList(transplantIdsKey));
      await prefs.remove(transplantIdsKey);
    }
    if (!harvest) {
      await _cancelIds(notifications, prefs.getStringList(harvestIdsKey));
      await prefs.remove(harvestIdsKey);
    }
    if (!weekly) {
      await _cancelIds(notifications, prefs.getStringList(weeklyIdsKey));
      await prefs.remove(weeklyIdsKey);
    }
    if (!frostAlertsEnabled) {
      await _cancelIds(notifications, prefs.getStringList(frostIdsKey));
      await prefs.remove(frostIdsKey);
    }
    if (allDisabled) {
      await notifications.cancelAll();
    }
  }

  static Future<void> saveScheduledIds({
    required List<int> indoorIds,
    required List<int> transplantIds,
    required List<int> harvestIds,
    required List<int> weeklyIds,
    List<int> frostIds = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      indoorIdsKey,
      indoorIds.map((id) => '$id').toList(),
    );
    await prefs.setStringList(
      transplantIdsKey,
      transplantIds.map((id) => '$id').toList(),
    );
    await prefs.setStringList(
      harvestIdsKey,
      harvestIds.map((id) => '$id').toList(),
    );
    await prefs.setStringList(
      weeklyIdsKey,
      weeklyIds.map((id) => '$id').toList(),
    );
    await prefs.setStringList(
      frostIdsKey,
      frostIds.map((id) => '$id').toList(),
    );
  }

  static Future<void> _cancelIds(
    NotificationService notifications,
    List<String>? ids,
  ) async {
    if (ids == null) return;
    for (final raw in ids) {
      final id = int.tryParse(raw);
      if (id != null) await notifications.cancel(id);
    }
  }
}

class NotificationPreferencesNotifier
    extends StateNotifier<NotificationPreferences> {
  NotificationPreferencesNotifier() : super(const NotificationPreferences()) {
    _load();
  }

  Future<void> _load() async {
    state = await NotificationPreferences.load();
  }

  Future<void> setIndoorStart(bool value) =>
      _update(state.copyWith(indoorStart: value));

  Future<void> setTransplant(bool value) =>
      _update(state.copyWith(transplant: value));

  Future<void> setHarvest(bool value) =>
      _update(state.copyWith(harvest: value));

  Future<void> setWeekly(bool value) => _update(state.copyWith(weekly: value));

  Future<void> setFrost(bool value) => _update(state.copyWith(frost: value));

  Future<void> _update(NotificationPreferences next) async {
    state = next;
    await next.save();
  }
}

final notificationPreferencesProvider = StateNotifierProvider<
    NotificationPreferencesNotifier, NotificationPreferences>((ref) {
  return NotificationPreferencesNotifier();
});
