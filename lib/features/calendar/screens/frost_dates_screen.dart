import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/utils/garden_scheduler.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../frost_alerts.dart';
import '../frost_dates.dart';
import '../../pro/pro_features.dart';
import '../garden_task_loader.dart';
import 'calendar_screen.dart';

class FrostDatesScreen extends ConsumerStatefulWidget {
  const FrostDatesScreen({super.key});

  @override
  ConsumerState<FrostDatesScreen> createState() => _FrostDatesScreenState();
}

class _FrostDatesScreenState extends ConsumerState<FrostDatesScreen> {
  DateTime? _pickedLast;
  DateTime? _pickedFirst;
  bool _saving = false;
  String? _error;

  Future<void> _pick({required bool last, required DateTime current}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(DateTime.now().year, 1, 1),
      lastDate: DateTime(DateTime.now().year, 12, 31),
      helpText: last ? 'Last spring frost' : 'First fall frost',
    );
    if (picked == null) return;
    setState(() {
      if (last) {
        _pickedLast = picked;
      } else {
        _pickedFirst = picked;
      }
      _error = null;
    });
  }

  Future<void> _afterChange() async {
    ref.invalidate(frostDatesProvider);
    ref.invalidate(userCalendarPlantsProvider);
    ref.invalidate(gardenTaskPlantsProvider);
    ref.invalidate(startingSoonProvider);
    final auth = ref.read(authStateNotifierProvider).value;
    final zone = auth?.zone;
    final userId = auth?.user?.id ??
        ((auth?.isGuest ?? false) ? 'guest-local' : null);
    if (userId != null) {
      try {
        if (zone != null && zone.isNotEmpty) {
          await ref.read(gardenSchedulerProvider).scheduleAll(userId, zone);
        }
      } catch (_) {}
    }
  }

  Future<void> _save(FrostDates frost) async {
    final last = _pickedLast ?? parseFrostDate(frost.last);
    final first = _pickedFirst ?? parseFrostDate(frost.first);
    if (last == null || first == null) return;
    if (!first.isAfter(last)) {
      setState(() {
        _error = 'The first fall frost should come after the last spring frost.';
      });
      return;
    }
    setState(() => _saving = true);
    final zone = frost.zone;
    await FrostDatesStore.save(
      zone: zone,
      last: formatFrostDate(last),
      first: formatFrostDate(first),
    );
    await syncGardenAfterLocalChange();
    await _afterChange();
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Frost dates saved. Calendar and tasks updated.')),
    );
  }

  Future<void> _reset() async {
    setState(() => _saving = true);
    final prefs = await SharedPreferences.getInstance();
    final zone = prefs.getString('user_zone');
    if (zone == null || zone.isEmpty) {
      setState(() => _saving = false);
      return;
    }
    await FrostDatesStore.reset(zone);
    await syncGardenAfterLocalChange();
    setState(() {
      _pickedLast = null;
      _pickedFirst = null;
      _error = null;
    });
    await _afterChange();
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Frost dates reset to the zone defaults.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final frostAsync = ref.watch(frostDatesProvider);

    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: const BackButton(color: AppColors.cream),
        title: Text(
          'Frost Dates',
          style: AppTypography.displayM(color: AppColors.cream),
        ),
      ),
      body: SafeArea(
        child: frostAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(e.toString())),
          data: (frost) {
            final lastDate = _pickedLast ?? parseFrostDate(frost.last);
            final firstDate = _pickedFirst ?? parseFrostDate(frost.first);
            if (frost.zone.isEmpty) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  Text(
                    'No area is set. Set your ZIP code or zone before editing frost dates.',
                    style: AppTypography.bodyM(
                      color: isDark ? AppColors.cream : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.push('/zip-entry'),
                    child: const Text('Set your area'),
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Text(
                  'Your planting calendar starts from these frost dates for ${frost.zone}.',
                  style: AppTypography.bodyM(
                    color: isDark ? AppColors.cream : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Defaults for this zone are last frost ${frost.defaultLast} and first frost ${frost.defaultFirst}. You can change them if your garden runs warmer or colder than the zone chart.',
                  style: AppTypography.bodyS(),
                ),
                const SizedBox(height: 20),
                _DateCard(
                  label: 'Last spring frost',
                  value: lastDate == null ? frost.last : formatFrostDate(lastDate),
                  onTap: () => _pick(
                    last: true,
                    current: lastDate ?? DateTime.now(),
                  ),
                ),
                const SizedBox(height: 12),
                _DateCard(
                  label: 'First fall frost',
                  value:
                      firstDate == null ? frost.first : formatFrostDate(firstDate),
                  onTap: () => _pick(
                    last: false,
                    current: firstDate ?? DateTime.now(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: AppTypography.bodyS(color: AppColors.rust)),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _saving ? null : () => _save(frost),
                  child: Text(_saving ? 'Saving…' : 'Save frost dates'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _saving ? null : _reset,
                  child: const Text('Reset to defaults'),
                ),
                if (ref.watch(proFeaturesEnabledProvider)) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Frost alerts use these dates, including any edits. They fire a few days before the last spring frost and the first fall frost, and again on the frost morning, with a reminder to protect tender plants. No weather service is used.',
                    style: AppTypography.bodyS(),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () async {
                            final prefs = await SharedPreferences.getInstance();
                            final when = DateTime.now().add(const Duration(minutes: 1));
                            await prefs.setString(
                              frostAlertTestAtKey,
                              when.toIso8601String(),
                            );
                            await _afterChange();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Test frost alert scheduled for one minute from now.',
                                ),
                              ),
                            );
                          },
                    child: const Text('Schedule a test frost alert'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DateCard extends StatelessWidget {
  const _DateCard({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.surfaceDark : Colors.white,
      borderRadius: BorderRadius.circular(AppTheme.radiusMD),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTypography.bodyS()),
              const SizedBox(height: 6),
              Text(
                value,
                style: AppTypography.labelM(
                  color: isDark ? AppColors.cream : AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text('Tap to change', style: AppTypography.monoS()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Used by ZIP save so a new zone does not keep the old override.
Future<void> clearFrostOverridesForNewZone() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(frostOverrideLastKey);
  await prefs.remove(frostOverrideFirstKey);
  await prefs.remove(frostOverrideZoneKey);
}
