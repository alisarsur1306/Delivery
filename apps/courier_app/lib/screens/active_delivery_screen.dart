import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:fl_location/fl_location.dart';
import 'package:geolocator/geolocator.dart' hide LocationPermission;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../courier_location_service.dart';

final _t = globalTranslationService;

/// SharedPreferences key that stores a JSON list of pending status updates.
/// Each entry: {"order_id": "...", "status": "...", "ts": "ISO-8601 timestamp"}
const _kPendingUpdatesKey = 'courier_pending_status_updates';

final myActiveOrdersProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return <Order>[];
  final res = await DeliverySupabase.client
      .from('orders')
      .select(
        '*, restaurants(id, name, address, lat, lng), order_items(*, menu_items(name))',
      )
      .eq('courier_id', uid)
      .inFilter('status', ['OUT_FOR_DELIVERY', 'READY_FOR_PICKUP', 'CANCELLED'])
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
  Timer? _queueCheckTimer;
  Timer? _retryTimer;
  bool _showQueueWarning = false;
  bool _hasPendingUpdates = false;

  @override
  void initState() {
    super.initState();
    _queueCheckTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final over = pendingLocationQueueLength > pendingLocationWarningThreshold;
      if (mounted && _showQueueWarning != over) {
        setState(() => _showQueueWarning = over);
      }
    });
    // Retry any pending offline status updates on init and every 30 s.
    _retrySavedUpdates();
    _retryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _retrySavedUpdates();
    });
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
    _queueCheckTimer?.cancel();
    _retryTimer?.cancel();
    _realtimeSub?.cancel();
    stopCourierLocationTracking();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Offline queue helpers (Task 4.4)
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> _loadPendingUpdates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPendingUpdatesKey);
    if (raw == null) return [];
    try {
      final decoded = json.decode(raw) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('_loadPendingUpdates decode error: $e');
      return [];
    }
  }

  Future<void> _savePendingUpdate(String orderId, String status) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await _loadPendingUpdates();
    // Remove any existing entry for the same order (keep only latest).
    existing.removeWhere((e) => e['order_id'] == orderId);
    existing.add({
      'order_id': orderId,
      'status': status,
      'ts': DateTime.now().toUtc().toIso8601String(),
    });
    await prefs.setString(_kPendingUpdatesKey, json.encode(existing));
    if (mounted) setState(() => _hasPendingUpdates = true);
  }

  Future<void> _removePendingUpdate(String orderId) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await _loadPendingUpdates();
    existing.removeWhere((e) => e['order_id'] == orderId);
    await prefs.setString(_kPendingUpdatesKey, json.encode(existing));
    if (mounted) {
      setState(() => _hasPendingUpdates = existing.isNotEmpty);
    }
  }

  Future<void> _retrySavedUpdates() async {
    final pending = await _loadPendingUpdates();
    if (pending.isEmpty) {
      if (mounted) setState(() => _hasPendingUpdates = false);
      return;
    }
    if (mounted) setState(() => _hasPendingUpdates = true);
    for (final entry in List<Map<String, dynamic>>.from(pending)) {
      final orderId = entry['order_id'] as String?;
      final status = entry['status'] as String?;
      if (orderId == null || status == null) continue;
      try {
        await DeliverySupabase.client
            .from('orders')
            .update({'status': status})
            .eq('id', orderId);
        await _removePendingUpdate(orderId);
        if (mounted) ref.invalidate(myActiveOrdersProvider);
      } catch (e) {
        debugPrint('_retrySavedUpdates retry failed for $orderId: $e');
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Status update (Task 4.4: save to queue on failure)
  // ---------------------------------------------------------------------------

  Future<void> _updateStatus(Order o, String newStatus) async {
    setState(() => _updatingOrderId = o.id);
    try {
      await DeliverySupabase.client
          .from('orders')
          .update({'status': newStatus})
          .eq('id', o.id);
      if (mounted) ref.invalidate(myActiveOrdersProvider);
    } catch (e) {
      debugPrint('Order status update failed (will queue): $e');
      await _savePendingUpdate(o.id, newStatus);
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.statusSavedOffline'),
          variant: SnackBarVariant.info,
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingOrderId = null);
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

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
              context,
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
      appBar: AppBar(title: Text(_t.tr('courier.activeDelivery'))),
      body: Column(
        children: [
          // Location queue warning
          if (_showQueueWarning)
            Material(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber,
                        color: Theme.of(context).colorScheme.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _t.tr('courier.locationQueueWarning'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Offline pending-update banner (Task 4.4)
          if (_hasPendingUpdates)
            Material(
              color: Colors.amber.shade700,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _t.tr('courier.pendingUpdateBanner'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: async.when(
              data: (orders) {
                if (orders.isEmpty) {
                  return EmptyState(
                    title: _t.tr('courier.noDeliveries'),
                    subtitle: _t.tr('courier.take'),
                    icon: Icons.local_shipping,
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsetsDirectional.all(16),
                  itemCount: orders.length,
                  itemBuilder: (_, i) {
                    final o = orders[i];
                    return _OrderCard(
                      order: o,
                      updatingOrderId: _updatingOrderId,
                      onNavigate: _launchNavigation,
                      onUpdateStatus: _updateStatus,
                      onFailedDelivery: _showFailedDeliveryDialog,
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => ErrorRetryState(
                message: _t.tr('courier.loadError'),
                onRetry: () => ref.invalidate(myActiveOrdersProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchNavigation(String address) async {
    final encoded = Uri.encodeComponent(address);
    final wazeUri = Uri.parse('https://waze.com/ul?q=$encoded&navigate=yes');
    if (!await launchUrl(wazeUri, mode: LaunchMode.externalApplication)) {
      final mapsUri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$encoded');
      await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _startTrackingIfNeeded(
    BuildContext context,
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
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t.tr('courier.locationPermission')),
        content: Text(
          _t.tr('courier.locationPermissionRequiredForTracking'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t.tr('common.close')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Geolocator.openAppSettings();
            },
            child: Text(_t.tr('courier.openSettings')),
          ),
        ],
      ),
    );
  }

  Future<void> _showFailedDeliveryDialog(
      BuildContext context, Order o, String reason) async {
    final notesCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t.tr('courier.deliveryFailed')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$reason. ${_t.tr('courier.deliveryFailedReason')}'),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              decoration: InputDecoration(
                labelText: _t.tr('courier.customerNotes'),
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t.tr('admin.updateStatus')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final note = notesCtrl.text.trim();
    final suffix = note.isEmpty ? reason : '$reason — $note';
    final newNotes = (o.deliveryNotes == null || o.deliveryNotes!.isEmpty)
        ? suffix
        : '${o.deliveryNotes}\n$suffix';
    try {
      await DeliverySupabase.client
          .from('orders')
          .update({
            'status': 'CANCELLED',
            'delivery_notes': newNotes,
          })
          .eq('id', o.id);
      ref.invalidate(myActiveOrdersProvider);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.deliveryError'),
          variant: SnackBarVariant.info,
        );
      }
    } catch (e) {
      debugPrint('Failed delivery update error: $e');
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.deliveryError'),
          variant: SnackBarVariant.error,
        );
      }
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

// ---------------------------------------------------------------------------
// Order card widget (Tasks 4.3 & 4.6)
// ---------------------------------------------------------------------------

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.updatingOrderId,
    required this.onNavigate,
    required this.onUpdateStatus,
    required this.onFailedDelivery,
  });

  final Order order;
  final String? updatingOrderId;
  final Future<void> Function(String address) onNavigate;
  final Future<void> Function(Order o, String newStatus) onUpdateStatus;
  final Future<void> Function(BuildContext ctx, Order o, String reason)
      onFailedDelivery;

  bool get _isCash => order.paymentMethod != 'credit_card';

  @override
  Widget build(BuildContext context) {
    final o = order;
    final isUpdating = updatingOrderId == o.id;

    return Card(
      margin: const EdgeInsetsDirectional.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Task 4.6: Cash payment prominent banner
          if (_isCash)
            Container(
              color: Colors.amber.shade700,
              padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.payments, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _t.tr('courier.cashCollectAmount',
                          args: {'amount': _formatAmount(o.total)}),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header row: restaurant name + order number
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
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                      semanticsLabel: _t.tr('common.orderNumber',
                          args: {'number': o.displayNumber}),
                    ),
                  ],
                ),
                if ((o.customerName ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    _t.tr('courier.customerLabel',
                        args: {'name': o.customerName!}),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
                const SizedBox(height: 8),
                StatusChip(status: o.status),
                if (o.status != 'CANCELLED') ...[
                  const SizedBox(height: 12),
                  _DeliveryProgressIndicator(status: o.status),
                ],
                // Payment method row (only for credit_card; cash is already the banner)
                if (!_isCash) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.credit_card,
                        size: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _t.tr('common.creditCard'),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                // Delivery address row
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _t.tr('courier.deliveryTo',
                            args: {'address': o.deliveryAddress}),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                // Task 4.3: Context-sensitive navigation buttons (56 dp tall)
                const SizedBox(height: 12),
                if (o.status == 'READY_FOR_PICKUP' &&
                    o.restaurant?.address != null)
                  _NavButton(
                    label: _t.tr('courier.navigateToRestaurantBtn'),
                    icon: Icons.storefront,
                    onPressed: () => onNavigate(o.restaurant!.address!),
                    semanticsLabel: _t.tr('courier.navigateToRestaurant'),
                  ),
                if (o.status == 'OUT_FOR_DELIVERY')
                  _NavButton(
                    label: _t.tr('courier.navigateToCustomerBtn'),
                    icon: Icons.navigation,
                    onPressed: () => onNavigate(o.deliveryAddress),
                    semanticsLabel: _t.tr('courier.navigateToCustomer'),
                  ),
                // Order items
                if (o.items != null && o.items!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _t.tr('courier.orderDetails'),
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
                if (o.deliveryNotes != null &&
                    o.deliveryNotes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  InfoCard(
                    icon: Icons.note_outlined,
                    title: _t.tr('courier.customerNotes'),
                    subtitle: o.deliveryNotes!,
                  ),
                ],
                if (o.etaMinutes != null) ...[
                  const SizedBox(height: 8),
                  InfoCard(
                    icon: Icons.timer,
                    title: _t.tr('courier.estimatedArrival'),
                    subtitle: _t.tr('courier.etaMinutes',
                        args: {'minutes': '${o.etaMinutes}'}),
                  ),
                ],
                const SizedBox(height: 16),
                // Cancelled state
                if (o.status == 'CANCELLED')
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(12),
                      child: Row(
                        children: [
                          Icon(Icons.cancel,
                              color: Theme.of(context).colorScheme.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _t.tr('courier.orderCancelled'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Task 4.3: Prominent status action buttons (56 dp min height)
                if (o.status == 'READY_FOR_PICKUP')
                  _StatusActionButton(
                    label: _t.tr('courier.pickedUpOnTheWay'),
                    updating: isUpdating,
                    onPressed: () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: _t.tr('courier.pickedUp'),
                        message: _t.tr('courier.pickupConfirm',
                            args: {'number': o.displayNumber}),
                        confirmLabel: _t.tr('courier.pickedUp'),
                      );
                      if (confirmed) {
                        onUpdateStatus(o, 'OUT_FOR_DELIVERY');
                      }
                    },
                  ),
                if (o.status == 'OUT_FOR_DELIVERY') ...[
                  _StatusActionButton(
                    label: _t.tr('courier.delivered'),
                    updating: isUpdating,
                    onPressed: () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: _t.tr('courier.deliveryCompleted'),
                        message: _t.tr('courier.deliverConfirm',
                            args: {'number': o.displayNumber}),
                        confirmLabel: _t.tr('courier.markDelivered'),
                      );
                      if (confirmed) {
                        onUpdateStatus(o, 'DELIVERED');
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _t.tr('courier.deliveryFailed'),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => onFailedDelivery(
                            context,
                            o,
                            _t.tr('courier.reasonCustomerNotHome')),
                        child: Text(_t.tr('courier.reasonCustomerNotHome')),
                      ),
                      OutlinedButton(
                        onPressed: () => onFailedDelivery(
                            context,
                            o,
                            _t.tr('courier.reasonAddressInaccessible')),
                        child:
                            Text(_t.tr('courier.reasonAddressInaccessible')),
                      ),
                      OutlinedButton(
                        onPressed: () => onFailedDelivery(
                            context,
                            o,
                            _t.tr('courier.reasonCustomerRefused')),
                        child: Text(_t.tr('courier.reasonCustomerRefused')),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatAmount(num amount) {
    final n = amount.toDouble();
    return n == n.roundToDouble()
        ? n.toStringAsFixed(0)
        : n.toStringAsFixed(2);
  }
}

/// Enlarged navigation button — at least 56 dp tall, FilledButton.icon style.
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.semanticsLabel,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor:
                Theme.of(context).colorScheme.secondaryContainer,
            foregroundColor:
                Theme.of(context).colorScheme.onSecondaryContainer,
          ),
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label, style: const TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}

/// Visual stage indicator: מסעדה → איסוף → בדרך → מסירה
class _DeliveryProgressIndicator extends StatelessWidget {
  const _DeliveryProgressIndicator({required this.status});

  final String status;

  int get _currentIndex {
    switch (status.toUpperCase()) {
      case 'READY_FOR_PICKUP':
        return 0;
      case 'OUT_FOR_DELIVERY':
        return 2;
      case 'DELIVERED':
        return 3;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labels = [
      _t.tr('courier.progressAtRestaurant'),
      _t.tr('courier.progressPickup'),
      _t.tr('courier.progressOnTheWay'),
      _t.tr('courier.progressDelivered'),
    ];
    final current = _currentIndex;
    return Semantics(
      label: '${_t.tr('courier.locationTracking')}: ${labels[current]}',
      child: Row(
        children: List.generate(7, (i) {
          if (i.isOdd) {
            return Expanded(
              child: Container(
                height: 2,
                margin:
                    const EdgeInsetsDirectional.only(start: 4, end: 4),
                color: i ~/ 2 < current
                    ? scheme.primary
                    : scheme.surfaceContainerHighest,
              ),
            );
          }
          final stepIndex = i ~/ 2;
          final done = stepIndex <= current;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                labels[stepIndex],
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: done ? scheme.primary : scheme.onSurfaceVariant,
                      fontWeight: stepIndex == current
                          ? FontWeight.w600
                          : null,
                    ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// Enlarged status action button — minimum 56 dp tall, full width.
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
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          onPressed: updating ? null : onPressed,
          child: updating ? _loadingIndicator : Text(label),
        ),
      ),
    );
  }
}
