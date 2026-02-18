import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../thermal_printer_service.dart';

final _t = globalTranslationService;

const _keyAutoPrint = 'partner_auto_print';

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

/// Returns the translated snackbar message for a [PrintFailure].
String _printFailureMessage(PrintFailureType type) {
  switch (type) {
    case PrintFailureType.connectionRefused:
      return _t.tr('partner.printErrorConnection');
    case PrintFailureType.timeout:
      return _t.tr('partner.printErrorTimeout');
    case PrintFailureType.paperOut:
      return _t.tr('partner.printErrorPaper');
    case PrintFailureType.unknown:
      return _t.tr('partner.printErrorUnknown');
  }
}

/// Triggers [ThermalPrinterService.printOrderReceipt] and shows a specific
/// error SnackBar when the print fails.  Returns true on success.
Future<bool> _doPrint(
  BuildContext context,
  Order order,
  String restaurantName,
) async {
  final result = await ThermalPrinterService.printOrderReceipt(
    order,
    restaurantName,
  );
  if (!context.mounted) return false;
  switch (result) {
    case PrintSuccess():
      showCustomSnackBar(
        context,
        message: PartnerSettingsStrings.printed,
        variant: SnackBarVariant.success,
      );
      return true;
    case PrintFailure(:final type):
      showCustomSnackBar(
        context,
        message: _printFailureMessage(type),
        variant: SnackBarVariant.error,
      );
      return false;
  }
}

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
            title: Text(_t.tr('partner.choosePrepTime')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _t.tr('partner.howManyMinutes'),
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _prepTimeOptions.map((m) {
                    final isSelected = selected == m;
                    return Semantics(
                      label: _t.tr('partner.prepTimeLabel', args: {'minutes': '$m'}),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: FilterChip(
                          label: Text(_t.tr('partner.prepTimeLabel', args: {'minutes': '$m'})),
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
                label: _t.tr('partner.cancelPrepTime'),
                child: TextButton(
                  onPressed: loading ? null : () => Navigator.of(ctx).pop(),
                  child: Text(_t.tr('common.cancel')),
                ),
              ),
              Semantics(
                label: _t.tr('partner.approveAndStart'),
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
                                  'status': 'CONFIRMED',
                                  'prep_minutes': selected,
                                  'eta_minutes': newEta.clamp(5, 180),
                                })
                                .eq('id', order.id);
                            ref.invalidate(partnerOrdersProvider);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (context.mounted) {
                              showCustomSnackBar(
                                context,
                                message: _t.tr('partner.orderApproved', args: {'minutes': '$selected'}),
                                variant: SnackBarVariant.success,
                              );
                            }
                            // Task 2.5: auto-print when order is confirmed.
                            final prefs = await SharedPreferences.getInstance();
                            final autoPrint = prefs.getBool(_keyAutoPrint) ?? false;
                            if (autoPrint && context.mounted) {
                              final restaurantName =
                                  restaurant.name ?? PartnerSettingsStrings.restaurant;
                              await _doPrint(context, order, restaurantName);
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              setState(() => loading = false);
                            }
                            if (context.mounted) {
                              showCustomSnackBar(
                                context,
                                message: _t.tr('partner.approveError', args: {'error': '$e'}),
                                variant: SnackBarVariant.error,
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
                      : Text(_t.tr('partner.approveAndStartBtn')),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// KDS columns: New (CREATED, CONFIRMED), Preparing (PREPARING), Ready (READY_FOR_PICKUP+), Done/Cancelled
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
    case 'cancelled':
      return list
          .where((o) => o.status == 'CANCELLED' || o.status == 'REJECTED')
          .toList();
    default:
      return list;
  }
}

/// Returns a tab label with a count badge appended, e.g. "חדשות (3)"
String _tabLabel(String base, int count) {
  if (count == 0) return base;
  return '$base ($count)';
}

/// Elapsed-time indicator for an order card. Updates every 30 seconds.
class _ElapsedTimeChip extends StatefulWidget {
  const _ElapsedTimeChip({required this.createdAt});
  final DateTime? createdAt;

  @override
  State<_ElapsedTimeChip> createState() => _ElapsedTimeChipState();
}

class _ElapsedTimeChipState extends State<_ElapsedTimeChip> {
  late Timer _timer;
  late Duration _elapsed;

  @override
  void initState() {
    super.initState();
    _elapsed = _computeElapsed();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _elapsed = _computeElapsed());
      }
    });
  }

  Duration _computeElapsed() {
    if (widget.createdAt == null) return Duration.zero;
    final now = DateTime.now();
    final diff = now.difference(widget.createdAt!);
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _elapsed.inMinutes;
    final Color color;
    if (minutes < 5) {
      color = Colors.green;
    } else if (minutes < 10) {
      color = Colors.amber.shade700;
    } else {
      color = Theme.of(context).colorScheme.error;
    }
    return Text(
      '$minutes ${_t.tr('partner.minutesAbbr')}',
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.bold),
    );
  }
}

