import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:geocoding/geocoding.dart' show Geocoding, Placemark;
import 'package:geolocator/geolocator.dart';

/// Why the device location could not be read, shown to the customer as-is.
class DeviceLocationException implements Exception {
  const DeviceLocationException(this.message, {this.openSettings = false});
  final String message;

  /// True when only the system settings can fix it (permission denied forever).
  final bool openSettings;
}

/// Shows the system location permission prompt if it has not been answered yet.
/// Returns true when the app may read the location.
Future<bool> requestLocationPermission() async {
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  return permission == LocationPermission.whileInUse ||
      permission == LocationPermission.always;
}

/// Tablets without GPS, and phones indoors, only get a network position.
Future<Position> _readPosition() async {
  try {
    return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)));
  } catch (_) {
    return Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15)));
  }
}

/// The current device position, asking for permission when needed.
/// Every failure surfaces as a [DeviceLocationException] with a message for the customer.
Future<Position> currentDeviceLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const DeviceLocationException(
          'فعّل خدمة الموقع (GPS) في جهازك ثم حاول مرة أخرى.');
    }
    if (!await requestLocationPermission()) {
      final deniedForever = await Geolocator.checkPermission() ==
          LocationPermission.deniedForever;
      throw DeviceLocationException(
          deniedForever
              ? 'إذن الموقع مرفوض. فعّله من إعدادات التطبيق.'
              : 'لم يتم السماح بالوصول إلى موقعك.',
          openSettings: deniedForever);
    }
    return await _readPosition();
  } on DeviceLocationException {
    rethrow;
  } catch (_) {
    throw const DeviceLocationException(
        'تعذّر تحديد موقعك الآن. تأكد من الإشارة وحاول مرة أخرى.');
  }
}

/// Reads the address of a position from the phone's own geocoder.
@visibleForTesting
Future<List<Placemark>> Function(
        double latitude, double longitude, Locale locale) placemarksAt =
    (latitude, longitude, locale) =>
        Geocoding(locale: locale).placemarkFromCoordinates(latitude, longitude);

/// The Arabic street address of a position, and the matching entry of
/// [deliveryCities] (null when the position is outside all of them).
/// Throws when the geocoder is unavailable, e.g. offline.
Future<({String address, String? city})> addressAt(
    double latitude, double longitude, List<String> deliveryCities) async {
  // The dashboard may name its cities in Arabic or in English.
  final found = await Future.wait([
    for (final language in ['ar', 'en'])
      placemarksAt(latitude, longitude, Locale(language)),
  ]).timeout(const Duration(seconds: 10));
  final names = {
    for (final places in found)
      for (final place in places) ...[
        place.locality?.toLowerCase(),
        place.subAdministrativeArea?.toLowerCase(),
      ]
  };
  final place = found.first.first;
  final parts = [place.subLocality, place.thoroughfare, place.subThoroughfare]
      .whereType<String>()
      .where((part) => part.isNotEmpty);
  return (
    address: parts.isEmpty ? place.street ?? '' : parts.join('، '),
    city: deliveryCities
        .where((city) => names.contains(city.toLowerCase()))
        .firstOrNull,
  );
}
