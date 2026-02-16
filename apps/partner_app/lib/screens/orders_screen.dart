import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../thermal_printer_service.dart';

/// Consolidated restaurant data: id, name, prep_speed_minutes (single query).
final partnerRestaurantProvider = FutureProvider.autoDispose<
    ({String? id, String? name, int prepSpeedMinutes})>((
  ref,
) async {
  final uid = currentUserId;
  if (uid == null) return (id: null, name: null, prepSpeedMinutes: 30);
  final rest = await DeliverySupabase.client
      .from('restaurants')
      .select('id, name, prep_speed_minutes')
      .eq('partner_id', uid)
      .maybeSingle();
  if (rest == null) return (id: null, name: null, prepSpeedMinutes: 30);
  return (
    id: rest['id']?.toString(),
    name: rest['name']?.toString(),
    prepSpeedMinutes: rest['prep_speed_minutes'] as int? ?? 30,
  );
});

final partnerRestaurantIdProvider =
    FutureProvider.autoDispose<String?>((ref) async {
  final r = await ref.watch(partnerRestaurantProvider.future);
  return r.id;
});

final partnerRestaurantNameProvider =
    FutureProvider.autoDispose<String?>((ref) async {
  final r = await ref.watch(partnerRestaurantProvider.future);
  return r.name;
});

