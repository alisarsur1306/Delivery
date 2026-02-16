import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/location_service.dart';

/// User's delivery location – auto-detected from GPS, shared across app.
/// Use ref.invalidate(deliveryLocationProvider) to refresh.
final deliveryLocationProvider = FutureProvider.autoDispose<DeliveryLocation?>((
  ref,
) async {
  return getCurrentDeliveryLocation();
});
