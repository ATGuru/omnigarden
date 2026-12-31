import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import 'zip_lookup.dart';

class LocationAreaResult {
  const LocationAreaResult({
    this.zip,
    this.zone,
    this.location,
    this.error,
  });

  final String? zip;
  final String? zone;
  final String? location;
  final String? error;

  bool get hasArea => zone != null && zone!.isNotEmpty;
}

/// Coarse, on-device location only. Nothing is sent to OmniGarden servers.
class LocationAreaService {
  Future<LocationAreaResult> detectArea() async {
    final permission = await Permission.locationWhenInUse.request();
    if (!permission.isGranted && !permission.isLimited) {
      return const LocationAreaResult(
        error:
            'Location permission was not granted. Enter your ZIP code or choose a zone.',
      );
    }

    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) {
      return const LocationAreaResult(
        error:
            'Location is turned off on this phone. Enter your ZIP code or choose a zone.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return await areaFromCoordinates(position.latitude, position.longitude);
    } catch (_) {
      return const LocationAreaResult(
        error:
            'The phone could not find a location. Enter your ZIP code or choose a zone.',
      );
    }
  }

  Future<LocationAreaResult> areaFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      final places = await placemarkFromCoordinates(latitude, longitude);
      if (places.isEmpty) {
        return const LocationAreaResult(
          error:
              'No ZIP code was found for this location. Enter your ZIP code or choose a zone.',
        );
      }
      final place = places.first;
      final zip = (place.postalCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final five = zip.length >= 5 ? zip.substring(0, 5) : '';
      if (five.length == 5) {
        final lookedUp = await lookupZip(five);
        if (lookedUp != null) {
          final city = place.locality;
          final state = place.administrativeArea;
          final label = [
            if (city != null && city.isNotEmpty) city,
            if (state != null && state.isNotEmpty) state,
          ].join(', ');
          return LocationAreaResult(
            zip: five,
            zone: lookedUp['zone'],
            location: label.isNotEmpty ? label : lookedUp['location'],
          );
        }
      }

      final city = place.locality ?? place.subAdministrativeArea;
      final state = place.administrativeArea;
      final label = [
        if (city != null && city.isNotEmpty) city,
        if (state != null && state.isNotEmpty) state,
      ].join(', ');
      return LocationAreaResult(
        location: label.isEmpty ? null : label,
        error:
            'A ZIP code could not be matched to a zone. Enter your ZIP code or choose a zone.',
      );
    } catch (_) {
      return const LocationAreaResult(
        error:
            'The phone could not turn this location into a ZIP code. Enter your ZIP code or choose a zone.',
      );
    }
  }
}
