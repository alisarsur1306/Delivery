import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

/// Whether the courier is currently online (from DB).
final courierOnlineProvider = FutureProvider.autoDispose<bool>((ref) async {
  final uid = currentUserId;
  if (uid == null) return false;
  final res = await DeliverySupabase.client
      .from('profiles')
      .select('is_online')
      .eq('id', uid)
      .maybeSingle();
  return (res?['is_online'] as bool?) ?? false;
});

/// Courier's last known position (lat, lng) from their profile row.
final courierPositionProvider =
    FutureProvider.autoDispose<({double? lat, double? lng})>((ref) async {
  final uid = currentUserId;
  if (uid == null) return (lat: null, lng: null);
  final res = await DeliverySupabase.client
      .from('profiles')
      .select('last_lat, last_lng')
      .eq('id', uid)
      .maybeSingle();
  if (res == null) return (lat: null, lng: null);
  final lat = (res['last_lat'] as num?)?.toDouble();
  final lng = (res['last_lng'] as num?)?.toDouble();
  return (lat: lat, lng: lng);
});

final availableOrdersProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('orders')
      .select('*, restaurants(id, name, address, lat, lng)')
      .eq('status', 'READY_FOR_PICKUP')
      .neq('order_type', 'pickup')
      .order('created_at');
  final list = (res as List)
      .map((e) => Order.fromJson(e as Map<String, dynamic>))
      .toList();
  return list
      .where((o) => o.courierId == null || o.courierId!.isEmpty)
      .toList();
});

/// Haversine distance in kilometres between two lat/lng points.
double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0; // Earth radius in km
  final dLat = _deg2rad(lat2 - lat1);
  final dLng = _deg2rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_deg2rad(lat1)) *
          math.cos(_deg2rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return r * c;
}

double _deg2rad(double deg) => deg * math.pi / 180;

/// Returns a formatted distance string ("X.X ק״מ") or null if positions
/// are unavailable.
String? _distanceLabel(
    double? courierLat, double? courierLng, double? restLat, double? restLng) {
  if (courierLat == null ||
      courierLng == null ||
      restLat == null ||
      restLng == null) {
    return null;
  }
  final km = _haversineKm(courierLat, courierLng, restLat, restLng);
  return '${km.toStringAsFixed(1)} ק״מ';
}

/// Returns elapsed minutes since [createdAt] (clamped to 0).
int _elapsedMinutes(DateTime? createdAt) {
  if (createdAt == null) return 0;
  final diff = DateTime.now().toUtc().difference(createdAt.toUtc());
  return diff.inMinutes.clamp(0, 9999);
}

class AvailableScreen extends ConsumerStatefulWidget {
  const AvailableScreen({super.key});

  @override
  ConsumerState<AvailableScreen> createState() => _AvailableScreenState();
}

class _AvailableScreenState extends ConsumerState<AvailableScreen> {
  StreamSubscription? _realtimeSub;
  Timer? _locationRefreshTimer;
  Timer? _clockTimer;
  final Set<String> _selectedOrderIds = {};
  bool _togglingOnline = false;

