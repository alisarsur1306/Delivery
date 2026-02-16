import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:fl_location/fl_location.dart';
import '../courier_location_service.dart';

final myActiveOrdersProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return <Order>[];
  final res = await DeliverySupabase.client
      .from('orders')
      .select(
        '*, restaurants(id, name, address, lat, lng), order_items(*, menu_items(name))',
      )
      .eq('courier_id', uid)
      .inFilter('status', ['OUT_FOR_DELIVERY', 'READY_FOR_PICKUP'])
      .order('created_at', ascending: false);
  final list = (res as List)
      .map((e) => Order.fromJson(Map<String, dynamic>.from(e)))
      .toList();
  return list;
});

class ActiveDeliveryScreen extends ConsumerStatefulWidget {
  const ActiveDeliveryScreen({super.key});

  @override
  ConsumerState<ActiveDeliveryScreen> createState() =>
      _ActiveDeliveryScreenState();
}

class _ActiveDeliveryScreenState extends ConsumerState<ActiveDeliveryScreen> {
  String? _trackingOrderId;
  StreamSubscription? _realtimeSub;
  String? _updatingOrderId;

  @override
  void initState() {
    super.initState();
    final uid = currentUserId;
    if (uid != null) {
      _realtimeSub = DeliverySupabase.client
          .from('orders')
          .stream(primaryKey: ['id'])
          .eq('courier_id', uid)
          .listen((_) => ref.invalidate(myActiveOrdersProvider));
    }
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    stopCourierLocationTracking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(myActiveOrdersProvider, (prev, next) {
      next.whenData((orders) {
        if (orders.isNotEmpty) {
          final primary = orders.first;
          if (_trackingOrderId != primary.id && mounted) {
            _trackingOrderId = primary.id;
            final rest = primary.restaurant;
            _startTrackingIfNeeded(
              primary.id,
              currentUserId ?? '',
              restaurantLat: rest?.lat,
              restaurantLng: rest?.lng,
            );
          }
        } else if (mounted) {
          _trackingOrderId = null;
          stopCourierLocationTracking();
        }
      });
    });
    final async = ref.watch(myActiveOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('משלוחים פעילים')),
      body: async.when(
        data: (orders) {
          if (orders.isEmpty) {
            return const EmptyState(
              title: 'אין משלוחים פעילים',
              subtitle: 'אקח משלוח מהרשימה הפנויה',
              icon: Icons.local_shipping,
            );
          }
          return ListView.builder(
            padding: const EdgeInsetsDirectional.all(16),
            itemCount: orders.length,
            itemBuilder: (_, i) {
              final o = orders[i];
              return Card(
                margin: const EdgeInsetsDirectional.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              o.restaurant?.name ?? '',
                              style: Theme.of(context).textTheme.titleLarge,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
                      if ((o.customerName ?? '').isNotEmpty)
                        Text(
                          'לקוח: ${o.customerName}',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      StatusChip(status: o.status),
                      const SizedBox(height: 8),
                      Text(
                        'כתובת: ${o.deliveryAddress}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (o.items != null && o.items!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'פרטי הזמנה',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        ...o.items!.map((item) {
                          final mods =
                              formatOrderItemModifiersForDisplay(item.modifiers);
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(bottom: 4),
                            child: Text(
                              '${item.quantity}x ${item.menuItem?.name ?? ''}${mods.isNotEmpty ? ' ($mods)' : ''}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 16),
                      if (o.status == 'READY_FOR_PICKUP')
                        _StatusActionButton(
                          label: 'אספתי - בדרך',
                          updating: _updatingOrderId == o.id,
                          onPressed: () => _updateStatus(o, 'OUT_FOR_DELIVERY'),
                        ),
                      if (o.status == 'OUT_FOR_DELIVERY')
                        _StatusActionButton(
                          label: 'הושלמה',
                          updating: _updatingOrderId == o.id,
                          onPressed: () => _updateStatus(o, 'DELIVERED'),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת המשלוחים',
          onRetry: () => ref.invalidate(myActiveOrdersProvider),
        ),
      ),
    );
  }

  Future<void> _startTrackingIfNeeded(
    String orderId,
    String courierId, {
    double? restaurantLat,
    double? restaurantLng,
  }) async {
    final granted = await _requestLocationPermission();
    if (granted) {
      await startCourierLocationTracking(
        orderId: orderId,
        courierId: courierId,
        restaurantLat: restaurantLat,
        restaurantLng: restaurantLng,
      );
    }
  }

  Future<void> _updateStatus(Order o, String newStatus) async {
    setState(() => _updatingOrderId = o.id);
    try {
      await DeliverySupabase.client
          .from('orders')
          .update({'status': newStatus})
          .eq('id', o.id);
      if (mounted) ref.invalidate(myActiveOrdersProvider);
    } catch (e) {
      debugPrint('Order status update failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('שגיאה בעדכון הסטטוס. נסה שוב.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingOrderId = null);
    }
  }

  Future<bool> _requestLocationPermission() async {
    if (!await FlLocation.isLocationServicesEnabled) return false;
    var permission = await FlLocation.checkLocationPermission();
    if (permission == LocationPermission.denied) {
      permission = await FlLocation.requestLocationPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    if (permission == LocationPermission.whileInUse) {
      permission = await FlLocation.requestLocationPermission();
      if (permission != LocationPermission.always) return false;
    }
    return true;
  }
}

class _StatusActionButton extends StatelessWidget {
  const _StatusActionButton({
    required this.label,
    required this.updating,
    required this.onPressed,
  });

  final String label;
  final bool updating;
  final VoidCallback onPressed;

  static const _loadingIndicator = SizedBox(
    height: 24,
    width: 24,
    child: CircularProgressIndicator(strokeWidth: 2),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: FilledButton(
        onPressed: updating ? null : onPressed,
        child: updating ? _loadingIndicator : Text(label),
      ),
    );
  }
}
