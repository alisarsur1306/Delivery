import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

/// Live map showing courier location, restaurant, and optionally delivery address.
/// [liveCourierLocation] overrides order.courierLocation when provided (from Realtime).
class OrderTrackingMapWidget extends StatelessWidget {
  final Order order;
  final CourierLocation? liveCourierLocation;
  final LatLng? deliveryLatLng;

  const OrderTrackingMapWidget({
    super.key,
    required this.order,
    this.liveCourierLocation,
    this.deliveryLatLng,
  });

  /// Status-aware empty state message when no map points to show.
  String _getEmptyStateMessage(BuildContext context) {
    final hasCourier = order.courierId != null && order.courierId!.isNotEmpty;
    final status = order.status.toUpperCase();

    if (hasCourier && status == 'READY_FOR_PICKUP') {
      return 'השליח בדרך למסעדה';
    }
    if (hasCourier && status == 'OUT_FOR_DELIVERY') {
      return 'המיקום יתעדכן כשהשליח יצא לדרך';
    }
    return 'המיקום יתעדכן כשהשליח יצא לדרך';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final points = <LatLng>[];
    if (order.restaurant?.lat != null && order.restaurant?.lng != null) {
      points.add(LatLng(order.restaurant!.lat!, order.restaurant!.lng!));
    }
    final courier = liveCourierLocation ?? order.courierLocation;
    if (courier != null) {
      points.add(LatLng(courier.lat, courier.lng));
    }
    if (deliveryLatLng != null) {
      points.add(deliveryLatLng!);
    }

    if (points.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        ),
        alignment: Alignment.center,
        child: Text(
          _getEmptyStateMessage(context),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
          textAlign: TextAlign.center,
        ),
      );
    }

    final center = _computeCenter(points);
    final zoom = points.length == 1 ? 14.0 : _computeZoomForPoints(points);

    return SizedBox(
      height: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: zoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.delivery.customer_app',
            ),
            MarkerLayer(
              markers: _buildMarkers(context),
            ),
          ],
        ),
      ),
    );
  }

  List<Marker> _buildMarkers(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final markers = <Marker>[];

    if (order.restaurant?.lat != null && order.restaurant?.lng != null) {
      markers.add(
        Marker(
          point: LatLng(order.restaurant!.lat!, order.restaurant!.lng!),
          width: 40,
          height: 40,
          child: Icon(
            Icons.restaurant,
            color: scheme.tertiary,
            size: 32,
          ),
        ),
      );
    }

    final courier = liveCourierLocation ?? order.courierLocation;
    if (courier != null) {
      markers.add(
        Marker(
          point: LatLng(courier.lat, courier.lng),
          width: 48,
          height: 48,
          child: Icon(
            Icons.delivery_dining,
            color: scheme.primary,
            size: 40,
          ),
        ),
      );
    }

    if (deliveryLatLng != null) {
      markers.add(
        Marker(
          point: deliveryLatLng!,
          width: 40,
          height: 40,
          child: Icon(
            Icons.location_on,
            color: scheme.error,
            size: 32,
          ),
        ),
      );
    }

    return markers;
  }

  LatLng _computeCenter(List<LatLng> points) {
    if (points.isEmpty) return const LatLng(32.0853, 34.7818);
    if (points.length == 1) return points.first;
    double latSum = 0, lngSum = 0;
    for (final p in points) {
      latSum += p.latitude;
      lngSum += p.longitude;
    }
    return LatLng(latSum / points.length, lngSum / points.length);
  }

  double _computeZoomForPoints(List<LatLng> points) {
    if (points.length < 2) return 14.0;
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final latSpan = maxLat - minLat;
    final lngSpan = maxLng - minLng;
    final span = latSpan > lngSpan ? latSpan : lngSpan;
    if (span < 0.001) return 17.0;
    if (span < 0.005) return 15.0;
    if (span < 0.02) return 13.0;
    if (span < 0.05) return 12.0;
    return 11.0;
  }
}
