import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

/// Dispute type options: null means "all types".
const _disputeTypes = <String?>[
  null,
  'quality',
  'delivery',
  'missing_item',
  'wrong_item',
  'overcharge',
];

String _disputeTypeLabel(String? type) {
  switch (type) {
    case null:
      return _t.tr('admin.disputes.filterAll');
    case 'quality':
      return _t.tr('admin.disputes.filterQuality');
    case 'delivery':
      return _t.tr('admin.disputes.filterDelivery');
    case 'missing_item':
      return _t.tr('admin.disputes.filterMissingItem');
    case 'wrong_item':
      return _t.tr('admin.disputes.filterWrongItem');
    case 'overcharge':
      return _t.tr('admin.disputes.filterOvercharge');
    default:
      return type;
  }
}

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
        title: Text(_t.tr('admin.disputes')),
        actions: [
          DropdownButton<String>(
            value: filter.status,
            items: [
              DropdownMenuItem(value: 'open', child: Text(_t.tr('admin.open'))),
              DropdownMenuItem(value: 'resolved', child: Text(_t.tr('admin.resolved'))),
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
            child: DropdownButtonFormField<String?>(
              key: ValueKey(filter.type),
              initialValue: filter.type,
              decoration: InputDecoration(
                labelText: _t.tr('admin.filterByType'),
                border: const OutlineInputBorder(),
              ),
              items: _disputeTypes
                  .map(
                    (t) => DropdownMenuItem<String?>(
                      value: t,
                      child: Text(_disputeTypeLabel(t)),
                    ),
                  )
                  .toList(),
              onChanged: (t) {
                final s = ref.read(disputesFilterProvider);
                ref.read(disputesFilterProvider.notifier).state = (
                  status: s.status,
                  type: t,
                );
              },
            ),
          ),
          Expanded(
            child: async.when(
              data: (list) => list.isEmpty
                  ? EmptyState(
                      title: _t.tr('admin.noDisputes'),
                      subtitle: _t.tr('admin.disputesWillAppear'),
                      icon: Icons.gavel,
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final d = list[i];
                        return ListTile(
                          title: Text(
                            _t.tr('admin.disputeOrder', args: {'id': d.orderId.substring(0, 8)}),
                          ),
                          subtitle: Text(d.description ?? d.type ?? ''),
                          trailing: d.status == 'open'
                              ? Semantics(
                                  label: _t.tr('admin.handleDispute'),
                                  child: TextButton(
                                    onPressed: () =>
                                        _resolve(context, ref, d.id),
                                    child: Text(_t.tr('admin.handle')),
                                  ),
                                )
                              : null,
                          onTap: () => _showDetails(context, d),
                        );
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => ErrorRetryState(
                message: _t.tr('admin.loadDisputesError'),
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
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t.tr('admin.disputeOrder', args: {'id': d.orderId}),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              _t.tr('admin.disputeRaisedBy', args: {'name': d.raisedBy}),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (d.type != null)
              Text(
                _t.tr('admin.disputeType', args: {'type': d.type!}),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            if (d.description != null)
              Text(
                _t.tr('admin.disputeDescription', args: {'description': d.description!}),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            Text(
              _t.tr('admin.disputeStatus', args: {'status': disputeStatusLabel(d.status)}),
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
    final confirmed = await showConfirmDialog(
      context,
      title: AdminStrings.resolveDispute,
      message: AdminStrings.confirmResolve,
      confirmLabel: AdminStrings.resolveDispute,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await DeliverySupabase.client
          .from('disputes')
          .update({
            'status': 'resolved',
            'resolved_at': DateTime.now().toUtc().toIso8601String(),
            'resolved_by': uid,
          })
          .eq('id', disputeId);
      if (context.mounted) {
        ref.invalidate(disputesListProvider);
        showCustomSnackBar(
          context,
          message: AdminStrings.resolveSuccess,
          variant: SnackBarVariant.success,
        );
      }
    } catch (e) {
      debugPrint('Error resolving dispute: $e');
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: AdminStrings.resolveError,
          variant: SnackBarVariant.error,
        );
      }
    }
  }
}
