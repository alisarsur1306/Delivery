import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

/// All order statuses for filter dropdown — uses shared constant from models.
const _activeStatuses = orderStatusFlow;

final adminOrdersFilterProvider = StateProvider<String?>((ref) => null);
final adminOrderTypeFilterProvider = StateProvider<String?>((ref) => null);
final adminOrdersDateFromProvider = StateProvider<DateTime?>((ref) => null);
final adminOrdersDateToProvider = StateProvider<DateTime?>((ref) => null);
final adminOrdersRestaurantFilterProvider = StateProvider<String?>((ref) => null);
final adminOrdersPaymentFilterProvider = StateProvider<String?>((ref) => null);
final adminOrdersMinTotalProvider = StateProvider<double?>((ref) => null);
final adminOrdersMaxTotalProvider = StateProvider<double?>((ref) => null);

final adminRestaurantsListProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await DeliverySupabase.client.from('restaurants').select('id, name').order('name');
  return (res as List).cast<Map<String, dynamic>>();
});

final adminCouriersProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('profiles')
      .select('id, full_name, is_online, last_lat, last_lng')
      .eq('role', 'courier')
      .order('full_name');
  final list = (res as List).cast<Map<String, dynamic>>();
  // Sort: online couriers first
  list.sort((a, b) {
    final aOnline = a['is_online'] == true;
    final bOnline = b['is_online'] == true;
    if (aOnline != bOnline) return aOnline ? -1 : 1;
    return 0;
  });
  return list;
});

const _ordersPageSize = 50;

