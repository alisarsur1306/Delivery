import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final myOrdersProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return <Order>[];
  final res = await DeliverySupabase.client
      .from('orders')
      .select('*, restaurants(id, name)')
      .eq('customer_id', uid)
      .order('created_at', ascending: false);
  return (res as List)
      .map((e) => Order.fromJson(e as Map<String, dynamic>))
      .toList();
});

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final restName = order.restaurant?.name ?? 'הזמנה';
    return Container(
      margin: const EdgeInsets.only(bottom: DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius:
            BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius:
              BorderRadius.circular(DesignTokens.radiusSm),
          child: Padding(
            padding: const EdgeInsets.all(DesignTokens.spacingLg),
            child: Row(
              children: [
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
                            semanticsLabel: 'מספר הזמנה ${order.displayNumber}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          StatusChip(status: order.status),
                          const SizedBox(width: 8),
                          Text(
                            '${order.total.toStringAsFixed(0)} ₪',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left
                      : Icons.chevron_right,
                  color: scheme.onSurfaceVariant,
                  semanticLabel: 'לפרטי ההזמנה',
                ),
              ],
            ),
          ),
        ),
      ),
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
          ref.invalidate(myOrdersProvider);
        });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('ההזמנות שלי')),
      body: async.when(
        data: (list) => list.isEmpty
            ? const EmptyState(
                title: 'עדיין אין הזמנות',
                subtitle: 'בחר מסעדה והזמן כדי לראות כאן את ההזמנות שלך',
                icon: Icons.receipt_long,
              )
            : ListView.builder(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  DesignTokens.spacingLg,
                  DesignTokens.spacingSm,
                  DesignTokens.spacingLg,
                  80,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  return _OrderCard(
                    order: o,
                    onTap: () => context.push('/order/${o.id}'),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorRetryState(
          message: 'שגיאה בטעינת ההזמנות',
          onRetry: () => ref.invalidate(myOrdersProvider),
        ),
      ),
    );
  }
}
