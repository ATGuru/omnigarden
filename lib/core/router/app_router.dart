// lib/core/router/app_router.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/gardens/screens/featured_garden_screen.dart';
import '../../features/gardens/models/featured_garden.dart';
import '../../features/gardens/models/garden.dart';
import '../../features/gardens/screens/garden_plant_screen.dart';
import '../../features/gardens/screens/garden_detail_screen.dart';
import '../../features/gardens/screens/journal_entry_detail_screen.dart';
import '../../features/settings/screens/sources_screen.dart';
import '../../features/settings/screens/guide_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/settings/screens/export_plans_screen.dart';
import '../../features/settings/screens/backup_screen.dart';
import '../../features/settings/screens/export_calendar_screen.dart';
import '../../features/auth/screens/reset_password_screen.dart';
import '../../features/auth/screens/sign_in_screen.dart';
import '../../features/auth/screens/sign_up_screen.dart';
import '../../features/auth/screens/zip_entry_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/plants/screens/plant_search_screen.dart';
import '../../features/plants/screens/plant_detail_screen.dart';
import '../../features/plants/screens/custom_variety_screen.dart';
import '../../features/gardens/screens/gardens_screen.dart';
import '../../features/calendar/screens/calendar_screen.dart';
import '../../features/calendar/screens/weekly_tasks_screen.dart';
import '../../features/calendar/screens/frost_dates_screen.dart';
import '../../features/beds/screens/bed_planner_screen.dart';
import '../../features/seeds/screens/seed_inventory_screen.dart';
import '../../features/seasons/screens/past_seasons_screen.dart';
import '../shell/main_shell.dart';

part 'app_router.g.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

// ── Route path constants ─────────────────────────────────
abstract final class AppRoutes {
  static const splash     = '/';
  static const onboarding = '/onboarding';
  static const zipEntry   = '/zip-entry';
  static const signIn     = '/sign-in';
  static const signUp     = '/sign-up';

  // Shell routes (bottom nav)
  static const home       = '/home';
  static const search     = '/search';
  static const calendar   = '/calendar';
  static const gardens    = '/gardens';

  // Push routes (full screen)
  static const plantDetail = '/plant/:id';
  static const customVariety = '/custom-variety';
  static const gardenPlantSearch = '/garden-plant-search';
  static const sources     = '/sources';
  static const guide       = '/guide';
  static const exportPlans = '/export-plans';
  static const exportCalendar = '/export-calendar';
  static const weeklyTasks = '/weekly-tasks';
  static const frostDates = '/frost-dates';
  static const backup = '/backup';
  static const beds = '/beds';
  static const seeds = '/seeds';
  static const seasons = '/seasons';
  static const resetPassword = '/reset-password';
  static String plantDetailPath(String id) => '/plant/$id';
}