/// Calculates the great-circle distance in kilometres between two coordinates
/// using the Haversine formula.
double _haversineDistance(
  double lat1,
  double lng1,
  double lat2,
  double lng2,
) {
  const earthRadiusKm = 6371.0;
  final dLat = _toRad(lat2 - lat1);
  final dLng = _toRad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRad(lat1)) *
          math.cos(_toRad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

double _toRad(double deg) => deg * math.pi / 180.0;

/// Builds and executes an orders query with the given filters and page range.
Future<List<Order>> _fetchOrdersPage({
  required String? statusFilter,
  required String? typeFilter,
  required DateTime? dateFrom,
  required DateTime? dateTo,
  required String? restaurantId,
  required String? paymentMethod,
  required double? minTotal,
  required double? maxTotal,
  required int offset,
}) async {
  var query = DeliverySupabase.client
      .from('orders')
      .select('*, restaurants(id, name, lat, lng), order_items(*, menu_items(name))');
  if (statusFilter != null && statusFilter.isNotEmpty) {
    query = query.eq('status', statusFilter);
  }
  if (typeFilter != null && typeFilter.isNotEmpty) {
    query = query.eq('order_type', typeFilter);
  }
  if (dateFrom != null) {
    query = query.gte('created_at', dateFrom.toUtc().toIso8601String());
  }
  if (dateTo != null) {
    final end = DateTime(dateTo.year, dateTo.month, dateTo.day, 23, 59, 59);
    query = query.lte('created_at', end.toUtc().toIso8601String());
  }
  if (restaurantId != null && restaurantId.isNotEmpty) {
    query = query.eq('restaurant_id', restaurantId);
  }
  if (paymentMethod != null && paymentMethod.isNotEmpty) {
    query = query.eq('payment_method', paymentMethod);
  }
  if (minTotal != null) {
    query = query.gte('total', minTotal);
  }
  if (maxTotal != null) {
    query = query.lte('total', maxTotal);
  }
  final res = await query
      .order('created_at', ascending: false)
      .range(offset, offset + _ordersPageSize - 1);
  return (res as List)
      .map((e) => Order.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

final adminOrdersProvider = FutureProvider.autoDispose((ref) async {
  final statusFilter = ref.watch(adminOrdersFilterProvider);
  final typeFilter = ref.watch(adminOrderTypeFilterProvider);
  final dateFrom = ref.watch(adminOrdersDateFromProvider);
  final dateTo = ref.watch(adminOrdersDateToProvider);
  final restaurantId = ref.watch(adminOrdersRestaurantFilterProvider);
  final paymentMethod = ref.watch(adminOrdersPaymentFilterProvider);
  final minTotal = ref.watch(adminOrdersMinTotalProvider);
  final maxTotal = ref.watch(adminOrdersMaxTotalProvider);
  return _fetchOrdersPage(
    statusFilter: statusFilter,
    typeFilter: typeFilter,
    dateFrom: dateFrom,
    dateTo: dateTo,
    restaurantId: restaurantId,
    paymentMethod: paymentMethod,
    minTotal: minTotal,
    maxTotal: maxTotal,
    offset: 0,
  );
});

class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  StreamSubscription? _realtimeSub;
  final Set<String> _selectedOrderIds = {};

  Future<void> _bulkAssignCourier(
    BuildContext context,
    WidgetRef ref,
    List<String> orderIds,
    String courierId,
  ) async {
    try {
      for (final id in orderIds) {
        await DeliverySupabase.client
            .from('orders')
            .update({'courier_id': courierId})
            .eq('id', id);
      }
      setState(() => _selectedOrderIds.clear());
      ref.invalidate(adminOrdersProvider);
      if (context.mounted) {
        Navigator.pop(context);
        showCustomSnackBar(
          context,
          message: _t.tr('admin.courierAssigned'),
          variant: SnackBarVariant.success,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('admin.assignError'),
          variant: SnackBarVariant.error,
        );
      }
    }
  }

  void _showBulkAssignCourier(BuildContext context, WidgetRef ref) {
    final orderIds = _selectedOrderIds.toList();
    if (orderIds.isEmpty) {
      showCustomSnackBar(
        context,
        message: _t.tr('admin.noOrders'),
        variant: SnackBarVariant.info,
      );
      return;
    }
    final couriersAsync = ref.read(adminCouriersProvider);
    final couriers = couriersAsync.value ?? [];
    final list = couriers.cast<Map<String, dynamic>>();
    if (list.isEmpty) {
      showCustomSnackBar(
        context,
        message: _t.tr('admin.assignCourierPrompt'),
        variant: SnackBarVariant.info,
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView.builder(
        shrinkWrap: true,
        itemCount: list.length,
        itemBuilder: (_, i) {
          final c = list[i];
          final courierId = c['id'] as String?;
          final name =
              c['full_name'] as String? ?? courierId?.substring(0, 8) ?? '';
          final isOnline = c['is_online'] == true;
          return ListTile(
            leading: Icon(
              Icons.circle,
              size: 12,
              color: isOnline ? Colors.green : Colors.grey,
            ),
            title: Text(name),
            subtitle: Text(
              '${courierId?.substring(0, 8) ?? ''} · ${isOnline ? AdminStrings.online : AdminStrings.offline}',
            ),
            onTap: () async {
              if (courierId == null) return;
              final confirmed = await showConfirmDialog(
                ctx,
                title: AdminStrings.assignCourier,
                message: _t.tr('admin.assignCourierPrompt'),
                confirmLabel: AdminStrings.assignCourier,
              );
              if (confirmed && context.mounted) {
                _bulkAssignCourier(context, ref, orderIds, courierId);
              }
            },
          );
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .listen((_) {
          ref.invalidate(adminOrdersProvider);
        });
  }

  Future<void> _showOrdersFilterSheet(BuildContext context, WidgetRef ref) async {
    final restaurants = await ref.read(adminRestaurantsListProvider.future);
    if (!context.mounted) return;
    final dateFrom = ref.read(adminOrdersDateFromProvider);
    final dateTo = ref.read(adminOrdersDateToProvider);
    final minCtrl = TextEditingController(
      text: ref.read(adminOrdersMinTotalProvider)?.toString(),
    );
    final maxCtrl = TextEditingController(
      text: ref.read(adminOrdersMaxTotalProvider)?.toString(),
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_t.tr('admin.filterByStatus'), style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: dateFrom ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) {
                          ref.read(adminOrdersDateFromProvider.notifier).state = d;
                        }
                      },
                      child: Text(
                        dateFrom != null
                            ? '${dateFrom.day}/${dateFrom.month}/${dateFrom.year}'
                            : AdminStrings.fromDate,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: dateTo ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) {
                          ref.read(adminOrdersDateToProvider.notifier).state = d;
                        }
                      },
                      child: Text(
                        dateTo != null
                            ? '${dateTo.day}/${dateTo.month}/${dateTo.year}'
                            : AdminStrings.toDate,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: ref.read(adminOrdersRestaurantFilterProvider),
                decoration: InputDecoration(labelText: _t.tr('admin.restaurants')),
                items: [
                  DropdownMenuItem(value: null, child: Text(_t.tr('admin.all'))),
                  ...restaurants.map(
                    (r) => DropdownMenuItem(
                      value: r['id'] as String?,
                      child: Text(r['name'] as String? ?? ''),
                    ),
                  ),
                ],
                onChanged: (v) =>
                    ref.read(adminOrdersRestaurantFilterProvider.notifier).state = v,
              ),
              DropdownButtonFormField<String?>(
                initialValue: ref.read(adminOrdersPaymentFilterProvider),
                decoration: InputDecoration(labelText: AdminStrings.paymentMethod),
                items: [
                  DropdownMenuItem(value: null, child: Text(_t.tr('admin.all'))),
                  DropdownMenuItem(value: 'cash', child: Text(_t.tr('common.cash'))),
                  DropdownMenuItem(value: 'credit_card', child: Text(_t.tr('common.creditCard'))),
                ],
                onChanged: (v) =>
                    ref.read(adminOrdersPaymentFilterProvider.notifier).state = v,
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      decoration: InputDecoration(
                        labelText: '${AdminStrings.minTotal} ${_t.tr("common.shekel")}',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: maxCtrl,
                      decoration: InputDecoration(
                        labelText: '${AdminStrings.maxTotal} ${_t.tr("common.shekel")}',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      ref.read(adminOrdersDateFromProvider.notifier).state = null;
                      ref.read(adminOrdersDateToProvider.notifier).state = null;
                      ref.read(adminOrdersRestaurantFilterProvider.notifier).state = null;
                      ref.read(adminOrdersPaymentFilterProvider.notifier).state = null;
                      ref.read(adminOrdersMinTotalProvider.notifier).state = null;
                      ref.read(adminOrdersMaxTotalProvider.notifier).state = null;
                      Navigator.pop(ctx);
                    },
                    child: Text(AdminStrings.clearFilters),
                  ),
                  FilledButton(
                    onPressed: () {
                      final min = double.tryParse(minCtrl.text);
                      final max = double.tryParse(maxCtrl.text);
                      ref.read(adminOrdersMinTotalProvider.notifier).state = min;
                      ref.read(adminOrdersMaxTotalProvider.notifier).state = max;
                      Navigator.pop(ctx);
                    },
                    child: Text(_t.tr('common.save')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminOrdersProvider);
    final list = async.value ?? [];
    final statusFilter = ref.watch(adminOrdersFilterProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_t.tr('admin.allDeliveries')),
        actions: [
          if (list.isNotEmpty) ...[
            Semantics(
              label: _selectedOrderIds.length == list.length
                  ? AdminStrings.deselectAll
                  : AdminStrings.selectAll,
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
                      ? AdminStrings.deselectAll
                      : AdminStrings.selectAll,
                ),
              ),
            ),
            if (_selectedOrderIds.isNotEmpty)
              Semantics(
                label: _t.tr('admin.assignCourier'),
                child: FilledButton(
                  onPressed: () => _showBulkAssignCourier(context, ref),
                  child: Text('${_t.tr("admin.assignCourier")} (${_selectedOrderIds.length})'),
                ),
              ),
          ],
          DropdownButton<String?>(
            value: statusFilter,
            hint: Text(_t.tr('admin.status')),
            items: [
              DropdownMenuItem(value: null, child: Text(_t.tr('admin.all'))),
              ..._activeStatuses.map(
                (s) => DropdownMenuItem(
                  value: s,
                  child: Text(orderStatusLabel(s)),
                ),
              ),
            ],
            onChanged: (v) =>
                ref.read(adminOrdersFilterProvider.notifier).state = v,
          ),
          DropdownButton<String?>(
            value: ref.watch(adminOrderTypeFilterProvider),
            hint: Text(_t.tr('common.deliveryLabel')),
            items: [
              DropdownMenuItem(value: null, child: Text(_t.tr('admin.all'))),
              DropdownMenuItem(value: 'delivery', child: Text(_t.tr('common.deliveryLabel'))),
              DropdownMenuItem(value: 'pickup', child: Text(_t.tr('common.pickup'))),
            ],
            onChanged: (v) =>
                ref.read(adminOrderTypeFilterProvider.notifier).state = v,
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: _t.tr('admin.filterByStatus'),
            onPressed: () => _showOrdersFilterSheet(context, ref),
          ),
        ],
      ),
      body: async.when(
        data: (list) => list.isEmpty
            ? EmptyState(
                title: _t.tr('admin.noOrders'),
                subtitle: _t.tr('admin.ordersWillAppear'),
                icon: Icons.local_shipping,
              )
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  final isSelected = _selectedOrderIds.contains(o.id);
                  return ListTile(
                    leading: Semantics(
                      label: '${isSelected ? AdminStrings.deselectAll : AdminStrings.selectAll} ${o.displayNumber}',
                      excludeSemantics: true,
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
                    title: Text(
                      o.restaurant?.name ?? o.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${o.customerName ?? o.customerId.substring(0, 8)} · ${orderStatusLabel(o.status)} · ${formatPrice(o.total)} · ${o.orderType == 'pickup' ? _t.tr("common.pickup") : _t.tr("common.deliveryLabel")} · ${o.paymentMethod == 'credit_card' ? _t.tr("common.creditCard") : _t.tr("common.cash")}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatOrderAge(o.createdAt),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left
                              : Icons.chevron_right,
                        ),
                      ],
                    ),
                    onTap: () => _showOrderDetails(context, ref, o),
                  );
                },
              ),
        loading: () => ListView.builder(
          padding: const EdgeInsetsDirectional.all(16),
          itemCount: 6,
          itemBuilder: (context, i) => const OrderCardSkeleton(),
        ),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('admin.loadOrdersError'),
          onRetry: () => ref.invalidate(adminOrdersProvider),
        ),
      ),
    );
  }

  String _formatOrderAge(DateTime? createdAt) {
    if (createdAt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(createdAt.toLocal());
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} דק׳';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} שע׳';
    } else {
      final local = createdAt.toLocal();
      return '${local.day}/${local.month}';
    }
  }

  void _showOrderDetails(BuildContext context, WidgetRef ref, Order o) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        expand: false,
        builder: (context, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsetsDirectional.all(16),
          child: Consumer(
            builder: (context, ref, child) => _OrderDetailsSheet(
              order: o,
              ref: ref,
              onUpdated: () => ref.invalidate(adminOrdersProvider),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderDetailsSheet extends ConsumerWidget {
  final Order order;
  final WidgetRef ref;
  final VoidCallback onUpdated;

  const _OrderDetailsSheet({
    required this.order,
    required this.ref,
    required this.onUpdated,
  });

  Future<void> _updateOrder(
    BuildContext context,
    Map<String, dynamic> updates,
  ) async {
    try {
      await DeliverySupabase.client
          .from('orders')
          .update(updates)
          .eq('id', order.id);
      if (context.mounted) {
        onUpdated();
        Navigator.pop(context);
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('admin.assignError'),
          variant: SnackBarVariant.error,
        );
      }
    }
  }

  Future<void> _updateStatus(BuildContext context, String newStatus) async {
    if (!validNextStatuses(order.status).contains(newStatus)) {
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('admin.invalidStatusTransition'),
          variant: SnackBarVariant.error,
        );
      }
      return;
    }
    await _updateOrder(context, {'status': newStatus});
  }

  @override
  Widget build(BuildContext context, WidgetRef sheetRef) {
    final couriersAsync = sheetRef.watch(adminCouriersProvider);
    final couriers = couriersAsync.value ?? [];
    final courierList = couriers.cast<Map<String, dynamic>>();
    final matched = order.courierId != null
        ? courierList.where((c) => c['id'] == order.courierId).toList()
        : <Map<String, dynamic>>[];
    final currentCourierName = matched.isNotEmpty
        ? (matched.first['full_name'] as String? ??
              matched.first['id'].toString().substring(0, 8))
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          order.displayNumber,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(
          '${order.restaurant?.name ?? ''} · ${orderStatusLabel(order.status)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if ((order.customerName ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 4),
            child: Text(
              '${_t.tr("admin.users")}: ${order.customerName}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 4),
          child: Row(
            children: [
              Icon(order.orderType == 'pickup' ? Icons.store : Icons.delivery_dining, size: 16),
              const SizedBox(width: 4),
              Text(order.orderType == 'pickup' ? _t.tr('common.pickup') : _t.tr('common.deliveryLabel')),
              const SizedBox(width: 16),
              Icon(order.paymentMethod == 'credit_card' ? Icons.credit_card : Icons.money, size: 16),
              const SizedBox(width: 4),
              Text(order.paymentMethod == 'credit_card' ? _t.tr('common.creditCard') : _t.tr('common.cash')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _EditableSection(
          label: _t.tr('common.deliveryLabel'),
          value: order.deliveryAddress,
          onSave: (v) => _updateOrder(context, {'delivery_address': v}),
        ),
        _EditableSection(
          label: _t.tr('common.items'),
          value: order.deliveryNotes ?? '',
          onSave: (v) =>
              _updateOrder(context, {'delivery_notes': v.isEmpty ? null : v}),
        ),
        const SizedBox(height: 8),
        _CourierSection(
          order: order,
          currentCourierName: currentCourierName,
          couriers: couriers,
          onAssign: (courierId) =>
              _updateOrder(context, {'courier_id': courierId}),
          onRemove: () => _updateOrder(context, {'courier_id': null}),
          onUpdated: onUpdated,
        ),
        const SizedBox(height: 12),
        if (order.items != null)
          ...order.items!.map((i) {
            final mods = formatOrderItemModifiersForDisplay(i.modifiers);
            return Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 4),
              child: Text(
                '${i.quantity}x ${i.menuItem?.name ?? ''}${mods.isNotEmpty ? ' ($mods)' : ''} @ ${formatPrice(i.priceSnapshot)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          }),
        const Divider(),
        Text(
          '${_t.tr("common.total")}: ${formatPrice(order.total)}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        _StatusActions(order: order, onUpdateStatus: _updateStatus),
      ],
    );
  }
}

class _EditableSection extends StatefulWidget {
  final String label;
  final String value;
  final Future<void> Function(String) onSave;

  const _EditableSection({
    required this.label,
    required this.value,
    required this.onSave,
  });

  @override
  State<_EditableSection> createState() => _EditableSectionState();
}

class _EditableSectionState extends State<_EditableSection> {
  bool _editing = false;
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _EditableSection old) {
    super.didUpdateWidget(old);
    if (!_editing && old.value != widget.value) _ctrl.text = widget.value;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.label, style: Theme.of(context).textTheme.labelMedium),
            TextField(
              controller: _ctrl,
              decoration: const InputDecoration(isDense: true),
              maxLines: 2,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _editing = false;
                    _ctrl.text = widget.value;
                  }),
                  child: Text(_t.tr('common.cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    await widget.onSave(_ctrl.text.trim());
                    if (mounted) setState(() => _editing = false);
                  },
                  child: Text(_t.tr('common.save')),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${widget.label}: ${widget.value.isEmpty ? "—" : widget.value}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _editing = true),
            child: Text(AdminStrings.edit),
          ),
        ],
      ),
    );
  }
}

