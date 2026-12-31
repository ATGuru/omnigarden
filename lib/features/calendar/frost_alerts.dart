import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/utils/local_garden_store.dart';
import '../../shared/utils/notification_service.dart';
import '../../shared/utils/supabase_service.dart';
import '../beds/bed_spacing.dart';
import '../plants/models/plant.dart';
import '../settings/notification_preferences.dart';
import 'frost_dates.dart';

const frostAlertTestAtKey = 'frost_alert_test_at';
const frostAlertLeadDays = 3;

class FrostAlertPlan {
  const FrostAlertPlan({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
  });

  final int id;
  final String title;
  final String body;
  final DateTime when;
}

Future<List<String>> tenderPlantNames({
  LocalGardenStore? store,
  PlantService? plants,
}) async {
  final gardenStore = store ?? LocalGardenStore();
  final plantService = plants ?? PlantService();
  final names = <String>{};
  final gardens = await gardenStore.gardens();
  for (final garden in gardens) {
    final rows = await gardenStore.gardenPlants(garden.id);
    for (final row in rows) {
      final plantId = (row['plantId'] ?? row['plant_id']) as String?;
      if (plantId == null) continue;
      try {
        final plant = await plantService.getPlant(plantId);
        if (isTenderPlant(plant)) {
          names.add(
            (row['customName'] as String?)?.trim().isNotEmpty == true
                ? row['customName'] as String
                : plant.commonName,
          );
        }
      } catch (_) {
        final nested = row['plants'];
        if (nested is Map) {
          final fake = Plant(
            id: plantId,
            commonName: nested['common_name']?.toString() ?? 'Plant',
            latinName: '',
            emoji: nested['emoji']?.toString() ?? '🌱',
            sunRequirement: 'Full Sun',
            waterNeeds: 'Medium',
            matureHeight: 'Varies',
            daysToMaturity: 60,
          );
          if (isTenderPlant(fake)) names.add(fake.commonName);
        }
      }
    }
  }
  return names.toList()..sort();
}

List<FrostAlertPlan> buildFrostAlertPlans({
  required FrostDates frost,
  required List<String> tenderNames,
  DateTime? now,
  DateTime? testAt,
}) {
  final today = now ?? DateTime.now();
  final plans = <FrostAlertPlan>[];
  var id = 50;

  void addFor({
    required String label,
    required String rawDate,
    required bool spring,
  }) {
    final date = parseFrostDate(rawDate, year: today.year);
    if (date == null) return;
    var frostDay = DateTime(date.year, date.month, date.day, 8);
    if (frostDay.isBefore(today)) {
      frostDay = DateTime(date.year + 1, date.month, date.day, 8);
    }
    final lead = frostDay.subtract(const Duration(days: frostAlertLeadDays));
    final tender = tenderNames.isEmpty
        ? 'tender plants'
        : tenderNames.take(4).join(', ');
    if (!lead.isBefore(today)) {
      plans.add(
        FrostAlertPlan(
          id: id++,
          title: spring
              ? 'Last spring frost is in $frostAlertLeadDays days'
              : 'First fall frost is in $frostAlertLeadDays days',
          body: spring
              ? 'Your last frost is ${frost.last}. Wait to set out $tender unless you can cover them.'
              : 'Your first frost is ${frost.first}. Cover or bring in $tender before the cold night.',
          when: lead,
        ),
      );
    }
    if (!frostDay.isBefore(today)) {
      plans.add(
        FrostAlertPlan(
          id: id++,
          title: spring ? 'Last spring frost is today' : 'First fall frost is today',
          body:
              'Protect $tender tonight. Use a row cover, cloth, or bring pots indoors. Dates come from your frost settings, not a weather service.',
          when: frostDay,
        ),
      );
    }
  }

  addFor(label: 'last', rawDate: frost.last, spring: true);
  addFor(label: 'first', rawDate: frost.first, spring: false);

  if (testAt != null && !testAt.isBefore(today)) {
    plans.add(
      FrostAlertPlan(
        id: 59,
        title: 'Frost alert test',
        body:
            'This test uses your frost dates (${frost.last} / ${frost.first}). Cover tender plants if a frost night is coming.',
        when: testAt,
      ),
    );
  }
  return plans;
}

Future<List<int>> scheduleFrostAlerts({
  required NotificationService notifications,
  required String zone,
  LocalGardenStore? store,
  PlantService? plants,
  DateTime? now,
}) async {
  final prefs = await NotificationPreferences.load();
  if (!prefs.frostAlertsEnabled) return [];
  if (zone.trim().isEmpty) return [];

  final frost = await FrostDatesStore.load(zone);
  final shared = await SharedPreferences.getInstance();
  final testRaw = shared.getString(frostAlertTestAtKey);
  final testAt = testRaw == null ? null : DateTime.tryParse(testRaw);
  final tender = await tenderPlantNames(store: store, plants: plants);
  final plans = buildFrostAlertPlans(
    frost: frost,
    tenderNames: tender,
    now: now,
    testAt: testAt,
  );
  final ids = <int>[];
  for (final plan in plans) {
    await notifications.scheduleNotification(
      id: plan.id,
      title: plan.title,
      body: plan.body,
      scheduledDate: plan.when,
    );
    ids.add(plan.id);
  }
  return ids;
}
