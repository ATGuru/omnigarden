import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/og_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../settings/notification_preferences.dart';
import '../../../shared/utils/garden_sync.dart';
import '../frost_dates.dart';
import '../garden_task_loader.dart';
import '../garden_task_store.dart';
import '../garden_tasks.dart';

class WeeklyTasksScreen extends ConsumerStatefulWidget {
  const WeeklyTasksScreen({super.key, this.initialWeek});

  final DateTime? initialWeek;

  @override
  ConsumerState<WeeklyTasksScreen> createState() => _WeeklyTasksScreenState();
}

class _WeeklyTasksScreenState extends ConsumerState<WeeklyTasksScreen> {
  late DateTime _weekStart;

  @override
  void initState() {
    super.initState();
    _weekStart = startOfWeek(widget.initialWeek ?? DateTime.now());
  }

  Future<void> _refresh() async {
    ref.invalidate(gardenTaskPlantsProvider);
    ref.invalidate(completedGardenTaskIdsProvider);
    ref.invalidate(frostDatesProvider);
  }

  Future<void> _toggleDone(GardenTask task) async {
    await ref.read(gardenTaskStoreProvider).setDone(task.id, !task.done);
    await syncGardenAfterLocalChange();
    ref.invalidate(completedGardenTaskIdsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plantsAsync = ref.watch(gardenTaskPlantsProvider);
    final completedAsync = ref.watch(completedGardenTaskIdsProvider);
    final frostAsync = ref.watch(frostDatesProvider);
    final weeklyOn = ref.watch(notificationPreferencesProvider).weekly;

    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: const BackButton(color: AppColors.cream),
        title: Text(
          'This Week',
          style: AppTypography.displayM(color: AppColors.cream),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            color: AppColors.warmGray,
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: _WeekSwitcher(
                label: weekRangeLabel(_weekStart),
                onPrevious: () => setState(() {
                  _weekStart = _weekStart.subtract(const Duration(days: 7));
                }),
                onNext: () => setState(() {
                  _weekStart = _weekStart.add(const Duration(days: 7));
                }),
              ),
            ),
            Expanded(
              child: plantsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => OGErrorState(
                  message: e.toString(),
                  onRetry: _refresh,
                ),
                data: (plants) {
                  final frost = frostAsync.value ??
                      defaultFrostDatesForZone(
                        ref.read(authStateNotifierProvider).value?.zone ?? '',
                      );
                  final completed = completedAsync.value ?? <String>{};
                  final tasks = buildGardenTasks(
                    plants: plants,
                    frost: frost,
                    weekStart: _weekStart,
                    completedIds: completed,
                    weeklyReminderEnabled: weeklyOn,
                  );
                  final groups = groupTasksByGarden(tasks);

                  if (plants.isEmpty) {
                    return const _EmptyTasks(
                      message:
                          'Add plants to a garden and this week’s sowing, transplant, and harvest jobs will show up here.',
                    );
                  }

                  if (groups.isEmpty) {
                    return const _EmptyTasks(
                      message:
                          'No garden tasks this week. Use Previous week or Next week to look around the season.',
                    );
                  }

                  return RefreshIndicator(
                    color: AppColors.terracotta,
                    onRefresh: _refresh,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      itemCount: groups.length,
                      itemBuilder: (context, index) {
                        final group = groups[index];
                        return _GardenTaskGroupCard(
                          group: group,
                          onToggle: _toggleDone,
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekSwitcher extends StatelessWidget {
  const _WeekSwitcher({
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: AppTypography.labelM(color: AppColors.cream),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onPrevious,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Previous week'),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: onNext,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Next week'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GardenTaskGroupCard extends StatelessWidget {
  const _GardenTaskGroupCard({
    required this.group,
    required this.onToggle,
  });

  final GardenTaskGroup group;
  final ValueChanged<GardenTask> onToggle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${group.gardenEmoji} ${group.gardenName}',
            style: AppTypography.sectionTitle(
              color: isDark ? AppColors.cream : AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          ...group.tasks.map(
            (task) => _TaskTile(task: task, onToggle: () => onToggle(task)),
          ),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.onToggle});

  final GardenTask task;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
    final dateLabel = '${months[task.date.month - 1]} ${task.date.day}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: task.done,
            onChanged: (_) => onToggle(),
            activeColor: AppColors.terracotta,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: AppTypography.labelM(
                      color: isDark ? AppColors.cream : AppColors.ink,
                    ).copyWith(
                      decoration:
                          task.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${taskKindLabel(task.kind)} · $dateLabel',
                    style: AppTypography.bodyS(),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    task.detail,
                    style: AppTypography.bodyS(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🗓️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            Text(
              'Nothing due this week',
              style: AppTypography.displayM(color: AppColors.warmGray),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: AppTypography.bodyS(),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