// ── Provider ─────────────────────────────────────────────
@riverpod
GoRouter appRouter(AppRouterRef ref) {
  // Keep the auth notifier alive so redirect sees session changes.
  ref.watch(authStateNotifierProvider.notifier);

  final listenable = _AuthChangeNotifier(ref);
  ref.onDispose(listenable.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    navigatorKey: rootNavigatorKey,
    refreshListenable: listenable,
    redirect: (context, state) {
      final authValue   = ref.read(authStateNotifierProvider);
      final isLoading   = authValue.isLoading;
      final authData    = authValue.value;
      final isAuthed    = authData?.isAuthenticated ?? false;
      final isGuest     = authData?.isGuest ?? false;
      final needsArea   = authData?.needsAreaSetup ?? false;
      final currentRoute = state.matchedLocation;
      // REDIRECT: route=$currentRoute isAuthed=$isAuthed isGuest=$isGuest needsArea=$needsArea isLoading=$isLoading

      if (currentRoute == '/') return null;
      if (currentRoute == '/zip-entry') return null;

      final isAuthRoute = [
        AppRoutes.splash,
        AppRoutes.onboarding,
        AppRoutes.zipEntry,
        AppRoutes.signIn,
        AppRoutes.signUp,
      ].contains(currentRoute);

      if (isLoading) return null;

      final signingIn = currentRoute == AppRoutes.signIn ||
          currentRoute == AppRoutes.signUp ||
          currentRoute == AppRoutes.resetPassword;
      if (isAuthed && signingIn && currentRoute != AppRoutes.resetPassword) {
        return needsArea ? AppRoutes.zipEntry : AppRoutes.home;
      }
      if ((isAuthed || isGuest) && !needsArea && isAuthRoute && !signingIn) {
        return AppRoutes.home;
      }
      if ((isAuthed || isGuest) && needsArea && isAuthRoute && currentRoute != AppRoutes.zipEntry && !signingIn) {
        return AppRoutes.zipEntry;
      }
      if (!isAuthed && !isGuest && !isAuthRoute && currentRoute != AppRoutes.signIn && currentRoute != AppRoutes.signUp && currentRoute != AppRoutes.resetPassword) {
        return AppRoutes.onboarding;
      }

      return null;
    },
    routes: [
      // ── Auth routes ────────────────────────────────────
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.zipEntry,
        builder: (_, __) => const ZipEntryScreen(),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (_, __) => const SignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (_, __) => const SignUpScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (_, __) => const ResetPasswordScreen(),
      ),

      // ── Shell with bottom nav ──────────────────────────
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (_, __) => const DashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.search,
            builder: (_, __) => const PlantSearchScreen(),
          ),
          GoRoute(
            path: AppRoutes.guide,
            builder: (_, __) => const GuideScreen(),
          ),
          GoRoute(
            path: AppRoutes.sources,
            builder: (_, __) => const SourcesScreen(),
          ),
          GoRoute(
            path: AppRoutes.calendar,
            builder: (_, __) => const CalendarScreen(),
          ),
          GoRoute(
            path: AppRoutes.gardens,
            builder: (_, __) => const GardensScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, __) => const SettingsScreen(),
          ),
        ],
      ),

      // ── Full-screen push ───────────────────────────────
      GoRoute(
        path: '/plant/:id',
        builder: (_, state) => PlantDetailScreen(
          plantId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.customVariety,
        builder: (_, state) => CustomVarietyScreen(
          basePlantId: state.uri.queryParameters['base'],
        ),
      ),
      GoRoute(
        path: '/garden/:id',
        builder: (_, state) => GardenDetailScreen(
          gardenId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/garden-plant-search',
        builder: (_, __) => const PlantSearchScreen(),
      ),
      GoRoute(
        path: '/featured-garden/:id',
        builder: (context, state) {
          final garden = state.extra as FeaturedGarden;
          return FeaturedGardenScreen(garden: garden);
        },
      ),
      GoRoute(
        path: '/garden-plant/:id',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>;
          return GardenPlantScreen(
            gardenPlantId: state.pathParameters['id']!,
            plantId: extra['plantId'] as String,
            gardenName: extra['gardenName'] as String,
            gardenId: extra['gardenId'] as String? ?? extra['gardenName'] as String,
          );
        },
      ),
      GoRoute(
        path: '/journal-entry/:id',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final entry = extra?['entry'] as JournalEntry?;
          return JournalEntryDetailScreen(entry: entry!);
        },
      ),
      GoRoute(
        path: AppRoutes.exportPlans,
        builder: (_, __) => const ExportPlansScreen(),
      ),
      GoRoute(
        path: AppRoutes.exportCalendar,
        builder: (_, __) => const ExportCalendarScreen(),
      ),
      GoRoute(
        path: AppRoutes.weeklyTasks,
        builder: (_, __) => const WeeklyTasksScreen(),
      ),
      GoRoute(
        path: AppRoutes.frostDates,
        builder: (_, __) => const FrostDatesScreen(),
      ),
      GoRoute(
        path: AppRoutes.backup,
        builder: (_, __) => const BackupScreen(),
      ),
      GoRoute(
        path: AppRoutes.beds,
        builder: (_, __) => const BedPlannerScreen(),
      ),
      GoRoute(
        path: AppRoutes.seeds,
        builder: (_, __) => const SeedInventoryScreen(),
      ),
      GoRoute(
        path: AppRoutes.seasons,
        builder: (_, __) => const PastSeasonsScreen(),
      ),
      GoRoute(
        path: '/season/:id',
        builder: (_, state) => PastSeasonDetailScreen(
          seasonId: state.pathParameters['id']!,
        ),
      ),
    ],
    errorBuilder: (_, state) => _RouterErrorScreen(error: state.error),
  );
}

class _RouterErrorScreen extends StatelessWidget {
  const _RouterErrorScreen({required this.error});
  final Exception? error;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Text('Navigation error: ${error?.toString() ?? "Unknown"}'),
    ),
  );
}

class _AuthChangeNotifier extends ChangeNotifier {
  _AuthChangeNotifier(this._ref) {
    _ref.listen(authStateNotifierProvider, (previous, next) {
      // Only notify if loading state changed, or auth/guest/zip values changed
      final prevLoading = previous?.isLoading ?? false;
      final nextLoading = next.isLoading;
      final prevAuthed = previous?.value?.isAuthenticated ?? false;
      final nextAuthed = next.value?.isAuthenticated ?? false;
      final prevGuest = previous?.value?.isGuest ?? false;
      final nextGuest = next.value?.isGuest ?? false;
      final prevNeedsArea = previous?.value?.needsAreaSetup ?? false;
      final nextNeedsArea = next.value?.needsAreaSetup ?? false;
      final prevArea = previous?.value?.hasArea ?? false;
      final nextArea = next.value?.hasArea ?? false;

      if (prevLoading != nextLoading ||
          prevAuthed != nextAuthed ||
          prevGuest != nextGuest ||
          prevNeedsArea != nextNeedsArea ||
          prevArea != nextArea) {
        notifyListeners();
      }
    });
  }
  final Ref _ref;
}