class _CourierSection extends StatelessWidget {
  final Order order;
  final String? currentCourierName;
  final List<dynamic> couriers;
  final void Function(String) onAssign;
  final VoidCallback onRemove;
  final VoidCallback onUpdated;

  const _CourierSection({
    required this.order,
    required this.currentCourierName,
    required this.couriers,
    required this.onAssign,
    required this.onRemove,
    required this.onUpdated,
  });

  void _showAssignCourier(BuildContext context) {
    final list = couriers.cast<Map<String, dynamic>>();
    if (list.isEmpty) {
      showCustomSnackBar(
        context,
        message: _t.tr('admin.assignCourierPrompt'),
        variant: SnackBarVariant.info,
      );
      return;
    }
    final restaurantLat = order.restaurant?.lat;
    final restaurantLng = order.restaurant?.lng;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView.builder(
        shrinkWrap: true,
        itemCount: list.length,
        itemBuilder: (_, i) {
          final c = list[i];
          final courierId = c['id'] as String?;
          final name =
              c['full_name'] as String? ?? courierId?.substring(0, 8) ?? '';
          final isOnline = c['is_online'] == true;
          final courierLat = (c['last_lat'] as num?)?.toDouble();
          final courierLng = (c['last_lng'] as num?)?.toDouble();
          String? distanceLabel;
          if (restaurantLat != null &&
              restaurantLng != null &&
              courierLat != null &&
              courierLng != null) {
            final km = _haversineDistance(
              courierLat,
              courierLng,
              restaurantLat,
              restaurantLng,
            );
            distanceLabel = _t.tr(
              'admin.courierDistance',
              args: {'distance': km.toStringAsFixed(1)},
            );
          }
          return ListTile(
            leading: Icon(
              Icons.circle,
              size: 12,
              color: isOnline ? Colors.green : Colors.grey,
            ),
            title: Text(name),
            subtitle: Text(
              '${courierId?.substring(0, 8) ?? ''} · ${isOnline ? AdminStrings.online : AdminStrings.offline}${distanceLabel != null ? ' · $distanceLabel' : ''}',
            ),
            onTap: () async {
              if (courierId == null) return;
              final confirmed = await showConfirmDialog(
                ctx,
                title: AdminStrings.assignCourier,
                message: _t.tr('admin.assignCourierPrompt'),
                confirmLabel: AdminStrings.assignCourier,
              );
              if (confirmed) {
                onAssign(courierId);
              }
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_t.tr("admin.assignCourier")}: ${currentCourierName ?? (order.courierId != null ? order.courierId!.substring(0, 8) : _t.tr("admin.noOrders"))}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          if (order.courierId != null)
            TextButton(
              onPressed: () async {
                final confirmed = await showConfirmDialog(
                  context,
                  title: AdminStrings.unassign,
                  message: AdminStrings.confirmUnassign,
                  confirmLabel: AdminStrings.unassign,
                  isDestructive: true,
                );
                if (confirmed) {
                  onRemove();
                }
              },
              child: Text(AdminStrings.unassign),
            ),
          TextButton(
            onPressed: () => _showAssignCourier(context),
            child: Text(AdminStrings.assignCourier),
          ),
        ],
      ),
    );
  }
}

