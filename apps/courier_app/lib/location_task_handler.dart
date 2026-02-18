// Background location task for courier: sends lat/lng to main isolate;
// main isolate uploads to Supabase (courier_locations).
// Adaptive: 20m filter when moving, 50m when stationary (saves battery). Geofence: at restaurant use 50m.

import 'dart:async';
import 'dart:math' show cos, sqrt, asin;
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:fl_location/fl_location.dart';

const _minDistanceMoving = 20.0;
const _minDistanceStationary = 50.0;
const _stationaryRadiusM = 40.0;
const _geofenceRadiusM = 100.0;
const _maxRecentPositions = 3;

double _distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const p = 0.017453292519943295;
  final a =
      0.5 -
      cos((lat2 - lat1) * p) / 2 +
      cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
  return 12742 * asin(sqrt(a)) * 1000; // km -> m
}

@pragma('vm:entry-point')
void startLocationTaskCallback() {
  FlutterForegroundTask.setTaskHandler(CourierLocationTaskHandler());
}

class CourierLocationTaskHandler extends TaskHandler {
  StreamSubscription<Location>? _subscription;
  double? _lastLat;
  double? _lastLng;
  final List<({double lat, double lng})> _recentPositions = [];
  double? _geofenceLat;
  double? _geofenceLng;

  double _getMinDistanceMeters(double lat, double lng) {
    bool inGeofence = false;
    if (_geofenceLat != null && _geofenceLng != null) {
      final d = _distanceMeters(_geofenceLat!, _geofenceLng!, lat, lng);
      inGeofence = d < _geofenceRadiusM;
    }
    if (inGeofence) return _minDistanceStationary;
    if (_recentPositions.length < _maxRecentPositions) {
      return _minDistanceMoving;
    }
    final first = _recentPositions.first;
    for (final p in _recentPositions) {
      if (_distanceMeters(first.lat, first.lng, p.lat, p.lng) >
          _stationaryRadiusM) {
        return _minDistanceMoving;
      }
    }
    return _minDistanceStationary;
  }

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final restaurantLat = await FlutterForegroundTask.getData(
      key: 'restaurantLat',
    );
    final restaurantLng = await FlutterForegroundTask.getData(
      key: 'restaurantLng',
    );
    if (restaurantLat != null && restaurantLng != null) {
      final latVal = double.tryParse(restaurantLat.toString());
      final lngVal = double.tryParse(restaurantLng.toString());
      if (latVal != null && lngVal != null) {
        _geofenceLat = latVal;
        _geofenceLng = lngVal;
      }
    }

    _subscription = FlLocation.getLocationStream().listen((Location location) {
      final lat = location.latitude;
      final lng = location.longitude;
      final minDist = _getMinDistanceMeters(lat, lng);
      if (_lastLat != null && _lastLng != null) {
        final d = _distanceMeters(_lastLat!, _lastLng!, lat, lng);
        if (d < minDist) return;
      }
      _lastLat = lat;
      _lastLng = lng;
      _recentPositions.add((lat: lat, lng: lng));
      if (_recentPositions.length > _maxRecentPositions) {
        _recentPositions.removeAt(0);
      }
      FlutterForegroundTask.updateService(
        notificationText:
            '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
      );
      FlutterForegroundTask.sendDataToMain({'lat': lat, 'lng': lng});
    });
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Not used; location stream drives updates
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _subscription?.cancel();
    _subscription = null;
    _lastLat = null;
    _lastLng = null;
    _recentPositions.clear();
    _geofenceLat = null;
    _geofenceLng = null;
  }

  @override
  void onReceiveData(Object data) {}

  @override
  void onNotificationButtonPressed(String id) {}

  @override
  void onNotificationPressed() {}

  @override
  void onNotificationDismissed() {}
}
