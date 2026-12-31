import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/utils/garden_backup.dart';
import '../../../shared/utils/garden_scheduler.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../auth/providers/auth_provider.dart';
import '../../calendar/frost_dates.dart';
import '../../calendar/garden_task_loader.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../gardens/providers/garden_provider.dart';
import '../notification_preferences.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _backup = GardenBackupService();
  bool _busy = false;
  String? _status;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
    } on GardenBackupException catch (error) {
      if (mounted) {
        setState(() => _status = error.message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } catch (_) {
      const message =
          'Something went wrong. Your current garden was not changed.';
      if (mounted) {
        setState(() => _status = message);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backUp() async {
    await _run(() async {
      final file = await _backup.createBackupFile();
      if (!mounted) return;
      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: AppColors.charcoal,
        showDragHandle: true,
        builder: (context) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Save or share your backup',
                    style: AppTypography.sectionTitle(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This file holds your gardens, plants, journal photos, tasks, and settings.',
                    style: AppTypography.bodyS(color: AppColors.warmGray),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, 'share'),
                    child: const Text('Share backup'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, 'save'),
                    child: const Text('Save backup file'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          );
        },
      );
      if (choice == 'share') {
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/zip')],
          text: 'OmniGarden garden backup',
        );
        if (mounted) {
          setState(() => _status = 'Backup ready to share.');
        }
      } else if (choice == 'save') {
        final saved = await FilePicker.platform.saveFile(
          dialogTitle: 'Save garden backup',
          fileName: gardenBackupFileName,
          bytes: await file.readAsBytes(),
          type: FileType.custom,
          allowedExtensions: const ['zip'],
        );
        if (saved != null && saved.isNotEmpty) {
          final dest = File(saved);
          if (!await dest.exists() || await dest.length() == 0) {
            await dest.writeAsBytes(await file.readAsBytes(), flush: true);
          }
        }
        if (mounted && saved != null) {
          setState(() => _status = 'Backup saved.');
        }
      }
    });
  }

  Future<void> _restore() async {
    await _run(() async {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: 'Choose a garden backup',
        type: FileType.custom,
        allowedExtensions: const ['zip'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.single;
      Uint8List? bytes = file.bytes;
      if ((bytes == null || bytes.isEmpty) && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) {
        throw GardenBackupException(
          'That backup file could not be opened. Your current garden was not changed.',
        );
      }

      final snapshot = _backup.readBackupBytes(bytes);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.charcoal,
          title: Text('Replace this garden?', style: AppTypography.sectionTitle()),
          content: SingleChildScrollView(
            child: Text(
              'Restoring will replace the gardens, plants, journal, photos, tasks, and settings on this phone with the backup. This cannot be undone.',
              style: AppTypography.bodyS(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'Restore',
                style: TextStyle(color: AppColors.rust),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      await _backup.restoreSnapshot(snapshot);
      await _refreshAfterRestore();
      if (mounted) {
        setState(() => _status = 'Garden restored from backup.');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Garden restored from backup.')),
        );
      }
    });
  }

  Future<void> _refreshAfterRestore() async {
    ref.invalidate(authStateNotifierProvider);
    ref.invalidate(gardensProvider);
    ref.invalidate(gardenNotifierProvider);
    ref.invalidate(frostDatesProvider);
    ref.invalidate(gardenTaskPlantsProvider);
    ref.invalidate(completedGardenTaskIdsProvider);
    ref.invalidate(startingSoonProvider);
    ref.invalidate(notificationPreferencesProvider);
    ref.invalidate(appThemeModeProvider);

    final gardens = await LocalGardenStore().gardens();
    for (final garden in gardens) {
      ref.invalidate(journalEntriesProvider(garden.id));
      ref.invalidate(gardenPlantIdsProvider(garden.id));
      ref.invalidate(gardenPlantRecordsProvider(garden.id));
    }

    try {
      final prefs = ref.read(authStateNotifierProvider).valueOrNull;
      final zone = prefs?.zone ?? 'Zone 6a';
      await rescheduleGardenReminders(
        scheduler: ref.read(gardenSchedulerProvider),
        zone: zone,
        userId: prefs?.user?.id,
        isGuest: true,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: BackButton(color: AppColors.cream),
        title: Text(
          'Garden backup',
          style: AppTypography.displayM(color: AppColors.cream),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            Text(
              'Keep a copy of this garden',
              style: AppTypography.sectionTitle(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Online accounts are unavailable for now. A backup file is the way to keep your garden safe if you change phones or reinstall the app.',
              style: AppTypography.bodyS(color: AppColors.warmGray),
            ),
            const SizedBox(height: 20),
            _BackupCard(
              emoji: '💾',
              title: 'Back up my garden',
              body:
                  'Saves gardens, plants, custom varieties, journal notes with photos and videos, weekly tasks, frost dates, reminders, and your ZIP and zone.',
              buttonLabel: _busy ? 'Working…' : 'Back up my garden',
              onPressed: _busy ? null : _backUp,
            ),
            const SizedBox(height: 12),
            _BackupCard(
              emoji: '📥',
              title: 'Restore from backup',
              body:
                  'Choose a backup file. The app asks before replacing what is on this phone. A damaged file is refused, and your current garden stays put.',
              buttonLabel: _busy ? 'Working…' : 'Restore from backup',
              onPressed: _busy ? null : _restore,
            ),
            if (_status != null) ...[
              const SizedBox(height: 16),
              Text(
                _status!,
                style: AppTypography.bodyS(
                  color: isDark ? AppColors.cream : AppColors.ink,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Back to Settings'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupCard extends StatelessWidget {
  const _BackupCard({
    required this.emoji,
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.onPressed,
  });

  final String emoji;
  final String title;
  final String body;
  final String buttonLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$emoji  $title', style: AppTypography.labelM(
            color: isDark ? AppColors.cream : AppColors.ink,
          )),
          const SizedBox(height: 8),
          Text(body, style: AppTypography.bodyS(color: AppColors.warmGray)),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onPressed,
            child: Text(buttonLabel, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
