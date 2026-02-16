import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final availableOrdersProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('orders')
      .select('*, restaurants(id, name, address)')
      .eq('status', 'READY_FOR_PICKUP')
      .order('created_at');
  final list = (res as List)
      .map((e) => Order.fromJson(e as Map<String, dynamic>))
      .toList();
  return list
      .where((o) => o.courierId == null || o.courierId!.isEmpty)
      .toList();
});

class AvailableScreen extends ConsumerStatefulWidget {
  const AvailableScreen({super.key});

  @override
  ConsumerState<AvailableScreen> createState() => _AvailableScreenState();
}

class _AvailableScreenState extends ConsumerState<AvailableScreen> {
  StreamSubscription? _realtimeSub;
  final Set<String> _selectedOrderIds = {};

  @override
  void initState() {
    super.initState();
    _realtimeSub = DeliverySupabase.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .listen((_) {
          ref.invalidate(availableOrdersProvider);
        });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _claimOrders(BuildContext context, List<String> orderIds) async {
    final uid = currentUserId;
    if (uid == null || orderIds.isEmpty) return;
    for (final id in orderIds) {
      await DeliverySupabase.client
          .from('orders')
          .update({'courier_id': uid, 'status': 'OUT_FOR_DELIVERY'})
          .eq('id', id);
    }
    setState(() => _selectedOrderIds.clear());
    ref.invalidate(availableOrdersProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('נטלתי ${orderIds.length} משלוחים')),
      );
      context.push('/active');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(availableOrdersProvider);
    final list = async.value ?? [];
    final hasSelection = _selectedOrderIds.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('משלוחים פנויים'),
        actions: [
          if (list.isNotEmpty)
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
          if (hasSelection)
            Semantics(
              label: 'אקח את הנבחרים',
              child: FilledButton(
                onPressed: () => _claimOrders(context, _selectedOrderIds.toList()),
                child: Text('אקח (${_selectedOrderIds.length})'),
              ),
            ),
        ],
      ),
      body: async.when(
        data: (list) => list.isEmpty
            ? const EmptyState(
                title: 'אין משלוחים פנויים',
                subtitle: 'משלוחים חדשים יופיעו כאן כשהם יהיו מוכנים',
                icon: Icons.delivery_dining,
              )
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  final isSelected = _selectedOrderIds.contains(o.id);
                  final isNarrow = MediaQuery.sizeOf(context).width < 400;
                  if (isNarrow) {
                    return Card(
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
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Semantics(
                                    label: isSelected
                                        ? 'בטל בחירת משלוח'
                                        : 'בחר משלוח',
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
                                      '${o.displayNumber} · ${o.customerName ?? 'לקוח'} · ${o.restaurant?.name ?? 'הזמנה'}',
                                      style: Theme.of(context).textTheme.titleSmall,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${o.deliveryAddress} · ${o.total} ₪',
                                style: Theme.of(context).textTheme.bodySmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Semantics(
                                      label: 'לקיחת משלוח בודד',
                                      child: FilledButton(
                                        onPressed: () =>
                                            _claimOrders(context, [o.id]),
                                        child: const Text('אקח'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  return ListTile(
                    leading: Semantics(
                      label: isSelected
                          ? 'בטל בחירת משלוח'
                          : 'בחר משלוח',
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
                      '${o.displayNumber} · ${o.customerName ?? 'לקוח'} · ${o.restaurant?.name ?? 'הזמנה'}',
                    ),
                    subtitle: Text(
                      '${o.deliveryAddress} · ${o.total} ₪',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Semantics(
                      label: 'לקיחת משלוח בודד',
                      child: FilledButton(
                        onPressed: () => _claimOrders(context, [o.id]),
                        child: const Text('אקח'),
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
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת המשלוחים הפנויים',
          onRetry: () => ref.invalidate(availableOrdersProvider),
        ),
      ),
    );
  }
}
