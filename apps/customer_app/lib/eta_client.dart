import 'package:flutter/foundation.dart';
import 'package:delivery_common/delivery_common.dart';

const _backendUrl = String.fromEnvironment('BACKEND_URL', defaultValue: '');

/// Discovery ETA for restaurant list. Returns map restaurantId -> etaMinutes.
/// Pass [lat]/[lng] when available for distance-based ETA per restaurant.
Future<Map<String, int>> fetchDiscoveryEta(
  List<String> restaurantIds, {
  double? lat,
  double? lng,
}) async {
  if (restaurantIds.isEmpty) return {};
  final body = <String, dynamic>{'restaurantIds': restaurantIds};
  if (lat != null && lng != null) {
    body['lat'] = lat;
    body['lng'] = lng;
  }
  try {
    final session = DeliverySupabase.auth.currentSession;
    final res = session != null
        ? await DeliverySupabase.client.functions.invoke(
            'discovery-eta',
            body: body,
            headers: {'Authorization': 'Bearer ${session.accessToken}'},
          )
        : await DeliverySupabase.client.functions.invoke(
            'discovery-eta',
            body: body,
          );
    if (res.data == null || res.status != 200) return {};
    final data = res.data as Map<String, dynamic>?;
    final eta = data?['eta'] as Map<String, dynamic>?;
    if (eta == null) return {};
    return eta.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0));
  } catch (e) {
    debugPrint('EtaClient fetchDiscoveryEta error: $e');
    return {};
  }
}

/// Pre-checkout ETA and delivery fee. Pass lat/lng if available for accurate distance.
/// Tries Backend (with JWT) if BACKEND_URL is set, else Edge Function.
Future<({int etaMinutes, double deliveryFee})?> fetchPreCheckoutEta({
  required String restaurantId,
  double? lat,
  double? lng,
}) async {
  try {
    if (_backendUrl.isNotEmpty) {
      final session = DeliverySupabase.auth.currentSession;
      if (session != null) {
        final fromBackend = await fetchPreCheckoutEtaFromBackend(
          baseUrl: _backendUrl,
          accessToken: session.accessToken,
          restaurantId: restaurantId,
          lat: lat,
          lng: lng,
        );
        if (fromBackend != null) return fromBackend;
      }
    }
    final body = <String, dynamic>{'restaurantId': restaurantId};
    if (lat != null && lng != null) {
      body['lat'] = lat;
      body['lng'] = lng;
    }
    final uid = currentUserId;
    if (uid != null) body['customerId'] = uid;
    final session = DeliverySupabase.auth.currentSession;
    final res = session != null
        ? await DeliverySupabase.client.functions.invoke(
            'pre-checkout-eta',
            body: body,
            headers: {'Authorization': 'Bearer ${session.accessToken}'},
          )
        : await DeliverySupabase.client.functions.invoke(
            'pre-checkout-eta',
            body: body,
          );
    if (res.data == null || res.status != 200) return null;
    final data = res.data;
    if (data is! Map<String, dynamic>) return null;
    final etaMinutes = (data['etaMinutes'] as num?)?.toInt();
    final deliveryFee = (data['deliveryFee'] as num?)?.toDouble();
    if (etaMinutes == null || deliveryFee == null) return null;
    return (etaMinutes: etaMinutes, deliveryFee: deliveryFee);
  } catch (e) {
    debugPrint('EtaClient fetchPreCheckoutEta error: $e');
    return null;
  }
}

/// Live delivery ETA for order tracking.
Future<int?> fetchDeliveryEta(String orderId) async {
  try {
    final session = DeliverySupabase.auth.currentSession;
    final res = session != null
        ? await DeliverySupabase.client.functions.invoke(
            'delivery-eta',
            body: {'orderId': orderId},
            headers: {'Authorization': 'Bearer ${session.accessToken}'},
          )
        : await DeliverySupabase.client.functions.invoke(
            'delivery-eta',
            body: {'orderId': orderId},
          );
    if (res.data == null || res.status != 200) return null;
    final data = res.data;
    if (data is! Map<String, dynamic>) return null;
    final eta = data['etaMinutes'];
    return eta != null ? (eta as num).toInt() : null;
  } catch (e) {
    debugPrint('EtaClient fetchDeliveryEta error: $e');
    return null;
  }
}