/// Responsive KDS: TabBar on phone, 3-column Row on tablet/desktop.
class _KdsResponsiveBody extends ConsumerWidget {
  const _KdsResponsiveBody({required this.list});
  final List<Order> list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final newOrders = _filterByColumn(list, 'new');
    final preparingOrders = _filterByColumn(list, 'preparing');
    final readyOrders = _filterByColumn(list, 'ready');
    final cancelledOrders = _filterByColumn(list, 'cancelled');

    if (isPhone(context)) {
      return DefaultTabController(
        length: 4,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: _tabLabel(_t.tr('partner.kdsNew'), newOrders.length)),
                Tab(text: _tabLabel(_t.tr('partner.kdsPreparing'), preparingOrders.length)),
                Tab(text: _tabLabel(_t.tr('partner.kdsReady'), readyOrders.length)),
                Tab(text: _tabLabel(_t.tr('partner.kdsCancelled'), cancelledOrders.length)),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _kdsColumn(
                    context,
                    ref,
                    _t.tr('partner.kdsNew'),
                    newOrders,
                    Theme.of(context).colorScheme.primaryContainer,
                  ),
                  _kdsColumn(
                    context,
                    ref,
                    _t.tr('partner.kdsPreparing'),
                    preparingOrders,
                    Theme.of(context).colorScheme.tertiaryContainer,
                  ),
                  _kdsColumn(
                    context,
                    ref,
                    _t.tr('partner.kdsReady'),
                    readyOrders,
                    Theme.of(context).colorScheme.secondaryContainer,
                  ),
                  _kdsColumn(
                    context,
                    ref,
                    _t.tr('partner.kdsCancelled'),
                    cancelledOrders,
                    Theme.of(context).colorScheme.errorContainer,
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
            _tabLabel(_t.tr('partner.kdsNew'), newOrders.length),
            newOrders,
            Theme.of(context).colorScheme.primaryContainer,
          ),
        ),
        Expanded(
          child: _kdsColumn(
            context,
            ref,
            _tabLabel(_t.tr('partner.kdsPreparing'), preparingOrders.length),
            preparingOrders,
            Theme.of(context).colorScheme.tertiaryContainer,
          ),
        ),
        Expanded(
          child: _kdsColumn(
            context,
            ref,
            _tabLabel(_t.tr('partner.kdsReady'), readyOrders.length),
            readyOrders,
            Theme.of(context).colorScheme.secondaryContainer,
          ),
        ),
        Expanded(
          child: _kdsColumn(
            context,
            ref,
            _tabLabel(_t.tr('partner.kdsCancelled'), cancelledOrders.length),
            cancelledOrders,
            Theme.of(context).colorScheme.errorContainer,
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
              // Task 2.6: wrap CREATED orders in a Dismissible for swipe-to-confirm.
              final card = _buildOrderCard(context, ref, o);
              if (o.status == 'CREATED') {
                return _SwipeToConfirmCard(
                  key: ValueKey('swipe_${o.id}'),
                  order: o,
                  ref: ref,
                  child: card,
                );
              }
              return card;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildOrderCard(BuildContext context, WidgetRef ref, Order o) {
    return Card(
      margin: const EdgeInsetsDirectional.fromSTEB(8, 4, 8, 4),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(8),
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
                const SizedBox(width: 6),
                // Task 3.2: elapsed-time indicator
                _ElapsedTimeChip(createdAt: o.createdAt),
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
            Row(
              children: [
                Icon(
                  o.orderType == 'pickup' ? Icons.store : Icons.delivery_dining,
                  size: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  o.orderType == 'pickup' ? _t.tr('partner.pickup') : _t.tr('partner.delivery'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
                Icon(
                  o.paymentMethod == 'credit_card' ? Icons.credit_card : Icons.money,
                  size: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  o.paymentMethod == 'credit_card' ? _t.tr('partner.creditCard') : _t.tr('partner.cash'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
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
  }

  Widget _kdsActionButtons(BuildContext context, WidgetRef ref, Order o) {
    final restaurantName =
        ref.watch(partnerRestaurantNameProvider).value ??
        PartnerSettingsStrings.restaurant;
    return Wrap(
      spacing: 4,
      children: [
        Semantics(
          label: _t.tr('partner.printReceipt'),
          child: IconButton(
            icon: const Icon(Icons.print),
            tooltip: _t.tr('partner.printReceipt'),
            onPressed: () => _doPrint(context, o, restaurantName),
          ),
        ),
        if (o.status == 'CREATED') ...[
          FilledButton.tonal(
            onPressed: () => _showApproveWithPrepTimeDialog(context, ref, o),
            child: Text(_t.tr('partner.approve')),
          ),
          OutlinedButton(
            onPressed: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: _t.tr('partner.rejectOrder'),
                message: _t.tr('partner.rejectOrderConfirm', args: {'number': o.displayNumber}),
                confirmLabel: _t.tr('partner.rejectOrder'),
                isDestructive: true,
              );
              if (!confirmed) return;
              await DeliverySupabase.client
                  .from('orders')
                  .update({'status': 'REJECTED'})
                  .eq('id', o.id);
              ref.invalidate(partnerOrdersProvider);
              if (context.mounted) {
                showCustomSnackBar(
                  context,
                  message: _t.tr('partner.orderRejected'),
                  variant: SnackBarVariant.info,
                );
              }
            },
            child: Text(_t.tr('partner.rejectOrder')),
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
            child: Text(_t.tr('partner.startPreparing')),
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
            child: Text(o.orderType == 'pickup' ? _t.tr('partner.readyForPickup') : _t.tr('partner.kdsReady')),
          ),
        if (o.status == 'READY_FOR_PICKUP' && o.orderType == 'pickup')
          FilledButton.tonal(
            onPressed: () async {
              await DeliverySupabase.client
                  .from('orders')
                  .update({'status': 'DELIVERED'})
                  .eq('id', o.id);
              ref.invalidate(partnerOrdersProvider);
              if (context.mounted) {
                showCustomSnackBar(
                  context,
                  message: _t.tr('partner.customerPickedUp'),
                  variant: SnackBarVariant.success,
                );
              }
            },
            child: Text(_t.tr('partner.customerPickedUpBtn')),
          ),
      ],
    );
  }
}

/// Task 2.6: Wraps a CREATED-status order card with a [Dismissible] that
/// confirms the order (CREATED → CONFIRMED) and shows an undo SnackBar.
class _SwipeToConfirmCard extends ConsumerWidget {
  const _SwipeToConfirmCard({
    super.key,
    required this.order,
    required this.ref,
    required this.child,
  });

  final Order order;
  final WidgetRef ref;
  final Widget child;

  Future<void> _confirmOrder(BuildContext context) async {
    try {
      await DeliverySupabase.client
          .from('orders')
          .update({'status': 'CONFIRMED'})
          .eq('id', order.id);
      ref.invalidate(partnerOrdersProvider);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t.tr('partner.orderConfirmed')),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: _t.tr('partner.undoConfirm'),
            onPressed: () async {
              await DeliverySupabase.client
                  .from('orders')
                  .update({'status': 'CREATED'})
                  .eq('id', order.id);
              ref.invalidate(partnerOrdersProvider);
            },
          ),
        ),
      );

      // Task 2.5: auto-print when order is confirmed via swipe.
      final prefs = await SharedPreferences.getInstance();
      final autoPrint = prefs.getBool(_keyAutoPrint) ?? false;
      if (autoPrint && context.mounted) {
        final restaurantName =
            ref.read(partnerRestaurantNameProvider).value ??
            PartnerSettingsStrings.restaurant;
        await _doPrint(context, order, restaurantName);
      }
    } catch (e) {
      debugPrint('_SwipeToConfirmCard _confirmOrder error: $e');
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('partner.approveError', args: {'error': '$e'}),
          variant: SnackBarVariant.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dismissible(
      key: ValueKey('dismissible_${order.id}'),
      // endToStart = swipe from end (left in RTL, right in LTR) to start (right in RTL)
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await _confirmOrder(context);
        // Return false so the widget itself stays in the list — the provider
        // refresh drives the UI update, avoiding a double-removal glitch.
        return false;
      },
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 24),
        decoration: BoxDecoration(
          color: Colors.green.shade600,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white, size: 24),
            const SizedBox(width: 8),
            Text(
              _t.tr('partner.swipeToConfirm'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
      child: child,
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
  // Track the set of known CREATED order IDs to detect truly new orders.
  Set<String> _knownCreatedOrderIds = {};
  bool _initialized = false;
  // Controls the new-order banner visibility.
  bool _showNewOrderBanner = false;

  @override
  void initState() {
    super.initState();
    _startRealtimeSubscription();
  }

  Future<void> _startRealtimeSubscription() async {
    // Task 3.3: filter realtime subscription by restaurant_id.
    final restaurantId = await ref.read(partnerRestaurantIdProvider.future);
    if (restaurantId == null) return;
    if (!mounted) return;

    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('restaurant_id', restaurantId)
        .listen((_) {
          ref.invalidate(partnerOrdersProvider);
          ref.read(partnerOrdersProvider.future).then((list) {
            if (!mounted) return;
            // Task 3.4: detect specifically CREATED-status new orders.
            final currentCreatedIds = list
                .where((o) => o.status == 'CREATED')
                .map((o) => o.id)
                .toSet();

            if (_initialized) {
              final newIds = currentCreatedIds.difference(_knownCreatedOrderIds);
              if (newIds.isNotEmpty) {
                // Task 3.4: haptic + banner for genuinely new CREATED orders.
                HapticFeedback.heavyImpact();
                SystemSound.play(SystemSoundType.alert);
                if (mounted) {
                  setState(() => _showNewOrderBanner = true);
                }
              }
            }

            _knownCreatedOrderIds = currentCreatedIds;
            _initialized = true;
          });
        });
  }

  void _dismissNewOrderBanner() {
    setState(() => _showNewOrderBanner = false);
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
      appBar: AppBar(title: Text(_t.tr('partner.ordersKds'))),
      // Task 3.4: MaterialBanner for new orders.
      body: Column(
        children: [
          if (_showNewOrderBanner)
            MaterialBanner(
              content: Text(_t.tr('partner.newOrderAlert')),
              leading: const Icon(Icons.notifications_active),
              actions: [
                TextButton(
                  onPressed: _dismissNewOrderBanner,
                  child: Text(_t.tr('common.dismiss')),
                ),
              ],
            ),
          Expanded(
            child: async.when(
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    title: _t.tr('partner.noOrders'),
                    subtitle: _t.tr('partner.ordersWillAppear'),
                    icon: Icons.receipt_long,
                    ctaLabel: _t.tr('partner.goToMenuEditor'),
                    onCtaPressed: () => context.push('/menu'),
                  );
                }
                return _KdsResponsiveBody(list: list);
              },
              loading: () => ListView.builder(
                padding: const EdgeInsetsDirectional.all(16),
                itemCount: 4,
                itemBuilder: (context, i) => const OrderCardSkeleton(),
              ),
              error: (error, stackTrace) => ErrorRetryState(
                message: _t.tr('partner.loadOrdersError'),
                onRetry: () => ref.invalidate(partnerOrdersProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