  Future<void> _toggleOnline(bool value) async {
    final uid = currentUserId;
    if (uid == null) return;
    setState(() => _togglingOnline = true);
    try {
      final updates = <String, dynamic>{'is_online': value};
      if (value) {
        try {
          final pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 10),
          );
          updates['last_lat'] = pos.latitude;
          updates['last_lng'] = pos.longitude;
          updates['last_location_at'] = DateTime.now().toUtc().toIso8601String();
        } catch (e) {
          debugPrint('courier go-online getCurrentPosition error: $e');
        }
      }
      await DeliverySupabase.client
          .from('profiles')
          .update(updates)
          .eq('id', uid);
      ref.invalidate(courierOnlineProvider);
      ref.invalidate(courierPositionProvider);
      if (value) {
        _locationRefreshTimer?.cancel();
        _locationRefreshTimer = Timer.periodic(
          const Duration(minutes: 2),
          (_) => _refreshProfileLocation(),
        );
      } else {
        _locationRefreshTimer?.cancel();
        _locationRefreshTimer = null;
      }
    } catch (e) {
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.loadError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingOnline = false);
      }
    }
  }

  Future<void> _refreshProfileLocation() async {
    final uid = currentUserId;
    if (uid == null || !mounted) return;
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 10),
      );
      await DeliverySupabase.client.from('profiles').update({
        'last_lat': pos.latitude,
        'last_lng': pos.longitude,
        'last_location_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      ref.invalidate(courierPositionProvider);
    } catch (e) {
      debugPrint('_refreshProfileLocation error: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .listen((_) {
          ref.invalidate(availableOrdersProvider);
        });
    // Tick every minute so elapsed-time labels stay current.
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _locationRefreshTimer?.cancel();
    _clockTimer?.cancel();
    _realtimeSub?.cancel();
    super.dispose();
  }

  bool _claiming = false;

  Future<void> _claimOrders(BuildContext context, List<String> orderIds) async {
    final uid = currentUserId;
    if (uid == null || orderIds.isEmpty) return;

    final confirmed = await showConfirmDialog(
      context,
      title: _t.tr('courier.claimDelivery'),
      message: _t.tr('courier.claimConfirm', args: {'count': '${orderIds.length}'}),
      confirmLabel: _t.tr('courier.take'),
    );
    if (!confirmed || !context.mounted) return;

    setState(() => _claiming = true);
    try {
      for (final id in orderIds) {
        await DeliverySupabase.client
            .from('orders')
            .update({'courier_id': uid, 'status': 'OUT_FOR_DELIVERY'})
            .eq('id', id);
      }
      setState(() {
        _selectedOrderIds.clear();
        _claiming = false;
      });
      ref.invalidate(availableOrdersProvider);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.claimedCount', args: {'count': '${orderIds.length}'}),
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 2),
        );
        context.push('/active');
      }
    } catch (e) {
      if (context.mounted) {
        setState(() => _claiming = false);
        showCustomSnackBar(
          context,
          message: _t.tr('courier.claimError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  /// Claim a single order via swipe — no confirm dialog. Shows undo SnackBar.
  Future<void> _claimOrderBySwipe(BuildContext context, String orderId) async {
    final uid = currentUserId;
    if (uid == null) return;

    setState(() => _claiming = true);
    try {
      await DeliverySupabase.client
          .from('orders')
          .update({'courier_id': uid, 'status': 'OUT_FOR_DELIVERY'})
          .eq('id', orderId);
      ref.invalidate(availableOrdersProvider);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t.tr('courier.orderClaimed')),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: _t.tr('courier.undoClaim'),
            onPressed: () async {
              // Undo: release courier and revert to READY_FOR_PICKUP.
              try {
                await DeliverySupabase.client
                    .from('orders')
                    .update({
                      'courier_id': null,
                      'status': 'READY_FOR_PICKUP',
                    })
                    .eq('id', orderId)
                    .eq('courier_id', uid);
                ref.invalidate(availableOrdersProvider);
              } catch (e) {
                debugPrint('undo claim error: $e');
              }
            },
          ),
        ),
      );
      context.push('/active');
    } catch (e) {
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.claimError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _claiming = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = ref.watch(courierOnlineProvider).value ?? false;
    final courierPos = ref.watch(courierPositionProvider).value;
    ref.listen(courierOnlineProvider, (_, next) {
      next.whenData((online) {
        if (online && _locationRefreshTimer == null) {
          _locationRefreshTimer = Timer.periodic(
            const Duration(minutes: 2),
            (_) => _refreshProfileLocation(),
          );
        } else if (!online) {
          _locationRefreshTimer?.cancel();
          _locationRefreshTimer = null;
        }
      });
    });
    final async = ref.watch(availableOrdersProvider);
    final list = async.value ?? [];
    final hasSelection = _selectedOrderIds.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(_t.tr('courier.availableDeliveries')),
        actions: [
          Semantics(
            label: isOnline ? _t.tr('courier.goOffline') : _t.tr('courier.goOnline'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isOnline ? _t.tr('courier.online') : _t.tr('courier.offline'),
                  style: TextStyle(
                    color: isOnline
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Switch(
                  value: isOnline,
                  onChanged: _togglingOnline ? null : _toggleOnline,
                ),
              ],
            ),
          ),
          if (isOnline && list.isNotEmpty)
            Semantics(
              label: _selectedOrderIds.length == list.length
                  ? _t.tr('courier.deselectAll')
                  : _t.tr('courier.selectAll'),
              child: TextButton(
                onPressed: () {
                  setState(() {
                    if (_selectedOrderIds.length == list.length) {
                      _selectedOrderIds.clear();
                    } else {
                      _selectedOrderIds.addAll(list.map((o) => o.id));
                    }
                  });
                },
                child: Text(
                  _selectedOrderIds.length == list.length
                      ? _t.tr('courier.deselectAll')
                      : _t.tr('courier.selectAll'),
                ),
              ),
            ),
          if (hasSelection)
            Semantics(
              label: _t.tr('courier.claimDelivery'),
              child: FilledButton(
                onPressed: _claiming ? null : () => _claimOrders(context, _selectedOrderIds.toList()),
                child: _claiming
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_t.tr('courier.takeSelected', args: {'count': '${_selectedOrderIds.length}'})),
              ),
            ),
        ],
      ),
      body: !isOnline
          ? EmptyState(
              title: _t.tr('courier.offline'),
              subtitle: _t.tr('courier.goOnline'),
              icon: Icons.wifi_off,
            )
          : async.when(
        data: (list) => list.isEmpty
            ? EmptyState(
                title: _t.tr('courier.noDeliveries'),
                subtitle: _t.tr('courier.waitForDeliveries'),
                icon: Icons.delivery_dining,
              )
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  final isSelected = _selectedOrderIds.contains(o.id);
                  final distLabel = _distanceLabel(
                    courierPos?.lat,
                    courierPos?.lng,
                    o.restaurant?.lat,
                    o.restaurant?.lng,
                  );
                  final elapsedMin = _elapsedMinutes(o.createdAt);
                  final isNarrow = MediaQuery.sizeOf(context).width < 400;
                  if (isNarrow) {
                    return Dismissible(
                      key: ValueKey('narrow_${o.id}'),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (_) async => !_claiming,
                      background: _SwipeClaimBackground(),
                      onDismissed: (_) => _claimOrderBySwipe(context, o.id),
                      child: Card(
                        margin: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 6),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedOrderIds.remove(o.id);
                              } else {
                                _selectedOrderIds.add(o.id);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsetsDirectional.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Semantics(
                                      label: isSelected
                                          ? _t.tr('courier.deselectDelivery')
                                          : _t.tr('courier.selectDelivery'),
                                      child: Checkbox(
                                        value: isSelected,
                                        onChanged: (_) {
                                          setState(() {
                                            if (isSelected) {
                                              _selectedOrderIds.remove(o.id);
                                            } else {
                                              _selectedOrderIds.add(o.id);
                                            }
                                          });
                                        },
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${o.displayNumber} · ${o.customerName ?? _t.tr('courier.customer')} · ${o.restaurant?.name ?? _t.tr('courier.order')}',
                                        style: Theme.of(context).textTheme.titleSmall,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    StatusChip(status: o.status),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${o.deliveryAddress} · ${formatPrice(o.total)}',
                                        style: Theme.of(context).textTheme.bodySmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      o.paymentMethod == 'credit_card' ? Icons.credit_card : Icons.money,
                                      size: 14,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      o.paymentMethod == 'credit_card' ? _t.tr('common.creditCard') : _t.tr('common.cash'),
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                    const Spacer(),
                                    _DistanceAndWaitChips(
                                      distLabel: distLabel,
                                      elapsedMin: elapsedMin,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Semantics(
                                        label: _t.tr('courier.claimDelivery'),
                                        child: FilledButton(
                                          onPressed: _claiming
                                              ? null
                                              : () => _claimOrders(context, [o.id]),
                                          child: Text(_t.tr('courier.take')),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return Dismissible(
                    key: ValueKey('wide_${o.id}'),
                    direction: DismissDirection.endToStart,
                    confirmDismiss: (_) async => !_claiming,
                    background: _SwipeClaimBackground(),
                    onDismissed: (_) => _claimOrderBySwipe(context, o.id),
                    child: ListTile(
                      leading: Semantics(
                        label: isSelected
                            ? _t.tr('courier.deselectDelivery')
                            : _t.tr('courier.selectDelivery'),
                        child: Checkbox(
                          value: isSelected,
                          onChanged: (_) {
                            setState(() {
                              if (isSelected) {
                                _selectedOrderIds.remove(o.id);
                              } else {
                                _selectedOrderIds.add(o.id);
                              }
                            });
                          },
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${o.displayNumber} · ${o.customerName ?? _t.tr('courier.customer')} · ${o.restaurant?.name ?? _t.tr('courier.order')}',
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusChip(status: o.status),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${o.deliveryAddress} · ${formatPrice(o.total)} · ${o.paymentMethod == 'credit_card' ? _t.tr('common.creditCard') : _t.tr('common.cash')}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          _DistanceAndWaitChips(
                            distLabel: distLabel,
                            elapsedMin: elapsedMin,
                          ),
                        ],
                      ),
                      trailing: Semantics(
                        label: _t.tr('courier.claimDelivery'),
                        child: FilledButton(
                          onPressed: _claiming
                              ? null
                              : () => _claimOrders(context, [o.id]),
                          child: Text(_t.tr('courier.take')),
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedOrderIds.remove(o.id);
                          } else {
                            _selectedOrderIds.add(o.id);
                          }
                        });
                      },
                    ),
                  );
                },
              ),
        loading: () => ListView.builder(
          padding: const EdgeInsetsDirectional.all(16),
          itemCount: 4,
          itemBuilder: (context, i) => const OrderCardSkeleton(),
        ),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('courier.loadError'),
          onRetry: () => ref.invalidate(availableOrdersProvider),
        ),
      ),
    );
  }
}

/// Green background revealed during endToStart swipe to claim an order.
class _SwipeClaimBackground extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.green.shade600,
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsetsDirectional.only(end: 24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _t.tr('courier.swipeToAccept'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.check_circle, color: Colors.white, size: 28),
        ],
      ),
    );
  }
}

/// Small row of chips showing distance to restaurant and wait time.
class _DistanceAndWaitChips extends StatelessWidget {
  const _DistanceAndWaitChips({
    required this.distLabel,
    required this.elapsedMin,
  });

  final String? distLabel;
  final int elapsedMin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Colour-code wait time: <5 min green, 5–15 amber, >15 red
    final waitColor = elapsedMin < 5
        ? Colors.green.shade700
        : elapsedMin < 15
            ? Colors.orange.shade700
            : scheme.error;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (distLabel != null)
          _InfoPill(
            icon: Icons.near_me,
            label: distLabel!,
            color: scheme.secondary,
          ),
        _InfoPill(
          icon: Icons.schedule,
          label: _t.tr('courier.waitingMinutes', args: {'minutes': '$elapsedMin'}),
          color: waitColor,
        ),
      ],
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
