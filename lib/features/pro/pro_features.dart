import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local Pro switch. Pricing is not decided, so this stays on for testers.
/// No billing or purchase SDK is wired to this flag.
const proFeaturesEnabledKey = 'pro_features_enabled';

class ProFeatures {
  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(proFeaturesEnabledKey) ?? true;
  }

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(proFeaturesEnabledKey, value);
  }
}

class ProFeaturesNotifier extends StateNotifier<bool> {
  ProFeaturesNotifier() : super(true) {
    _load();
  }

  Future<void> _load() async {
    state = await ProFeatures.isEnabled();
  }

  Future<void> setEnabled(bool value) async {
    state = value;
    await ProFeatures.setEnabled(value);
  }
}

final proFeaturesEnabledProvider =
    StateNotifierProvider<ProFeaturesNotifier, bool>((ref) {
  return ProFeaturesNotifier();
});
