import 'package:supabase_flutter/supabase_flutter.dart';

/// Looks up a ZIP in Supabase, then falls back to a local prefix map so guest
/// setup still works when the online project is paused.
Future<Map<String, String>?> lookupZip(String zip) async {
  if (zip.length != 5) return null;
  try {
    final res = await Supabase.instance.client
        .from('zip_codes')
        .select('city, state_abbr, zone')
        .eq('zip', zip)
        .maybeSingle();
    if (res != null) {
      return {
        'zone': res['zone'] as String,
        'location': '${res['city']}, ${res['state_abbr']}',
      };
    }
  } catch (_) {}
  return localZipLookup(zip);
}

Map<String, String>? localZipLookup(String zip) {
  if (zip.length != 5) return null;
  final prefix = int.tryParse(zip.substring(0, 3));
  if (prefix == null) return null;

  final zone = _zoneForPrefix(prefix);
  if (zone == null) return null;
  return {
    'zone': zone,
    'location': 'ZIP $zip',
  };
}

String? _zoneForPrefix(int prefix) {
  // Coarse US prefix map used only when the online ZIP table is unavailable.
  // Unknown prefixes return null so the app never invents a zone.
  if (prefix >= 430 && prefix <= 458) return 'Zone 6a'; // Ohio / Indiana
  if (prefix == 468) return 'Zone 6a';
  if (prefix >= 460 && prefix <= 479) return 'Zone 5b';
  if (prefix >= 480 && prefix <= 499) return 'Zone 5b'; // Michigan
  if (prefix >= 500 && prefix <= 528) return 'Zone 5a'; // Iowa
  if (prefix >= 530 && prefix <= 549) return 'Zone 5a'; // Wisconsin
  if (prefix >= 550 && prefix <= 567) return 'Zone 4b'; // Minnesota
  if (prefix >= 600 && prefix <= 629) return 'Zone 5b'; // Illinois
  if (prefix >= 630 && prefix <= 658) return 'Zone 6a'; // Missouri
  if (prefix >= 660 && prefix <= 679) return 'Zone 6a'; // Kansas
  if (prefix >= 680 && prefix <= 693) return 'Zone 5a'; // Nebraska
  if (prefix >= 700 && prefix <= 714) return 'Zone 8b';
  if (prefix >= 716 && prefix <= 729) return 'Zone 7b';
  if (prefix >= 730 && prefix <= 749) return 'Zone 7a';
  if (prefix >= 750 && prefix <= 799) return 'Zone 8a';
  if (prefix >= 800 && prefix <= 816) return 'Zone 5b';
  if (prefix >= 900 && prefix <= 961) return 'Zone 9b';
  if (prefix >= 970 && prefix <= 994) return 'Zone 8b';
  if (prefix >= 995 && prefix <= 999) return 'Zone 4b';
  if (prefix >= 10 && prefix <= 149) return 'Zone 6b';
  if (prefix >= 150 && prefix <= 196) return 'Zone 6b';
  if (prefix >= 197 && prefix <= 268) return 'Zone 7a';
  if (prefix >= 270 && prefix <= 289) return 'Zone 7b';
  if (prefix >= 290 && prefix <= 349) return 'Zone 8b';
  if (prefix >= 350 && prefix <= 369) return 'Zone 8a';
  if (prefix >= 370 && prefix <= 385) return 'Zone 7a';
  if (prefix >= 386 && prefix <= 397) return 'Zone 8a';
  if (prefix >= 400 && prefix <= 427) return 'Zone 6b';
  if (prefix >= 570 && prefix <= 577) return 'Zone 4b';
  if (prefix >= 580 && prefix <= 588) return 'Zone 4a';
  if (prefix >= 590 && prefix <= 599) return 'Zone 4b';
  if (prefix >= 820 && prefix <= 831) return 'Zone 5a';
  if (prefix >= 832 && prefix <= 838) return 'Zone 5b';
  if (prefix >= 840 && prefix <= 847) return 'Zone 6b';
  if (prefix >= 850 && prefix <= 865) return 'Zone 9a';
  if (prefix >= 870 && prefix <= 884) return 'Zone 7a';
  if (prefix >= 889 && prefix <= 898) return 'Zone 8b';
  if (prefix >= 967 && prefix <= 968) return 'Zone 9b';
  return null;
}
