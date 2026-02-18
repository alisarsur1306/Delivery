import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geocoding/geocoding.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:latlong2/latlong.dart';
import '../eta_client.dart';
import '../widgets/order_tracking_map.dart';

final _t = globalTranslationService;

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
      } catch (e) {
        debugPrint('deliveryAddressCoordsProvider error: $e');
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
      padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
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
                order.orderType == 'pickup' ? Icons.store : Icons.location_on,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  order.orderType == 'pickup'
                      ? _t.tr('common.pickup')
                      : _t.tr('customer.orderTrack.deliveryTo', args: {'address': order.deliveryAddress}),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: DesignTokens.spacingSm),
          Row(
            children: [
              Icon(
                order.paymentMethod == 'credit_card'
                    ? Icons.credit_card
                    : Icons.money,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                _t.tr('customer.orderTrack.paymentLabel', args: {
                  'method': order.paymentMethod == 'credit_card'
                      ? _t.tr('common.creditCardFull')
                      : _t.tr('common.cash'),
                }),
                style: Theme.of(context).textTheme.bodyMedium,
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
                padding: const EdgeInsetsDirectional.only(bottom: DesignTokens.spacingSm),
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
                      '${i.quantity} x ${formatPrice(i.priceSnapshot)}',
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
                _t.tr('common.total'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Text(
                formatPrice(order.total),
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
  Timer? _etaTimer;
  bool _etaTimerScheduled = false;
  int? _displayedEta;
  bool _cancelling = false;

  static const _terminalStatuses = {'DELIVERED', 'CANCELLED', 'REJECTED'};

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

  void _startEtaTimer(int initialEta) {
    _etaTimer?.cancel();
    _displayedEta ??= initialEta;
    _etaTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_displayedEta != null && _displayedEta! > 0) {
          _displayedEta = _displayedEta! - 1;
        } else {
          _etaTimer?.cancel();
        }
      });
    });
  }

  void _stopEtaTimer() {
    _etaTimer?.cancel();
    _etaTimer = null;
  }

  Future<void> _cancelOrder(String orderId) async {
    final confirmed = await showConfirmDialog(
      context,
      title: _t.tr('ui.cancelOrder'),
      message: _t.tr('ui.cancelOrderConfirm'),
      confirmLabel: _t.tr('ui.cancelOrder'),
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await DeliverySupabase.client
          .from('orders')
          .update({'status': 'CANCELLED'})
          .eq('id', orderId);
      ref.invalidate(orderDetailProvider(orderId));
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('ui.orderCancelled'),
          variant: SnackBarVariant.info,
        );
      }
    } catch (e) {
      debugPrint('Cancel order error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('ui.cancelOrderError'),
          variant: SnackBarVariant.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _cancelling = false);
      }
    }
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _etaTimer?.cancel();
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
      appBar: AppBar(title: Text(_t.tr('customer.orderTrack.title'))),
      body: async.when(
        data: (o) {
          if (o == null) {
            return Center(child: Text(_t.tr('customer.orderTrack.notFound')));
          }
          // Stop timer on terminal status
          if (_terminalStatuses.contains(o.status)) {
            _stopEtaTimer();
          }
          final liveEta = etaAsync.value;
          final resolvedEta = liveEta ?? o.etaMinutes ?? 0;
          // Initialise and start countdown on first non-zero ETA
          if (resolvedEta > 0 && _etaTimer == null && !_etaTimerScheduled) {
            _etaTimerScheduled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _etaTimerScheduled = false;
              if (mounted) _startEtaTimer(resolvedEta);
            });
          }
          final etaMinutes = _displayedEta ?? resolvedEta;
          final liveCourier = courierStream.value;
          final isPickup = o.orderType == 'pickup';
          final showMap = !isPickup && (
              o.status == 'READY_FOR_PICKUP' ||
              o.status == 'OUT_FOR_DELIVERY' ||
              o.courierLocation != null ||
              liveCourier != null ||
              (o.restaurant?.lat != null && o.restaurant?.lng != null));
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
                      semanticsLabel: _t.tr('common.orderNumber', args: {'number': o.displayNumber}),
                    ),
                  ],
                ),
                const SizedBox(height: DesignTokens.spacingMd),
                _OrderProgressCircle(order: o),
                if (o.orderType == 'pickup' && o.status == 'READY_FOR_PICKUP')
                  Container(
                    margin: const EdgeInsetsDirectional.only(top: DesignTokens.spacingSm),
                    padding: const EdgeInsetsDirectional.all(DesignTokens.spacingMd),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.store,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _t.tr('customer.orderTrack.readyForPickup', args: {
                              'restaurant': o.restaurant?.name ?? '',
                            }),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (etaMinutes > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: DesignTokens.spacingSm),
                    child: Semantics(
                      liveRegion: true,
                      child: AnimatedSwitcher(
                        duration: DesignTokens.normalDuration,
                        child: InfoCard(
                          key: ValueKey('eta_$etaMinutes'),
                          icon: Icons.timer_outlined,
                          title: _t.tr('customer.orderTrack.estimatedArrival', args: {'minutes': '$etaMinutes'}),
                          subtitle: o.status == 'OUT_FOR_DELIVERY' ? _t.tr('customer.orderTrack.courierOnTheWay') : null,
                        ),
                      ),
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
                if (o.status == 'DELIVERED') ...[
                  const SizedBox(height: DesignTokens.spacingLg),
                  FilledButton.icon(
                    icon: const Icon(Icons.star_outline),
                    label: Text(_t.tr('customer.orderTrack.rateOrder')),
                    onPressed: () => context.push('/rate/${o.id}'),
                  ),
                ],
                if (o.status == 'CREATED' || o.status == 'CONFIRMED') ...[
                  const SizedBox(height: DesignTokens.spacingMd),
                  OutlinedButton.icon(
                    icon: _cancelling
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.cancel_outlined, color: Theme.of(context).colorScheme.error),
                    label: Text(
                      _t.tr('ui.cancelOrder'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                    onPressed: _cancelling ? null : () => _cancelOrder(o.id),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Theme.of(context).colorScheme.error),
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('customer.orderTrack.loadError'),
          onRetry: () => ref.invalidate(orderDetailProvider(widget.orderId)),
        ),
      ),
    );
  }

}

