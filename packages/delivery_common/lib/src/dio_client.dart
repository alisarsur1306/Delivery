import 'package:dio/dio.dart';
import 'package:dio_smart_retry/dio_smart_retry.dart';

/// Shared Dio instance with Retry and Exponential Backoff for weak connectivity (e.g. couriers).
/// Use for Edge Function calls or any API that should retry on 5xx / network errors.
Dio createDeliveryDio({String? baseUrl}) {
  final dio = Dio(BaseOptions(baseUrl: baseUrl ?? ''));
  dio.interceptors.add(
    RetryInterceptor(
      dio: dio,
      retries: 4,
      retryDelays: const [
        Duration(seconds: 1),
        Duration(seconds: 2),
        Duration(seconds: 4),
        Duration(seconds: 8),
      ],
    ),
  );
  return dio;
}
