import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../shared/utils/garden_scheduler.dart';
import '../../../shared/utils/notification_service.dart';
import '../notification_preferences.dart';
import '../../pro/pro_features.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final authAsync = ref.watch(authStateNotifierProvider);
    final location  = authAsync.value?.location ??
        ((authAsync.value?.hasArea ?? false) ? authAsync.value!.zone! : 'No area set');
    final zip       = authAsync.value?.zip ?? '—';
    final signedIn  = authAsync.value?.isAuthenticated ?? false;
    final email     = signedIn
        ? (authAsync.value?.user?.email ?? 'Signed in')
        : 'This phone';
    const cloudOn   = AppConstants.cloudAccountEnabled;

    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: BackButton(color: AppColors.cream),
        title: Text('Settings', style: AppTypography.displayM(color: AppColors.cream)),
      ),
      body: SafeArea(
        child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
        children: [

          // ── Account ───────────────────────────────────────
          _SectionHeader(label: 'Account'),
          _ActionRow(
            emoji: '👤',
            label: signedIn ? 'Signed in as' : 'Garden saved on',
            value: email,
          ),
          if (cloudOn && !signedIn) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Signing in is optional. Your garden stays on this phone, and a free account can keep a copy online.',
                style: AppTypography.bodyS(color: AppColors.warmGray),
              ),
            ),
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '✉️',
              label: 'Sign in',
              onTap: () => context.push('/sign-in'),
            ),
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '🌱',
              label: 'Create account',
              onTap: () => context.push('/sign-up'),
            ),
          ],
          if (cloudOn && signedIn) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Gardens, plants, journal notes, tasks, custom varieties, frost dates, beds, seeds, past seasons, and your area sync to this account. Photos and videos also upload when the phone is online.',
                style: AppTypography.bodyS(color: AppColors.warmGray),
              ),
            ),
          ],
          const SizedBox(height: 8),
          _InfoRow(emoji: '📍', label: 'Location', value: location),
          const SizedBox(height: 8),
          _InfoRow(emoji: '🗺️', label: 'ZIP', value: zip),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '🗺️',
            label: 'Change ZIP / Zone',
            onTap: () => context.push('/zip-entry'),
          ),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '❄️',
            label: 'Frost dates',
            onTap: () => context.push('/frost-dates'),
          ),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '✅',
            label: 'This week’s tasks',
            onTap: () => context.push('/weekly-tasks'),
          ),
          if (cloudOn && signedIn) ...[
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '🔑',
              label: 'Change Password',
              onTap: () => _showChangePassword(context),
            ),
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '📧',
              label: 'Change Email',
              onTap: () => _showChangeEmail(context),
            ),
          ],
          const SizedBox(height: 24),

          // ── Appearance ────────────────────────────────────
          _SectionHeader(label: 'Appearance'),
          _ToggleRow(
            emoji: isDark ? '☀️' : '🌑',
            label: 'Dark Mode',
            value: isDark,
            onChanged: (_) => ref.read(appThemeModeProvider.notifier).toggle(),
          ),
          const SizedBox(height: 24),

          // ── Notifications ─────────────────────────────────
          _SectionHeader(label: 'Notifications'),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Choose which garden reminders you want. These choices are saved on this phone.',
              style: AppTypography.bodyS(color: AppColors.warmGray),
            ),
          ),
          const NotificationSettingsSection(),
          const SizedBox(height: 24),

          // ── Pro ───────────────────────────────────────────
          _SectionHeader(label: 'Pro'),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Pro features: bed planner, seed inventory, frost alerts, and past seasons. Pricing is not decided, so this switch stays on for testers. No payment is collected.',
              style: AppTypography.bodyS(color: AppColors.warmGray),
            ),
          ),
          _ToggleRow(
            emoji: '⭐',
            label: 'Pro features enabled',
            value: ref.watch(proFeaturesEnabledProvider),
            onChanged: (value) async {
              await ref.read(proFeaturesEnabledProvider.notifier).setEnabled(value);
              await _syncRemindersFromSettings(ref);
            },
          ),
          if (ref.watch(proFeaturesEnabledProvider)) ...[
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '🛏️',
              label: 'Bed planner',
              onTap: () => context.push('/beds'),
            ),
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '🌰',
              label: 'Seed inventory',
              onTap: () => context.push('/seeds'),
            ),
            const SizedBox(height: 8),
            _ActionRow(
              emoji: '📦',
              label: 'Past seasons',
              onTap: () => context.push('/seasons'),
            ),
          ],
          const SizedBox(height: 24),

          // ── Backup ────────────────────────────────────────
          _SectionHeader(label: 'Backup'),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Save one file with your gardens, journal photos, tasks, beds, seeds, past seasons, and settings. Restore it later on this phone.',
              style: AppTypography.bodyS(color: AppColors.warmGray),
            ),
          ),
          _ActionRow(
            emoji: '💾',
            label: 'Back up my garden',
            onTap: () => context.push('/backup'),
          ),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '📥',
            label: 'Restore from backup',
            onTap: () => context.push('/backup'),
          ),
          const SizedBox(height: 24),

          // ── Export ────────────────────────────────────────
          _SectionHeader(label: 'Export'),
          _ActionRow(
            emoji: '🗺️',
            label: 'Export Garden Plans as PDF',
            onTap: () => context.push('/export-plans'),
          ),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '📅',
            label: 'Export Planting Calendar as PDF',
            onTap: () => context.push('/export-calendar'),
          ),
          const SizedBox(height: 24),

          // ── Contact ───────────────────────────────────────
          _SectionHeader(label: 'Contact'),
          _ActionRow(
            emoji: '✉️',
            label: 'Contact Developer',
            value: 'guru_morgan@atguru.xyz',
            onTap: () async {
              final uri = Uri(
                scheme: 'mailto',
                path: 'guru_morgan@atguru.xyz',
                queryParameters: {
                  'subject': 'OmniGarden App Feedback',
                },
              );
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri);
              } else {
                await Clipboard.setData(const ClipboardData(text: 'guru_morgan@atguru.xyz'));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Email copied to clipboard')),
                  );
                }
              }
            },
          ),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '🔒',
            label: 'Privacy Policy',
            onTap: () async {
              final uri = Uri.parse('https://atguru.github.io/omnigarden-privacy/');
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
          const SizedBox(height: 24),

          // ── About ─────────────────────────────────────────
          _SectionHeader(label: 'About'),
          _ActionRow(
            emoji: '📖',
            label: 'How to Use OmniGarden',
            onTap: () => context.push('/guide'),
          ),
          const SizedBox(height: 8),
          _ActionRow(
            emoji: '📚',
            label: 'Sources & Credits',
            onTap: () => context.push('/sources'),
          ),
          const SizedBox(height: 8),
          _InfoRow(emoji: '🌿', label: 'App', value: 'OmniGarden'),
          const SizedBox(height: 8),
          _InfoRow(emoji: '📦', label: 'Version', value: '1.0.1 (Beta)'),
          const SizedBox(height: 8),
          _InfoRow(emoji: '🌍', label: 'Zone coverage', value: AppConstants.zoneCoverageLabel),
          const SizedBox(height: 8),
          _InfoRow(
            emoji: '🪴',
            label: 'Plant database',
            value: '${AppConstants.plantCatalogLabel} varieties',
          ),
          const SizedBox(height: 24),

          if (cloudOn && signedIn) ...[
            // ── Session ───────────────────────────────────────
            _SectionHeader(label: 'Session'),
            GestureDetector(
              onTap: () => _confirmSignOut(context, ref),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.rust.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  border: Border.all(color: AppColors.rust.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Text('🚪', style: TextStyle(fontSize: 20)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Sign Out', style: AppTypography.labelM(color: AppColors.rust)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── Danger Zone ───────────────────────────────────
            _SectionHeader(label: 'Danger Zone'),
            GestureDetector(
              onTap: () => _confirmDeleteAccount(context, ref),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.rust.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  border: Border.all(color: AppColors.rust.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Text('🗑️', style: TextStyle(fontSize: 20)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Delete Account', style: AppTypography.labelM(color: AppColors.rust)),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 80),
        ],
        ),
      ),
    );
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: Text('Sign out?', style: AppTypography.sectionTitle()),
        content: Text(
          'Your garden stays on this phone, and the online copy stays with the account. You can keep using OmniGarden as a guest.',
          style: AppTypography.bodyS(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref.read(authStateNotifierProvider.notifier).signOut();
            },
            child: Text('Sign Out', style: TextStyle(color: AppColors.rust)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: Text('Delete Account?', style: AppTypography.sectionTitle()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('⚠️ This will permanently delete:', style: AppTypography.bodyM()),
            const SizedBox(height: 12),
            Text(
              '• All your gardens\n• All garden plants\n• All journal entries\n• Your profile data',
              style: AppTypography.bodyS(color: AppColors.warmGray),
            ),
            const SizedBox(height: 16),
            Text('This action cannot be undone.', style: AppTypography.bodyS(color: AppColors.rust)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: AppColors.warmGray)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteAccount(context, ref);
            },
            child: Text('Delete', style: TextStyle(color: AppColors.rust)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authStateNotifierProvider.notifier).deleteAccount();
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.charcoal,
            title: Text('Data Removed', style: AppTypography.sectionTitle()),
            content: Text(
              'Your account and its online garden data have been removed. You can keep using OmniGarden on this phone as a guest.',
              style: AppTypography.bodyS(),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.go('/zip-entry');
                },
                child: Text('OK', style: TextStyle(color: AppColors.leaf)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }
}

// ── Notification settings widget ──────────────────────────────
class NotificationSettingsSection extends ConsumerWidget {
  const NotificationSettingsSection({super.key});

  Future<void> _syncReminders(WidgetRef ref) async {
    try {
      final notifications = ref.read(notificationServiceProvider);
      final prefs = await NotificationPreferences.load();
      await prefs.cancelDisabledReminders(notifications);

      final auth = ref.read(authStateNotifierProvider).valueOrNull;
      final userId = auth?.user?.id;
      final isGuest = auth?.isGuest ?? false;
      if (userId == null && !isGuest) return;

      await ref.read(gardenSchedulerProvider).scheduleAll(
            userId ?? 'guest-local',
            auth?.zone ?? '',
          );
    } catch (_) {
      // Saving the switch is enough when reminders cannot be rebuilt yet.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPreferencesProvider);
    final notifier = ref.read(notificationPreferencesProvider.notifier);

    return Column(
      children: [
        _ToggleRow(
          emoji: '🌱',
          label: 'Indoor start reminders',
          value: prefs.indoorStart,
          onChanged: (v) async {
            await notifier.setIndoorStart(v);
            await _syncReminders(ref);
          },
        ),
        const SizedBox(height: 8),
        _ToggleRow(
          emoji: '🌿',
          label: 'Transplant reminders',
          value: prefs.transplant,
          onChanged: (v) async {
            await notifier.setTransplant(v);
            await _syncReminders(ref);
          },
        ),
        const SizedBox(height: 8),
        _ToggleRow(
          emoji: '🌾',
          label: 'Harvest reminders',
          value: prefs.harvest,
          onChanged: (v) async {
            await notifier.setHarvest(v);
            await _syncReminders(ref);
          },
        ),
        const SizedBox(height: 8),
        _ToggleRow(
          emoji: '📅',
          label: 'Weekly garden check',
          value: prefs.weekly,
          onChanged: (v) async {
            await notifier.setWeekly(v);
            await _syncReminders(ref);
          },
        ),
        const SizedBox(height: 8),
        _ToggleRow(
          emoji: '❄️',
          label: 'Frost alerts',
          value: prefs.frost,
          onChanged: (v) async {
            await notifier.setFrost(v);
            await _syncReminders(ref);
          },
        ),
      ],
    );
  }
}

Future<void> _syncRemindersFromSettings(WidgetRef ref) async {
  try {
    final notifications = ref.read(notificationServiceProvider);
    final prefs = await NotificationPreferences.load();
    await prefs.cancelDisabledReminders(notifications);
    final auth = ref.read(authStateNotifierProvider).valueOrNull;
    final userId = auth?.user?.id;
    final isGuest = auth?.isGuest ?? false;
    if (userId == null && !isGuest) return;
    await ref.read(gardenSchedulerProvider).scheduleAll(
          userId ?? 'guest-local',
          auth?.zone ?? '',
        );
  } catch (_) {}
}

// ── Settings Methods ────────────────────────────────────────

void _showChangePassword(BuildContext context) {
  final newCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      backgroundColor: AppColors.charcoal,
      title: Text('Change Password', style: AppTypography.sectionTitle()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: newCtrl,
            obscureText: true,
            style: const TextStyle(color: AppColors.cream),
            decoration: InputDecoration(hintText: 'New password',
                hintStyle: TextStyle(color: AppColors.warmGray)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: confirmCtrl,
            obscureText: true,
            style: const TextStyle(color: AppColors.cream),
            decoration: InputDecoration(hintText: 'Confirm new password',
                hintStyle: TextStyle(color: AppColors.warmGray)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: AppColors.warmGray)),
        ),
        TextButton(
          onPressed: () async {
            if (newCtrl.text != confirmCtrl.text) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Passwords do not match')),
              );
              return;
            }
            Navigator.pop(context);
            try {
              await Supabase.instance.client.auth.updateUser(
                UserAttributes(password: newCtrl.text.trim()),
              );
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ Password updated')),
              );
            } catch (e) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error: $e')),
              );
            }
          },
          child: Text('Update', style: TextStyle(color: AppColors.terracotta)),
        ),
      ],
    ),
  );
}

