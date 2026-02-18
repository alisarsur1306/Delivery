import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/cart_provider.dart';

final _t = globalTranslationService;

final myOrdersProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return <Order>[];
  final res = await DeliverySupabase.client
      .from('orders')
      .select('*, restaurants(id, name, image_url), order_items(*, menu_items(name))')
      .eq('customer_id', uid)
      .order('created_at', ascending: false);
  return (res as List)
      .map((e) => Order.fromJson(e as Map<String, dynamic>))
      .toList();
});

const _activeStatuses = {
  'CREATED',
  'CONFIRMED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'OUT_FOR_DELIVERY',
};

String _formatDate(DateTime? dt) {
  if (dt == null) return '';
  final local = dt.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap, this.onReorder});

  final Order order;
  final VoidCallback onTap;
  final VoidCallback? onReorder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final restName = order.restaurant?.name ?? _t.tr('customer.orders.order');
    final itemCount = order.items?.length ?? 0;
    final isPickup = order.orderType == 'pickup';
    final isCreditCard = order.paymentMethod == 'credit_card';

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Restaurant thumbnail
                _RestaurantThumb(imageUrl: order.restaurant?.imageUrl),
                const SizedBox(width: DesignTokens.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              restName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text(
                            order.displayNumber,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                            semanticsLabel: _t.tr('common.orderNumber', args: {'number': order.displayNumber}),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Date
                      if (order.createdAt != null)
                        Text(
                          _formatDate(order.createdAt),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      const SizedBox(height: 8),
                      // Status + total + item count
                      Row(
                        children: [
                          StatusChip(status: order.status),
                          const SizedBox(width: 8),
                          Text(
                            formatPrice(order.total),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                          if (itemCount > 0) ...[
                            const SizedBox(width: 8),
                            Text(
                              _t.tr('customer.orders.itemCount', args: {'count': '$itemCount'}),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Order type + payment badges
                      Row(
                        children: [
                          Icon(
                            isPickup ? Icons.store : Icons.delivery_dining,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isPickup ? _t.tr('common.pickup') : _t.tr('common.deliveryLabel'),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            isCreditCard ? Icons.credit_card : Icons.money,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isCreditCard ? _t.tr('common.creditCard') : _t.tr('common.cash'),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                      if (onReorder != null && order.status == 'DELIVERED') ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            icon: const Icon(Icons.replay, size: 16),
                            label: Text(_t.tr('customer.orders.reorder')),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: onReorder,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left
                      : Icons.chevron_right,
                  color: scheme.onSurfaceVariant,
                  semanticLabel: _t.tr('customer.orders.orderDetails'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RestaurantThumb extends StatelessWidget {
  const _RestaurantThumb({this.imageUrl});
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipOval(
      child: SizedBox(
        width: 44,
        height: 44,
        child: imageUrl != null && imageUrl!.isNotEmpty
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, _) => _placeholder(scheme),
              )
            : _placeholder(scheme),
      ),
    );
  }

  Widget _placeholder(ColorScheme scheme) => Container(
    color: scheme.surfaceContainerHighest,
    child: Icon(Icons.restaurant, size: 22, color: scheme.onSurfaceVariant),
  );
}

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription? _realtimeSub;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .listen((_) {
          ref.invalidate(myOrdersProvider);
        });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _realtimeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(myOrdersProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_t.tr('customer.orders.title')),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: _t.tr('customer.orders.all')),
            Tab(text: _t.tr('customer.orders.active')),
            Tab(text: _t.tr('customer.orders.history')),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myOrdersProvider);
          await ref.read(myOrdersProvider.future).catchError((_) => <Order>[]);
        },
        child: ordersAsync.when(
        data: (allOrders) {
          if (allOrders.isEmpty) {
            return EmptyState(
              title: _t.tr('customer.orders.noOrders'),
              subtitle: _t.tr('customer.orders.noOrdersHint'),
              icon: Icons.receipt_long,
              ctaLabel: _t.tr('customer.orders.goHome'),
              onCtaPressed: () => context.go('/'),
            );
          }
          final active = allOrders
              .where((o) => _activeStatuses.contains(o.status))
              .toList();
          final history = allOrders
              .where((o) => !_activeStatuses.contains(o.status))
              .toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildOrderList(context, allOrders),
              active.isEmpty
                  ? EmptyState(
                      title: _t.tr('customer.orders.noActive'),
                      subtitle: _t.tr('customer.orders.activeHint'),
                      icon: Icons.delivery_dining,
                    )
                  : _buildOrderList(context, active),
              history.isEmpty
                  ? EmptyState(
                      title: _t.tr('customer.orders.noHistory'),
                      subtitle: _t.tr('customer.orders.historyHint'),
                      icon: Icons.history,
                    )
                  : _buildOrderList(context, history),
            ],
          );
        },
        loading: () => ListView.builder(
          padding: const EdgeInsetsDirectional.fromSTEB(
            DesignTokens.spacingLg, DesignTokens.spacingSm, DesignTokens.spacingLg, 80,
          ),
          itemCount: 4,
          itemBuilder: (context, i) => const OrderCardSkeleton(),
        ),
        error: (e, _) => ErrorRetryState(
          message: _t.tr('customer.orders.loadError'),
          onRetry: () => ref.invalidate(myOrdersProvider),
        ),
      ),
      ),
    );
  }

  Widget _buildOrderList(BuildContext context, List<Order> orders) {
    return ListView.builder(
      padding: const EdgeInsetsDirectional.fromSTEB(
        DesignTokens.spacingLg,
        DesignTokens.spacingSm,
        DesignTokens.spacingLg,
        80,
      ),
      itemCount: orders.length,
      itemBuilder: (_, i) {
        final o = orders[i];
        return _OrderCard(
          order: o,
          onTap: () => context.push('/order/${o.id}'),
          onReorder: o.restaurantId.isNotEmpty && (o.items?.isNotEmpty ?? false)
              ? () => _reorder(context, o)
              : null,
        );
      },
    );
  }

  void _reorder(BuildContext context, Order order) {
    final cartNotifier = ref.read(cartProvider(order.restaurantId).notifier);
    final currentCart = ref.read(cartProvider(order.restaurantId));
    if (currentCart.isNotEmpty) {
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_t.tr('customer.orders.reorderTitle')),
          content: Text(_t.tr('customer.orders.reorderConfirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_t.tr('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_t.tr('common.confirm')),
            ),
          ],
        ),
      ).then((ok) {
        if (ok == true && context.mounted) _applyReorder(context, order, cartNotifier);
      });
    } else {
      _applyReorder(context, order, cartNotifier);
    }
  }

  void _applyReorder(
    BuildContext context,
    Order order,
    CartNotifier cartNotifier,
  ) {
    cartNotifier.clear();
    for (final item in order.items!) {
      final name = item.menuItem?.name ?? '';
      cartNotifier.addWithModifiers(
        item.menuItemId,
        name,
        item.priceSnapshot,
        item.modifiers != null && item.modifiers!.isNotEmpty
            ? OrderItemModifiers.fromJson(item.modifiers!).selected
            : null,
        item.quantity,
      );
    }
    if (!context.mounted) return;
    context.push('/restaurant/${order.restaurantId}');
  }
}