final partnerOrdersProvider = FutureProvider.autoDispose((ref) async {
  final restaurantId = await ref.watch(partnerRestaurantIdProvider.future);
  if (restaurantId == null) return <Order>[];
  final res = await DeliverySupabase.client
      .from('orders')
      .select('*, order_items(*, menu_items(name))')
      .eq('restaurant_id', restaurantId)
      .order('created_at', ascending: false);
  return (res as List)
      .map((e) => Order.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

/// Prep time options when partner approves: 5–35 min in 5-min increments.
const _prepTimeOptions = [5, 10, 15, 20, 25, 30, 35];

void _showApproveWithPrepTimeDialog(
  BuildContext context,
  WidgetRef ref,
  Order order,
) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      int selected = 15; // outer to StatefulBuilder so persists across rebuilds
      bool loading = false;
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: const Text('בחר זמן הכנה'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'כמה דקות זמן הכנה להזמנה?',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _prepTimeOptions.map((m) {
                    final isSelected = selected == m;
                    return Semantics(
                      label: 'זמן הכנה $m דקות',
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: FilterChip(
                          label: Text('$m דק׳'),
                          selected: isSelected,
                          onSelected: loading
                              ? null
                              : (_) => setState(() => selected = m),
                          showCheckmark: false,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: [
              Semantics(
                label: 'ביטול בחירת זמן הכנה',
                child: TextButton(
                  onPressed: loading ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('ביטול'),
                ),
              ),
              Semantics(
                label: 'אישור ההזמנה והתחלת הכנה',
                child: FilledButton(
                  onPressed: loading
                      ? null
                      : () async {
                          setState(() => loading = true);
                          try {
                            final restaurant =
                                await ref.read(partnerRestaurantProvider.future);
                            final prepSpeed =
                                restaurant.prepSpeedMinutes;
                            final deliveryMinutes =
                                (order.etaMinutes ?? 30) - prepSpeed;
                            final newEta = selected +
                                (deliveryMinutes > 0
                                    ? deliveryMinutes
                                    : 20);
                            await DeliverySupabase.client
                                .from('orders')
                                .update({
                                  'status': 'PREPARING',
                                  'prep_minutes': selected,
                                  'eta_minutes': newEta.clamp(5, 180),
                                })
                                .eq('id', order.id);
                            ref.invalidate(partnerOrdersProvider);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'ההזמנה אושרה וההכנה החלה – $selected דקות',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              setState(() => loading = false);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'שגיאה באישור ההזמנה: $e',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  child: loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('אישור והתחל הכנה'),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// KDS columns: New (CREATED, CONFIRMED), Preparing (PREPARING), Ready (READY_FOR_PICKUP+)
List<Order> _filterByColumn(List<Order> list, String column) {
  switch (column) {
    case 'new':
      return list
          .where((o) => o.status == 'CREATED' || o.status == 'CONFIRMED')
          .toList();
    case 'preparing':
      return list.where((o) => o.status == 'PREPARING').toList();
    case 'ready':
      return list
          .where(
            (o) =>
                o.status == 'READY_FOR_PICKUP' ||
                o.status == 'OUT_FOR_DELIVERY' ||
                o.status == 'DELIVERED',
          )
          .toList();
    default:
      return list;
  }
}

/// Responsive KDS: TabBar on phone, 3-column Row on tablet/desktop.
class _KdsResponsiveBody extends ConsumerWidget {
  const _KdsResponsiveBody({required this.list});
  final List<Order> list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isPhone(context)) {
      return DefaultTabController(
        length: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabBar(
              tabs: const [
                Tab(text: 'חדשות'),
                Tab(text: 'בהכנה'),
                Tab(text: 'מוכן'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _kdsColumn(
                    context,
                    ref,
                    'חדשות',
                    _filterByColumn(list, 'new'),
                    Theme.of(context).colorScheme.primaryContainer,
                  ),
                  _kdsColumn(
                    context,
                    ref,
                    'בהכנה',
                    _filterByColumn(list, 'preparing'),
                    Theme.of(context).colorScheme.tertiaryContainer,
                  ),
                  _kdsColumn(
                    context,
                    ref,
                    'מוכן',
                    _filterByColumn(list, 'ready'),
                    Theme.of(context).colorScheme.secondaryContainer,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _kdsColumn(
            context,
            ref,
            'חדשות',
            _filterByColumn(list, 'new'),
            Theme.of(context).colorScheme.primaryContainer,
          ),
        ),
        Expanded(
          child: _kdsColumn(
            context,
            ref,
            'בהכנה',
            _filterByColumn(list, 'preparing'),
            Theme.of(context).colorScheme.tertiaryContainer,
          ),
        ),
        Expanded(
          child: _kdsColumn(
            context,
            ref,
            'מוכן',
            _filterByColumn(list, 'ready'),
            Theme.of(context).colorScheme.secondaryContainer,
          ),
        ),
      ],
    );
  }

  Widget _kdsColumn(
    BuildContext context,
    WidgetRef ref,
    String title,
    List<Order> orders,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
          color: color.withValues(alpha: 0.3),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: orders.length,
            itemBuilder: (_, i) {
              final o = orders[i];
              return Card(
                margin: const EdgeInsetsDirectional.fromSTEB(8, 4, 8, 4),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            o.displayNumber,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const Spacer(),
                          StatusChip(status: o.status),
                        ],
                      ),
                      if ((o.customerName ?? '').isNotEmpty)
                        Text(
                          o.customerName!,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      Text(
                        o.deliveryAddress,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (o.items != null)
                        ...o.items!.map((i) {
                          final mods = formatOrderItemModifiersForDisplay(
                            i.modifiers,
                          );
                          return Text(
                            '${i.quantity}x ${i.menuItem?.name ?? ''}${mods.isNotEmpty ? ' ($mods)' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          );
                        }),
                      const SizedBox(height: 6),
                      _kdsActionButtons(context, ref, o),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _kdsActionButtons(BuildContext context, WidgetRef ref, Order o) {
    final restaurantName =
        ref.watch(partnerRestaurantNameProvider).value ??
        PartnerSettingsStrings.restaurant;
    return Wrap(
      spacing: 4,
      children: [
        Semantics(
          label: 'הדפסת קבלה',
          child: IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'הדפסת קבלה',
            onPressed: () async {
              final ok = await ThermalPrinterService.printOrderReceipt(
                o,
                restaurantName,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? PartnerSettingsStrings.printed
                          : PartnerSettingsStrings.printFailed,
                    ),
                  ),
                );
              }
            },
          ),
        ),
        if (o.status == 'CREATED') ...[
          FilledButton.tonal(
            onPressed: () => _showApproveWithPrepTimeDialog(context, ref, o),
            child: const Text('אישור'),
          ),
          OutlinedButton(
            onPressed: () async {
              await DeliverySupabase.client
                  .from('orders')
                  .update({'status': 'REJECTED'})
                  .eq('id', o.id);
              ref.invalidate(partnerOrdersProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('ההזמנה נדחתה')),
                );
              }
            },
            child: const Text('דחייה'),
          ),
        ],
        if (o.status == 'CONFIRMED')
          FilledButton.tonal(
            onPressed: () async {
              await DeliverySupabase.client
                  .from('orders')
                  .update({'status': 'PREPARING'})
                  .eq('id', o.id);
              ref.invalidate(partnerOrdersProvider);
            },
            child: const Text('התחל הכנה'),
          ),
        if (o.status == 'PREPARING')
          FilledButton.tonal(
            onPressed: () async {
              await DeliverySupabase.client
                  .from('orders')
                  .update({'status': 'READY_FOR_PICKUP'})
                  .eq('id', o.id);
              ref.invalidate(partnerOrdersProvider);
            },
            child: const Text('מוכן'),
          ),
      ],
    );
  }
}

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  StreamSubscription? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .listen((_) {
          ref.invalidate(partnerOrdersProvider);
        });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(partnerOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('הזמנות (KDS)')),
      body: async.when(
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              title: 'אין הזמנות',
              subtitle: 'ההזמנות יופיעו כאן כשהן יגיעו',
              icon: Icons.receipt_long,
              ctaLabel: 'עבור לעורך תפריט',
              onCtaPressed: () => context.push('/menu'),
            );
          }
          return _KdsResponsiveBody(list: list);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת ההזמנות',
          onRetry: () => ref.invalidate(partnerOrdersProvider),
        ),
      ),
    );
  }
}
