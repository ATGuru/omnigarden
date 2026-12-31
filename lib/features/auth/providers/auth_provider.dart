import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'dart:async';

import '../models/app_user.dart';
import '../../../shared/utils/supabase_service.dart';
import '../../../shared/utils/garden_scheduler.dart';
import '../../../shared/utils/garden_sync.dart';
import '../../../shared/utils/local_garden_store.dart';
import '../../../shared/utils/storage_service.dart';
import '../../../shared/utils/cloud_errors.dart';
import '../../calendar/frost_dates.dart';
import '../../gardens/providers/garden_provider.dart';

part 'auth_provider.g.dart';

@riverpod
Future<SharedPreferences> sharedPrefs(SharedPrefsRef ref) =>
    SharedPreferences.getInstance();

@riverpod
class AuthStateNotifier extends _$AuthStateNotifier {
  static const _zipKey  = 'user_zip';
  static const _zoneKey = 'user_zone';
  static const _guestKey = 'is_guest';
  static const _areaSkippedKey = 'area_setup_skipped';

  final _client = Supabase.instance.client;

  @override
  Future<AuthState> build() async {
    final prefs = await ref.watch(sharedPrefsProvider.future);
    final isGuest = prefs.getBool(_guestKey) ?? false;

    // Check if Supabase already restored the session synchronously.
    // If not, wait specifically for initialSession or signedIn event (up to 5s).
    Session? session = _client.auth.currentSession;

    if (session == null) {
      final completer = Completer<void>();
      late StreamSubscription sub;
      sub = _client.auth.onAuthStateChange.listen((data) {
        if (data.event == AuthChangeEvent.initialSession ||
            data.event == AuthChangeEvent.signedIn) {
          if (!completer.isCompleted) {
            sub.cancel();
            completer.complete();
          }
        }
      });

      await completer.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          sub.cancel();
        },
      );