/// Circular filling progress indicator for order tracking.
class _OrderProgressCircle extends StatelessWidget {
  const _OrderProgressCircle({required this.order});

  final Order order;

  List<(String, String, IconData)> _steps() => [
    ('CREATED', _t.tr('customer.orderTrack.stepCreated'), Icons.receipt_long_outlined),
    ('CONFIRMED', _t.tr('customer.orderTrack.stepConfirmed'), Icons.check_circle_outline),
    ('PREPARING', _t.tr('customer.orderTrack.stepPreparing'), Icons.restaurant_outlined),
    ('READY_FOR_PICKUP', _t.tr('customer.orderTrack.stepReady'), Icons.done_all),
    ('OUT_FOR_DELIVERY', _t.tr('customer.orderTrack.stepOutForDelivery'), Icons.delivery_dining),
    ('DELIVERED', _t.tr('customer.orderTrack.stepDelivered'), Icons.home_outlined),
  ];

  static const _statusOrder = [
    'CREATED', 'CONFIRMED', 'PREPARING',
    'READY_FOR_PICKUP', 'OUT_FOR_DELIVERY', 'DELIVERED',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final steps = _steps();

    // Cancelled / Rejected
    if (order.status == 'REJECTED' || order.status == 'CANCELLED') {
      final label = order.status == 'REJECTED'
          ? _t.tr('customer.orderTrack.rejected')
          : _t.tr('customer.orderTrack.cancelled');
      return Card(
        color: scheme.errorContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DesignTokens.radiusMd)),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cancel_outlined, color: scheme.onErrorContainer, size: 28),
              const SizedBox(width: 12),
              Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentIdx = _statusOrder.indexOf(order.status);
    final progress = (currentIdx + 1) / steps.length;
    final currentStep = steps[currentIdx < 0 ? 0 : currentIdx];

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DesignTokens.radiusMd)),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(DesignTokens.spacingXl),
        child: Column(
          children: [
            // Big circle
            SizedBox(
              width: 160,
              height: 160,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Background track
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: 1.0,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      color: scheme.surfaceContainerHighest,
                    ),
                  ),
                  // Filled arc
                  SizedBox.expand(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: progress),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => CircularProgressIndicator(
                        value: value,
                        strokeWidth: 10,
                        strokeCap: StrokeCap.round,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  // Center icon + percentage
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        currentStep.$3,
                        size: 40,
                        color: scheme.primary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(progress * 100).round()}%',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: DesignTokens.spacingLg),
            // Current status label
            Semantics(
              liveRegion: true,
              child: Text(
                currentStep.$2,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: DesignTokens.spacingLg),
            // Step dots row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 24,
                      height: 2,
                      color: i <= currentIdx
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  _StepDot(
                    icon: steps[i].$3,
                    isDone: i <= currentIdx,
                    isCurrent: i == currentIdx,
                    label: steps[i].$2,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.icon,
    required this.isDone,
    required this.isCurrent,
    required this.label,
  });

  final IconData icon;
  final bool isDone;
  final bool isCurrent;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = isCurrent ? 40.0 : 32.0;
    return Semantics(
      label: '$label ${isDone ? _t.tr('customer.orderTrack.stepCompleted') : _t.tr('customer.orderTrack.stepPending')}',
      child: AnimatedContainer(
        duration: DesignTokens.normalDuration,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDone ? scheme.primary : scheme.surfaceContainerHighest,
          border: Border.all(
            color: isDone ? scheme.primary : scheme.outlineVariant,
            width: isCurrent ? 2.5 : 1.5,
          ),
        ),
        child: Icon(
          isDone ? Icons.check : icon,
          size: isCurrent ? 20 : 14,
          color: isDone ? scheme.onPrimary : scheme.outlineVariant,
        ),
      ),
    );
  }
}