const _destructiveStatuses = {'CANCELLED', 'REJECTED'};

class _StatusActions extends StatelessWidget {
  final Order order;
  final Future<void> Function(BuildContext, String) onUpdateStatus;

  const _StatusActions({required this.order, required this.onUpdateStatus});

  @override
  Widget build(BuildContext context) {
    final allowed = validNextStatuses(order.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (order.status == 'CREATED') ...[
              FilledButton.tonal(
                onPressed: () async {
                  final confirmed = await showConfirmDialog(
                    context,
                    title: _t.tr('admin.updateStatus'),
                    message: _t.tr('admin.updateStatusConfirm', args: {'status': orderStatusLabel('REJECTED')}),
                    confirmLabel: orderStatusLabel('REJECTED'),
                    isDestructive: true,
                  );
                  if (!confirmed || !context.mounted) return;
                  onUpdateStatus(context, 'REJECTED');
                },
                child: Text(orderStatusLabel('REJECTED')),
              ),
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'CONFIRMED'),
                child: Text(orderStatusLabel('CONFIRMED')),
              ),
            ],
            if (order.status == 'CONFIRMED')
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'PREPARING'),
                child: Text(orderStatusLabel('PREPARING')),
              ),
            if (order.status == 'PREPARING')
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'READY_FOR_PICKUP'),
                child: Text(orderStatusLabel('READY_FOR_PICKUP')),
              ),
            if (order.status == 'READY_FOR_PICKUP')
              FilledButton(
                onPressed: order.courierId != null
                    ? () => onUpdateStatus(context, 'OUT_FOR_DELIVERY')
                    : null,
                child: Text(orderStatusLabel('OUT_FOR_DELIVERY')),
              ),
            if (order.status == 'OUT_FOR_DELIVERY')
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'DELIVERED'),
                child: Text(orderStatusLabel('DELIVERED')),
              ),
          ],
        ),
        if (allowed.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: null,
            decoration: InputDecoration(labelText: _t.tr('admin.updateStatus')),
            items: allowed
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(orderStatusLabel(s)),
                  ),
                )
                .toList(),
            onChanged: (v) async {
              if (v == null || v == order.status) return;
              if (_destructiveStatuses.contains(v)) {
                final confirmed = await showConfirmDialog(
                  context,
                  title: _t.tr('admin.updateStatus'),
                  message: _t.tr('admin.updateStatusConfirm', args: {'status': orderStatusLabel(v)}),
                  confirmLabel: orderStatusLabel(v),
                  isDestructive: true,
                );
                if (!confirmed || !context.mounted) return;
              }
              if (context.mounted) onUpdateStatus(context, v);
            },
          ),
        ],
      ],
    );
  }
}
