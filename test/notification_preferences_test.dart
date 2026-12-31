import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/settings/notification_preferences.dart';
import 'package:omnigarden/shared/utils/garden_scheduler.dart';
import 'package:omnigarden/shared/utils/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingNotifications extends NotificationService {
  int cancelAllCalls = 0;
  final cancelledIds = <int>[];
  final scheduledIds = <int>[];

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
  }

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
  }) async {
    scheduledIds.add(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults keep every reminder type on', () async {
    final prefs = await NotificationPreferences.load();
    expect(prefs.indoorStart, isTrue);
    expect(prefs.transplant, isTrue);
    expect(prefs.harvest, isTrue);
    expect(prefs.weekly, isTrue);
    expect(prefs.frost, isTrue);
  });

  test('saved switches survive a reload', () async {
    const saved = NotificationPreferences(
      indoorStart: false,
      transplant: true,
      harvest: false,
      weekly: true,
    );
    await saved.save();

    final loaded = await NotificationPreferences.load();
    expect(loaded.indoorStart, isFalse);
    expect(loaded.transplant, isTrue);
    expect(loaded.harvest, isFalse);
    expect(loaded.weekly, isTrue);
  });

  test('turning a reminder off cancels the IDs stored for that group', () async {
    await NotificationPreferences.saveScheduledIds(
      indoorIds: [101],
      transplantIds: [102],
      harvestIds: [103, 104],
      weeklyIds: [105],
    );

    final notifications = _RecordingNotifications();
    const prefs = NotificationPreferences(harvest: false);
    await prefs.cancelDisabledReminders(notifications);

    expect(notifications.cancelledIds, [103, 104]);
    expect(notifications.cancelAllCalls, 0);
  });

  test('turning every reminder off cancels all local notifications', () async {
    final notifications = _RecordingNotifications();
    const prefs = NotificationPreferences(
      indoorStart: false,
      transplant: false,
      harvest: false,
      weekly: false,
    );
    await prefs.cancelDisabledReminders(notifications);
    expect(notifications.cancelAllCalls, 1);
  });

  test('scheduler skips cloud work and clears reminders when all switches are off',
      () async {
    const prefs = NotificationPreferences(
      indoorStart: false,
      transplant: false,
      harvest: false,
      weekly: false,
    );
    await prefs.save();

    final notifications = _RecordingNotifications();
    await GardenScheduler(notifications).scheduleAll('user-1', 'Zone 6a');

    expect(notifications.cancelAllCalls, 1);
    expect(notifications.scheduledIds, isEmpty);
  });
}
