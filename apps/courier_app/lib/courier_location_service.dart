import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:delivery_common/delivery_common.dart';
import 'location_task_handler.dart';
import 'pending_location_store.dart';

/// In-memory fallback when SQLite unavailable; survives only until app kill.
final List<Map<String, dynamic>> _pendingLocationUpdates = [];

/// Notifier for UI: when pending queue length exceeds this, show warning.
const int pendingLocationWarningThreshold = 20;

/// Current in-memory pending location count. UI can watch this to show a banner when > [pendingLocationWarningThreshold].
int get pendingLocationQueueLength => _pendingLocationUpdates.length;

/// Initializes foreground task and notification. Call from main() after Supabase.init.
/// Flushes any persisted pending locations from previous session.
Future<void> initCourierLocationService() async {
  FlutterForegroundTask.initCommunicationPort();
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'courier_location',
      channelName: globalTranslationService.tr('courier.locationTracking'),
      channelDescription: globalTranslationService.tr('courier.locationTracking'),
      onlyAlertOnce: true,
    ),
    iosNotificationOptions: const IOSNotificationOptions(
      showNotification: true,
      playSound: false,
    ),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(15000),
      autoRunOnBoot: false,
      allowWakeLock: true,
      allowWifiLock: false,
    ),
  );
  FlutterForegroundTask.addTaskDataCallback(_onLocationFromTask);
  _flushPersistedPendingOnInit();
}

Future<void> _flushPersistedPendingOnInit() async {
  if (kIsWeb) return;
  String? courierId;
  String? orderId;
  while (true) {
    final payload = await popPendingLocation();
    if (payload == null) break;
    courierId ??= payload['courier_id'] as String?;
    orderId ??= payload['order_id'] as String?;
    try {
      await DeliverySupabase.client
          .from('courier_locations')
          .upsert(
            {
              'courier_id': payload['courier_id'],
              'order_id': payload['order_id'],
              'lat': payload['lat'],
              'lng': payload['lng'],
              'updated_at': payload['updated_at'],
            },
            onConflict: 'order_id',
          );
    } catch (e) {
      debugPrint('_flushPersistedPendingOnInit upsert error: $e');
      await savePendingLocation(
        courierId: payload['courier_id'] as String,
        orderId: payload['order_id'] as String,
        lat: (payload['lat'] as num).toDouble(),
        lng: (payload['lng'] as num).toDouble(),
        updatedAt: payload['updated_at'] as String,
      );
      break;
    }
  }
}

Future<void> _flushPendingUpdates(String courierId, String orderId) async {
  while (true) {
    final payload = await popPendingLocation();
    if (payload == null) break;
    try {
      await DeliverySupabase.client
          .from('courier_locations')
          .upsert(payload, onConflict: 'order_id');
    } catch (e) {
      debugPrint('_flushPendingUpdates upsert error: $e');
      await savePendingLocation(
        courierId: payload['courier_id'] as String,
        orderId: payload['order_id'] as String,
        lat: (payload['lat'] as num).toDouble(),
        lng: (payload['lng'] as num).toDouble(),
        updatedAt: payload['updated_at'] as String,
      );
      break;
    }
  }
  while (_pendingLocationUpdates.isNotEmpty) {
    final payload = _pendingLocationUpdates.first;
    try {
      await DeliverySupabase.client
          .from('courier_locations')
          .upsert(payload, onConflict: 'order_id');
      _pendingLocationUpdates.removeAt(0);
    } catch (e) {
      debugPrint('_flushPendingUpdates in-memory upsert error: $e');
      break;
    }
  }
}

void _onLocationFromTask(Object data) {
  if (data is! Map) return;
  final lat = data['lat'];
  final lng = data['lng'];
  if (lat is! num || lng is! num) return;
  FlutterForegroundTask.getData(key: 'courierId').then((courierId) {
    FlutterForegroundTask.getData(key: 'orderId').then((orderId) async {
      if (courierId == null || orderId == null) return;
      final payload = {
        'courier_id': courierId,
        'order_id': orderId,
        'lat': lat.toDouble(),
        'lng': lng.toDouble(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      await _flushPendingUpdates(courierId.toString(), orderId.toString());
      try {
        await DeliverySupabase.client
            .from('courier_locations')
            .upsert(payload, onConflict: 'order_id');
      } catch (e) {
        debugPrint('_onLocationFromTask courier_locations upsert error: $e');
        await savePendingLocation(
          courierId: courierId.toString(),
          orderId: orderId.toString(),
          lat: lat.toDouble(),
          lng: lng.toDouble(),
          updatedAt: payload['updated_at'] as String,
        );
        if (_pendingLocationUpdates.length < 50) {
          _pendingLocationUpdates.add(payload);
        }
      }
      // Also update profile location for auto-assignment
      try {
        await DeliverySupabase.client.from('profiles').update({
          'last_lat': lat.toDouble(),
          'last_lng': lng.toDouble(),
          'last_location_at': payload['updated_at'],
        }).eq('id', courierId.toString());
      } catch (e) {
        debugPrint('_onLocationFromTask profiles update error: $e');
      }
    });
  });
}

/// Pre-seeds courier_locations with restaurant coordinates so the customer sees
/// something immediately before the first GPS update. Fails silently.
Future<void> _preSeedCourierLocation(
  String courierId,
  String orderId,
  double lat,
  double lng,
) async {
  try {
    await DeliverySupabase.client.from('courier_locations').upsert(
      {
        'courier_id': courierId,
        'order_id': orderId,
        'lat': lat,
        'lng': lng,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'order_id',
    );
  } catch (e) {
    debugPrint('_preSeedCourierLocation error: $e');
  }
}

/// Start background location tracking for an active delivery. Call when entering active delivery screen.
/// [restaurantLat], [restaurantLng]: optional; when set, geofence around restaurant uses 50m filter to save battery.
Future<void> startCourierLocationTracking({
  required String orderId,
  required String courierId,
  double? restaurantLat,
  double? restaurantLng,
}) async {
  if (kIsWeb) return;
  if (restaurantLat != null && restaurantLng != null) {
    await _preSeedCourierLocation(courierId, orderId, restaurantLat, restaurantLng);
  }
  await FlutterForegroundTask.saveData(key: 'orderId', value: orderId);
  await FlutterForegroundTask.saveData(key: 'courierId', value: courierId);
  if (restaurantLat != null && restaurantLng != null) {
    await FlutterForegroundTask.saveData(
      key: 'restaurantLat',
      value: restaurantLat.toString(),
    );
    await FlutterForegroundTask.saveData(
      key: 'restaurantLng',
      value: restaurantLng.toString(),
    );
  }
  if (await FlutterForegroundTask.isRunningService) {
    await FlutterForegroundTask.restartService();
  } else {
    await FlutterForegroundTask.startService(
      serviceId: 256,
      notificationTitle: globalTranslationService.tr('courier.activeDelivery'),
      notificationText: globalTranslationService.tr('courier.locationTracking'),
      notificationIcon: null,
      notificationButtons: null,
      callback: startLocationTaskCallback,
      serviceTypes: [ForegroundServiceTypes.location],
    );
  }
}

/// Stop background location tracking. Call when leaving active delivery or completing delivery.
Future<void> stopCourierLocationTracking() async {
  if (kIsWeb) return;
  await FlutterForegroundTask.stopService();
}