      session = _client.auth.currentSession;
    }

    final user = session?.user != null
        ? AppUser(id: session!.user.id, email: session.user.email ?? '')
        : null;
    final signedIn = user != null;

    String? zip = prefs.getString(_zipKey);
    String? zone = prefs.getString(_zoneKey);
    String? location = prefs.getString('user_location');
    final areaSkipped = prefs.getBool(_areaSkippedKey) ?? false;

  if (user != null) {
    await prefs.setBool(_guestKey, false);
    final profile = await _fetchProfile(user.id);
    if (profile != null) {
      zip = profile['zip'] ?? zip;
      zone = profile['zone'] ?? zone;
      location = profile['location'] ?? location;
      if (zip != null) await prefs.setString(_zipKey, zip);
      if (zone != null) await prefs.setString(_zoneKey, zone);
      if (location != null) await prefs.setString('user_location', location);
      final frostZone = profile['frost_override_zone'] as String?;
      final frostLast = profile['frost_override_last'] as String?;
      final frostFirst = profile['frost_override_first'] as String?;
      if (frostZone != null) await prefs.setString(frostOverrideZoneKey, frostZone);
      if (frostLast != null) await prefs.setString(frostOverrideLastKey, frostLast);
      if (frostFirst != null) await prefs.setString(frostOverrideFirstKey, frostFirst);
    }
    unawaited(() async {
      await GardenSyncService().syncIfSignedIn();
      _refreshGardenProviders();
    }());
  }

  // Keep listening for future auth changes
  final authSub = _client.auth.onAuthStateChange.listen((data) {
    final supaUser = data.session?.user;
    if (supaUser != null) {
      final current = state.value ?? const AuthState();
      state = AsyncData(current.copyWith(
        user: AppUser(id: supaUser.id, email: supaUser.email ?? ''),
        isGuest: false,
      ));
    } else if (data.event == AuthChangeEvent.signedOut) {
      final current = state.value ?? const AuthState();
      state = AsyncData(current.copyWith(user: null, isGuest: true));
    }
  });
  ref.onDispose(() => authSub.cancel());

  if (zone != null && zone.isNotEmpty) {
    if (user != null) {
      unawaited(ref.read(gardenSchedulerProvider).scheduleAll(user.id, zone));
    } else if (isGuest && !signedIn) {
      unawaited(ref.read(gardenSchedulerProvider).scheduleAll(guestUserId, zone));
    }
  }

  // AUTH BUILD: zip=$zip zone=$zone location=$location user=${user?.id} session=${session?.accessToken != null}

  return AuthState(
    user: user,
    isGuest: signedIn ? false : isGuest,
    zip: zip,
    zone: zone,
    location: location,
    areaSkipped: areaSkipped,
  );
}

  Future<Map<String, dynamic>?> _fetchProfile(String userId) async {
    try {
      final res = await _client
          .from('profiles')
          .select('zip, zone, location, frost_override_zone, frost_override_last, frost_override_first')
          .eq('id', userId)
          .maybeSingle();
      return res;
    } catch (_) {
      return null;
    }
  }

  Future<void> signUp({required String email, required String password}) async {
  try {
    final user = await ref.read(authServiceProvider).signUp(
      email: email, password: password,
    );
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_guestKey, false);
    await GardenSyncService().migrateGuestGardenAndSync();
    _refreshGardenProviders();
    final current = state.value ?? const AuthState();
    state = AsyncData(current.copyWith(user: user, isGuest: false));
  } catch (e, st) {
    state = AsyncError(Exception(friendlyCloudError(e)), st);
    rethrow;
  }
}

  Future<void> signIn({required String email, required String password}) async {
  try {
    final user = await ref.read(authServiceProvider).signIn(
      email: email, password: password,
    );
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_guestKey, false);

    String? zip = prefs.getString(_zipKey);
    String? zone = prefs.getString(_zoneKey);
    String? location = prefs.getString('user_location');

    await GardenSyncService().migrateGuestGardenAndSync();
    _refreshGardenProviders();

    zip = prefs.getString(_zipKey) ?? zip;
    zone = prefs.getString(_zoneKey) ?? zone;
    location = prefs.getString('user_location') ?? location;

    if (zip == null || zone == null) {
      final profile = await _fetchProfile(user.id);
      if (profile != null) {
        zip = profile['zip'] ?? zip;
        zone = profile['zone'] ?? zone;
        location = profile['location'] ?? location;
        if (zip != null) await prefs.setString(_zipKey, zip);
        if (zone != null) await prefs.setString(_zoneKey, zone);
        if (location != null) await prefs.setString('user_location', location);
      }
    }

    final scheduler = ref.read(gardenSchedulerProvider);
    if (zone != null && zone.isNotEmpty) {
      unawaited(scheduler.scheduleAll(user.id, zone));
    }

    final current = state.value ?? const AuthState();
    state = AsyncData(current.copyWith(
      user: user,
      isGuest: false,
      zip: zip,
      zone: zone,
      location: location,
    ));
  } catch (e, st) {
    state = AsyncError(Exception(friendlyCloudError(e)), st);
    rethrow;
  }
}

  Future<void> continueAsGuest() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_guestKey, true);
    final current = state.value ?? const AuthState();
    state = AsyncData(current.copyWith(isGuest: true));
    if (current.zone != null && current.zone!.isNotEmpty) {
      unawaited(
        ref.read(gardenSchedulerProvider).scheduleAll(
              guestUserId,
              current.zone!,
            ),
      );
    }
  }

  // Called after zip entry screen — saves to both Supabase and local cache
  Future<void> saveZip(String zip, String zone, {String? location}) async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    final previousZone = prefs.getString(_zoneKey);
    if (zip.isNotEmpty) {
      await prefs.setString(_zipKey, zip);
    } else {
      await prefs.remove(_zipKey);
    }
    await prefs.setString(_zoneKey, zone);
    await prefs.setBool(_areaSkippedKey, false);
    if (location != null) await prefs.setString('user_location', location);
    if (previousZone != null && previousZone != zone) {
      await FrostDatesStore.reset(zone);
    }
    ref.invalidate(frostDatesProvider);
    final userId = _client.auth.currentUser?.id;
    final isGuest = prefs.getBool(_guestKey) ?? false;
    unawaited(
      rescheduleGardenReminders(
        scheduler: ref.read(gardenSchedulerProvider),
        zone: zone,
        userId: userId,
        isGuest: isGuest,
      ),
    );

    // Persist to Supabase so it survives reinstalls / new devices
    if (userId != null) {
      try {
        await _client.from('profiles').upsert({
          'id':       userId,
          'zip':      zip,
          'zone':     zone,
          'location': location,
        });
        unawaited(GardenSyncService().syncIfSignedIn());
      } catch (_) {
        // ZIP and zone are already stored on the phone.
      }
    }

    final current = state.value ?? const AuthState();
    state = AsyncData(current.copyWith(
      zip: zip.isEmpty ? null : zip,
      zone: zone,
      location: location,
      areaSkipped: false,
    ));
  }

  Future<void> skipAreaSetup() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_areaSkippedKey, true);
    await prefs.remove(_zipKey);
    await prefs.remove(_zoneKey);
    await prefs.remove('user_location');
    final current = state.value ?? const AuthState();
    state = AsyncData(current.copyWith(
      zip: null,
      zone: null,
      location: null,
      areaSkipped: true,
    ));
  }

  Future<void> deleteAccount() async {
  final userId = _client.auth.currentUser?.id;
  if (userId == null) return;

  try {
    await StorageService().deleteAllPhotosForCurrentUser();
    await _client.rpc('delete_user_account', params: {'user_id': userId});
    await _client.auth.signOut();

    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.clear();
    await LocalGardenStore().clearAllLocalGardenData();
    await prefs.setBool(_guestKey, true);

    state = AsyncData(const AuthState(isGuest: true, areaSkipped: false));
  } catch (e) {
    throw Exception(friendlyCloudError(
      e,
      fallback: 'Could not delete the account. Try again when the phone is online.',
    ));
  }
}

  Future<void> signOut() async {
    try {
      await GardenSyncService().syncIfSignedIn();
    } catch (_) {}
    await ref.read(authServiceProvider).signOut();
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_guestKey, true);
    await LocalGardenStore().markGardenOwner(guestUserId);

    final current = state.value ?? const AuthState();
    state = AsyncData(current.copyWith(
      user: null,
      isGuest: true,
    ));
  }

  void _refreshGardenProviders() {
    ref.invalidate(gardensProvider);
    ref.invalidate(gardenNotifierProvider);
    ref.invalidate(gardenPlantIdsProvider);
    ref.invalidate(gardenPlantRecordsProvider);
    ref.invalidate(journalEntriesProvider);
  }
}

@riverpod
Future<AuthState> authState(AuthStateRef ref) =>
    ref.watch(authStateNotifierProvider.future);
