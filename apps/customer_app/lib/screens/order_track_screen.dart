import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:latlong2/latlong.dart';
import '../eta_client.dart';
import '../widgets/order_tracking_map.dart';

Order? _parseOrder(Map<String, dynamic> res) {
  final j = Map<String, dynamic>.from(res);
  final courierLoc = j['courier_locations'];
  if (courierLoc is List && courierLoc.isNotEmpty) {
    j['courier_locations'] = courierLoc.first as Map<String, dynamic>;
  } else if (courierLoc is List) {
    j['courier_locations'] = null;
  }
  return Order.fromJson(j);
}

final orderDetailProvider = FutureProvider.family<Order?, String>((
  ref,
  orderId,
) async {
  final res = await DeliverySupabase.client
      .from('orders')
      .select(
        '*, restaurants(id, name, lat, lng), order_items(*, menu_items(id, name, price)), courier_locations(lat, lng, updated_at)',
      )
      .eq('id', orderId)
      .maybeSingle();
  if (res == null) return null;
  return _parseOrder(Map<String, dynamic>.from(res));
});

final deliveryEtaProvider = FutureProvider.autoDispose.family<int?, String>((
  ref,
  orderId,
) async {
  return fetchDeliveryEta(orderId);
});

/// Geocode delivery address for map marker.
final deliveryAddressCoordsProvider = FutureProvider.autoDispose
    .family<LatLng?, String>((ref, address) async {
      if (address.trim().isEmpty) return null;
      try {
        final locations = await locationFromAddress(address);
        if (locations.isEmpty) return null;
        return LatLng(locations.first.latitude, locations.first.longitude);
      } catch (_) {
        return null;
      }
    });

/// Realtime stream for courier location updates. Only subscribes when order has courier assigned.
final courierLocationStreamProvider = StreamProvider.autoDispose
    .family<CourierLocation?, String>((ref, orderId) {
      final orderAsync = ref.watch(orderDetailProvider(orderId));
      return orderAsync.when(
        data: (order) {
          if (order?.courierId == null || order!.courierId!.isEmpty) {
            return Stream.value(null);
          }
          return DeliverySupabase.client
              .from('courier_locations')
              .stream(primaryKey: ['id'])
              .eq('order_id', orderId)
              .map((data) {
                if (data.isEmpty) return null;
                return CourierLocation.fromJson(
                  Map<String, dynamic>.from(data.first),
                );
              });
        },
        loading: () => Stream.value(null),
        error: (_, _) => Stream.value(null),
      );
    });

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(DesignTokens.spacingLg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius:
            BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'משלוח: ${order.deliveryAddress}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          if (order.items != null && order.items!.isNotEmpty) ...[
            const SizedBox(height: DesignTokens.spacingMd),
            const Divider(height: 1),
            const SizedBox(height: DesignTokens.spacingMd),
            ...order.items!.map((i) {
              final mods = formatOrderItemModifiersForDisplay(i.modifiers);
              return Padding(
                padding: const EdgeInsets.only(bottom: DesignTokens.spacingSm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            i.menuItem?.name ?? '',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (mods.isNotEmpty)
                            Text(
                              mods,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '${i.quantity} x ${i.priceSnapshot.toStringAsFixed(0)} ₪',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              );
            }),
            const Divider(height: 1),
            const SizedBox(height: DesignTokens.spacingMd),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'סה"כ',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Text(
                '${order.total} ₪',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class OrderTrackScreen extends ConsumerStatefulWidget {
  final String orderId;
  const OrderTrackScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderTrackScreen> createState() => _OrderTrackScreenState();
}

class _OrderTrackScreenState extends ConsumerState<OrderTrackScreen> {
  StreamSubscription<List<Map<String, dynamic>>>? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', widget.orderId)
        .listen((_) {
          ref.invalidate(orderDetailProvider(widget.orderId));
          ref.invalidate(deliveryEtaProvider(widget.orderId));
        });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orderDetailProvider(widget.orderId));
    final etaAsync = ref.watch(deliveryEtaProvider(widget.orderId));
    final courierStream = ref.watch(
      courierLocationStreamProvider(widget.orderId),
    );
    final order = async.value;
    final deliveryCoordsAsync = order != null
        ? ref.watch(deliveryAddressCoordsProvider(order.deliveryAddress))
        : const AsyncValue<LatLng?>.data(null);
    return Scaffold(
      appBar: AppBar(title: const Text('סטטוס הזמנה')),
      body: async.when(
        data: (o) {
          if (o == null) return const Center(child: Text('ההזמנה לא נמצאה'));
          final liveEta = etaAsync.value;
          final etaMinutes = liveEta ?? o.etaMinutes;
          final liveCourier = courierStream.value;
          final showMap =
              o.status == 'READY_FOR_PICKUP' ||
              o.status == 'OUT_FOR_DELIVERY' ||
              o.courierLocation != null ||
              liveCourier != null ||
              (o.restaurant?.lat != null && o.restaurant?.lng != null);
          return SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        o.restaurant?.name ?? 'Order',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    Text(
                      o.displayNumber,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                      semanticsLabel: 'מספר הזמנה ${o.displayNumber}',
                    ),
                  ],
                ),
                const SizedBox(height: DesignTokens.spacingSm),
                OrderStatusStepper(
                  currentStatus: o.status,
                  rejected: o.status == 'REJECTED',
                ),
                if (etaMinutes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: DesignTokens.spacingSm),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 18,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'הגעה משוערת: $etaMinutes דקות',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                if (showMap) ...[
                  const SizedBox(height: DesignTokens.spacingLg),
                  OrderTrackingMapWidget(
                    order: o,
                    liveCourierLocation: liveCourier,
                    deliveryLatLng: deliveryCoordsAsync.value,
                  ),
                ],
                const SizedBox(height: DesignTokens.spacingLg),
                _SummaryCard(order: o),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת פרטי ההזמנה',
          onRetry: () => ref.invalidate(orderDetailProvider(widget.orderId)),
        ),
      ),
    );
  }
}