void _showChangeEmail(BuildContext context) {
  final emailCtrl = TextEditingController();
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      backgroundColor: AppColors.charcoal,
      title: Text('Change Email', style: AppTypography.sectionTitle()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Enter your new email address. You\'ll need to verify it.',
              style: AppTypography.bodyS()),
          const SizedBox(height: 16),
          TextField(
            controller: emailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: AppColors.cream),
            decoration: InputDecoration(hintText: 'New email address',
                hintStyle: TextStyle(color: AppColors.warmGray)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: AppColors.warmGray)),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            try {
              await Supabase.instance.client.auth.updateUser(
                UserAttributes(email: emailCtrl.text.trim()),
              );
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ Verification sent to new email')),
              );
            } catch (e) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error: $e')),
              );
            }
          },
          child: Text('Update', style: TextStyle(color: AppColors.terracotta)),
        ),
      ],
    ),
  );
}

// ── Reusable row widgets ───────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label.toUpperCase(),
        style: AppTypography.monoS(color: AppColors.warmGray)
            .copyWith(fontSize: 10, letterSpacing: 1.2),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.emoji,
    required this.label,
    required this.value,
  });
  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: AppTypography.bodyS(color: AppColors.warmGray)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.labelM(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.emoji,
    required this.label,
    this.onTap,
    this.value,
  });
  final String emoji;
  final String label;
  final VoidCallback? onTap;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: AppTypography.labelM(
                    color: isDark ? AppColors.cream : AppColors.ink,
                  )),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(value!,
                    textAlign: TextAlign.end,
                    style: AppTypography.bodyS(color: AppColors.warmGray)),
              ),
            ],
            const Icon(Icons.chevron_right, color: AppColors.warmGray, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.emoji,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String emoji;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label,
                style: AppTypography.labelM(
                  color: isDark ? AppColors.cream : AppColors.ink,
                )),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.terracotta,
          ),
        ],
      ),
    );
  }
}
