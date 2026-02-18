import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

/// User delivery location: coordinates + human-readable address.
class DeliveryLocation {
  final double lat;
  final double lng;
  final String address;

  const DeliveryLocation({
    required this.lat,
    required this.lng,
    required this.address,
  });
}

/// Gets current position and reverse-geocodes to address.
Future<DeliveryLocation?> getCurrentDeliveryLocation() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return null;

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    return null;
  }

  final pos = await Geolocator.getCurrentPosition(
    timeLimit: const Duration(seconds: 10),
  );

  String address =
      '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
  try {
    final placemarks = await placemarkFromCoordinates(
      pos.latitude,
      pos.longitude,
    );
    if (placemarks.isNotEmpty) {
      final p = placemarks.first;
      final parts = [
        p.street,
        p.subLocality,
        p.locality,
        p.country,
      ]
          .map<String>((x) => x ?? '')
          .where((s) => s.isNotEmpty);
      if (parts.isNotEmpty) {
        address = parts.join(', ');
      }
    }
  } catch (e) {
    debugPrint('LocationService getCurrent geocoding error: $e');
  }

  return DeliveryLocation(
    lat: pos.latitude,
    lng: pos.longitude,
    address: address,
  );
}
