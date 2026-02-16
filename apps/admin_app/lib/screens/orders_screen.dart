import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

const _activeStatuses = [
  'CREATED',
  'CONFIRMED',
  'REJECTED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
];

final adminOrdersFilterProvider = StateProvider<String?>((ref) => null);

final adminCouriersProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('profiles')
      .select('id, full_name')
      .eq('role', 'courier')
      .order('full_name');
  return (res as List).cast<Map<String, dynamic>>();
});

final adminOrdersProvider = FutureProvider.autoDispose((ref) async {
  final statusFilter = ref.watch(adminOrdersFilterProvider);
  final base = DeliverySupabase.client
      .from('orders')
      .select('*, restaurants(id, name), order_items(*, menu_items(name))');
  final query = (statusFilter != null && statusFilter.isNotEmpty)
      ? base.eq('status', statusFilter)
      : base;
  final res = await query.order('created_at', ascending: false);
  return (res as List)
      .map((e) => Order.fromJson(Map<String, dynamic>.from(e)))
      .toList();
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('הוקצו ${orderIds.length} הזמנות לשליח')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('שגיאה: $e')),
        );
      }
    }
  }

  void _showBulkAssignCourier(BuildContext context, WidgetRef ref) {
    final orderIds = _selectedOrderIds.toList();
    if (orderIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('אין הזמנות נבחרות')),
      );
      return;
    }
    final couriersAsync = ref.read(adminCouriersProvider);
    final couriers = couriersAsync.value ?? [];
    final list = couriers.cast<Map<String, dynamic>>();
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('אין שליחים במערכת')),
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
          return ListTile(
            title: Text(name),
            subtitle: Text(courierId?.substring(0, 8) ?? ''),
            onTap: () {
              if (courierId != null) {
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
        title: const Text('כל המשלוחים'),
        actions: [
          if (list.isNotEmpty) ...[
            Semantics(
              label: _selectedOrderIds.length == list.length
                  ? 'בטל בחירת הכל'
                  : 'בחר הכל',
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
                  _selectedOrderIds.length == list.length ? 'בטל הכל' : 'בחר הכל',
                ),
              ),
            ),
            if (_selectedOrderIds.isNotEmpty)
              Semantics(
                label: 'הקצה שליח להזמנות הנבחרות',
                child: FilledButton(
                  onPressed: () => _showBulkAssignCourier(context, ref),
                  child: Text('הקצה שליח (${_selectedOrderIds.length})'),
                ),
              ),
          ],
          DropdownButton<String?>(
            value: statusFilter,
            hint: const Text('סטטוס'),
            items: [
              const DropdownMenuItem(value: null, child: Text('הכל')),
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
        ],
      ),
      body: async.when(
        data: (list) => list.isEmpty
            ? const EmptyState(
                title: 'אין הזמנות',
                subtitle: 'הזמנות יופיעו כאן',
                icon: Icons.local_shipping,
              )
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  final isSelected = _selectedOrderIds.contains(o.id);
                  return ListTile(
                    leading: Semantics(
                      label: isSelected
                          ? 'בטל בחירת הזמנה'
                          : 'בחר הזמנה',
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
                      '${o.customerName ?? o.customerId.substring(0, 8)} · ${orderStatusLabel(o.status)} · ${o.total} ₪ · ${o.deliveryAddress}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left
                          : Icons.chevron_right,
                    ),
                    onTap: () => _showOrderDetails(context, ref, o),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת ההזמנות',
          onRetry: () => ref.invalidate(adminOrdersProvider),
        ),
      ),
    );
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
          padding: const EdgeInsets.all(16),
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('שגיאה: $e')));
      }
    }
  }

  Future<void> _updateStatus(BuildContext context, String newStatus) =>
      _updateOrder(context, {'status': newStatus});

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
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'לקוח: ${order.customerName}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        const SizedBox(height: 12),
        _EditableSection(
          label: 'כתובת',
          value: order.deliveryAddress,
          onSave: (v) => _updateOrder(context, {'delivery_address': v}),
        ),
        _EditableSection(
          label: 'הערות',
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
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${i.quantity}x ${i.menuItem?.name ?? ''}${mods.isNotEmpty ? ' ($mods)' : ''} @ ${i.priceSnapshot.toStringAsFixed(0)} ₪',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          }),
        const Divider(),
        Text(
          'סה"כ: ${order.total} ₪',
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
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.label, style: Theme.of(context).textTheme.labelMedium),
            TextField(
              controller: _ctrl,
              decoration: const InputDecoration(isDense: true),
              maxLines: widget.label == 'הערות' ? 2 : 1,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _editing = false;
                    _ctrl.text = widget.value;
                  }),
                  child: const Text('ביטול'),
                ),
                FilledButton(
                  onPressed: () async {
                    await widget.onSave(_ctrl.text.trim());
                    if (mounted) setState(() => _editing = false);
                  },
                  child: const Text('שמור'),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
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
            child: const Text('ערוך'),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('אין שליחים במערכת')));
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
          return ListTile(
            title: Text(name),
            subtitle: Text(courierId?.substring(0, 8) ?? ''),
            onTap: () {
              if (courierId != null) onAssign(courierId);
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'שליח: ${currentCourierName ?? (order.courierId != null ? order.courierId!.substring(0, 8) : 'לא הוקצה')}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          if (order.courierId != null)
            TextButton(onPressed: onRemove, child: const Text('הסר')),
          TextButton(
            onPressed: () => _showAssignCourier(context),
            child: Text(order.courierId != null ? 'שנה שליח' : 'הקצה שליח'),
          ),
        ],
      ),
    );
  }
}

class _StatusActions extends StatelessWidget {
  final Order order;
  final Future<void> Function(BuildContext, String) onUpdateStatus;

  const _StatusActions({required this.order, required this.onUpdateStatus});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (order.status == 'CREATED') ...[
              FilledButton.tonal(
                onPressed: () => onUpdateStatus(context, 'REJECTED'),
                child: const Text('דחייה'),
              ),
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'CONFIRMED'),
                child: const Text('אישור'),
              ),
            ],
            if (order.status == 'CONFIRMED')
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'PREPARING'),
                child: const Text('בהכנה'),
              ),
            if (order.status == 'PREPARING')
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'READY_FOR_PICKUP'),
                child: const Text('מוכן לאיסוף'),
              ),
            if (order.status == 'READY_FOR_PICKUP')
              FilledButton(
                onPressed: order.courierId != null
                    ? () => onUpdateStatus(context, 'OUT_FOR_DELIVERY')
                    : null,
                child: const Text('בדרך ללקוח'),
              ),
            if (order.status == 'OUT_FOR_DELIVERY')
              FilledButton(
                onPressed: () => onUpdateStatus(context, 'DELIVERED'),
                child: const Text('הושלמה'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: null,
          decoration: const InputDecoration(labelText: 'שנה סטטוס ל...'),
          items: orderStatusFlow
              .map(
                (s) => DropdownMenuItem(
                  value: s,
                  child: Text(orderStatusLabel(s)),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null && v != order.status) onUpdateStatus(context, v);
          },
        ),
      ],
    );
  }
}
