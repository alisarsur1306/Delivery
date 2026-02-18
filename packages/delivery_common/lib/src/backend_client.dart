import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:delivery_common/delivery_common.dart';

/// Calls Backend POST /api/eta/pre-checkout with JWT. Returns null on failure or if backend not configured.
Future<({int etaMinutes, double deliveryFee})?> fetchPreCheckoutEtaFromBackend({
  required String baseUrl,
  required String accessToken,
  required String restaurantId,
  double? lat,
  double? lng,
}) async {
  final dio = createDeliveryDio(baseUrl: baseUrl);
  try {
    final res = await dio.post<Map<String, dynamic>>(
      '/api/eta/pre-checkout',
      data: {
        'restaurantId': restaurantId,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      },
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
        contentType: 'application/json',
      ),
    );
    final data = res.data;
    if (data == null) return null;
    final etaMinutes = data['etaMinutes'] as int?;
    final deliveryFee = (data['deliveryFee'] as num?)?.toDouble();
    if (etaMinutes == null || deliveryFee == null) return null;
    return (etaMinutes: etaMinutes, deliveryFee: deliveryFee);
  } catch (e) {
    debugPrint('BackendClient preCheckoutEta error: $e');
    return null;
  }
}
