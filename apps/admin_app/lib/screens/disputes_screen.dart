import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final disputesFilterProvider = StateProvider<({String status, String? type})>(
  (ref) => (status: 'open', type: null),
);

final disputesListProvider = FutureProvider.autoDispose((ref) async {
  final filter = ref.watch(disputesFilterProvider);
  var query = DeliverySupabase.client
      .from('disputes')
      .select('*')
      .eq('status', filter.status);
  if (filter.type != null && filter.type!.isNotEmpty) {
    query = query.eq('type', filter.type!);
  }
  final res = await query.order('created_at', ascending: false);
  return (res as List)
      .map((e) => Dispute.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

class DisputesScreen extends ConsumerStatefulWidget {
  const DisputesScreen({super.key});

  @override
  ConsumerState<DisputesScreen> createState() => _DisputesScreenState();
}

class _DisputesScreenState extends ConsumerState<DisputesScreen> {
  StreamSubscription? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _realtimeSub = DeliverySupabase.client
        .from('disputes')
        .stream(primaryKey: ['id'])
        .listen((_) {
          ref.invalidate(disputesListProvider);
        });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(disputesListProvider);
    final filter = ref.watch(disputesFilterProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('תלונות'),
        actions: [
          DropdownButton<String>(
            value: filter.status,
            items: const [
              DropdownMenuItem(value: 'open', child: Text('פתוח')),
              DropdownMenuItem(value: 'resolved', child: Text('טופל')),
            ],
            onChanged: (v) {
              if (v != null) {
                final s = ref.read(disputesFilterProvider);
                ref.read(disputesFilterProvider.notifier).state = (
                  status: v,
                  type: s.type,
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'סינון לפי סוג',
                border: OutlineInputBorder(),
              ),
              onChanged: (t) {
                final s = ref.read(disputesFilterProvider);
                ref.read(disputesFilterProvider.notifier).state = (
                  status: s.status,
                  type: t.isEmpty ? null : t,
                );
              },
            ),
          ),
          Expanded(
            child: async.when(
              data: (list) => list.isEmpty
                  ? const EmptyState(
                      title: 'אין תלונות',
                      subtitle: 'תלונות יופיעו כאן',
                      icon: Icons.gavel,
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final d = list[i];
                        return ListTile(
                          title: Text(
                            'Order ${d.orderId.substring(0, 8)}... · ${d.raisedBy}',
                          ),
                          subtitle: Text(d.description ?? d.type ?? ''),
                          trailing: d.status == 'open'
                              ? Semantics(
                                  label: 'טפל בתלונה',
                                  child: TextButton(
                                    onPressed: () =>
                                        _resolve(context, ref, d.id),
                                    child: const Text('טפל'),
                                  ),
                                )
                              : null,
                          onTap: () => _showDetails(context, d),
                        );
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => ErrorRetryState(
                message: 'שגיאה בטעינת התלונות',
                onRetry: () => ref.invalidate(disputesListProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context, Dispute d) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'הזמנה: ${d.orderId}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              'הוגש על ידי: ${d.raisedBy}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (d.type != null)
              Text(
                'סוג: ${d.type}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            if (d.description != null)
              Text(
                'תיאור: ${d.description}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            Text(
              'סטטוס: ${disputeStatusLabel(d.status)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _resolve(
    BuildContext context,
    WidgetRef ref,
    String disputeId,
  ) async {
    final uid = currentUserId;
    if (uid == null) return;
    await DeliverySupabase.client
        .from('disputes')
        .update({
          'status': 'resolved',
          'resolved_at': DateTime.now().toUtc().toIso8601String(),
          'resolved_by': uid,
        })
        .eq('id', disputeId);
    if (context.mounted) ref.invalidate(disputesListProvider);
  }
}
