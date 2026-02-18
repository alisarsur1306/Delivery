import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

final adminPromoCodesProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('promo_codes')
      .select()
      .order('created_at', ascending: false);
  return (res as List)
      .map((e) => PromoCode.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

class PromoScreen extends ConsumerWidget {
  const PromoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminPromoCodesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_t.tr('admin.promos'))),
      body: async.when(
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              title: _t.tr('admin.noPromos'),
              subtitle: _t.tr('admin.promosWillAppear'),
              icon: Icons.local_offer,
            );
          }
          return ListView.builder(
            padding: const EdgeInsetsDirectional.all(16),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final p = list[i];
              final valueStr = p.discountType == 'percent'
                  ? '${p.value}%'
                  : formatPrice(p.value);
              final validStr = p.validUntil != null
                  ? '${_t.tr("admin.validUntil")} ${p.validUntil!.toLocal().toString().substring(0, 10)}'
                  : AdminStrings.noExpiration;
              return Card(
                margin: const EdgeInsetsDirectional.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    p.code,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    '$valueStr · $validStr${p.usageLimit != null ? ' · ${p.usageLimit}' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: AdminStrings.edit,
                        child: IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => _showEditSheet(context, ref, p),
                          tooltip: AdminStrings.edit,
                        ),
                      ),
                      Semantics(
                        label: _t.tr('common.delete'),
                        child: IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => _delete(context, ref, p),
                          tooltip: _t.tr('common.delete'),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => _showEditSheet(context, ref, p),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('admin.loadPromosError'),
          onRetry: () => ref.invalidate(adminPromoCodesProvider),
        ),
      ),
      floatingActionButton: Semantics(
        label: _t.tr('admin.addPromo'),
        child: FloatingActionButton(
          onPressed: () => _showEditSheet(context, ref, null),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  void _showEditSheet(BuildContext context, WidgetRef ref, PromoCode? promo) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsetsDirectional.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _PromoEditSheet(
          promo: promo,
          onSaved: () => ref.invalidate(adminPromoCodesProvider),
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, PromoCode p) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t.tr('admin.deletePromo')),
        content: Text(_t.tr('admin.deletePromoConfirm', args: {'code': p.code})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t.tr('common.delete')),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await DeliverySupabase.client.from('promo_codes').delete().eq('id', p.id);
      if (context.mounted) {
        ref.invalidate(adminPromoCodesProvider);
      }
    } catch (e) {
      debugPrint('Error deleting promo: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AdminStrings.saveError)));
      }
    }
  }
}

class _PromoEditSheet extends StatefulWidget {
  final PromoCode? promo;
  final VoidCallback onSaved;

  const _PromoEditSheet({this.promo, required this.onSaved});

  @override
  State<_PromoEditSheet> createState() => _PromoEditSheetState();
}

class _PromoEditSheetState extends State<_PromoEditSheet> {
  late TextEditingController _codeCtrl;
  late TextEditingController _valueCtrl;
  late TextEditingController _usageLimitCtrl;
  late String _discountType;
  DateTime? _validUntil;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.promo;
    _codeCtrl = TextEditingController(text: p?.code ?? '');
    _valueCtrl = TextEditingController(text: p?.value.toString() ?? '');
    _validUntil = p?.validUntil?.toLocal();
    _usageLimitCtrl = TextEditingController(
      text: p?.usageLimit?.toString() ?? '',
    );
    _discountType = p?.discountType ?? 'fixed';
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _valueCtrl.dispose();
    _usageLimitCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_t.tr('admin.promoCode'))));
      return;
    }
    final value = double.tryParse(_valueCtrl.text);
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_t.tr('admin.discountValue'))));
      return;
    }
    if (_discountType == 'percent' && value > 100) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_t.tr('admin.percentage'))));
      return;
    }
    setState(() => _saving = true);
    try {
      final validUntil = _validUntil?.toUtc();
      final usageLimit = int.tryParse(_usageLimitCtrl.text);
      final data = {
        'code': code,
        'discount_type': _discountType,
        'value': value,
        'valid_until': validUntil?.toUtc().toIso8601String(),
        'usage_limit': usageLimit,
      };
      if (widget.promo != null) {
        await DeliverySupabase.client
            .from('promo_codes')
            .update(data)
            .eq('id', widget.promo!.id);
      } else {
        await DeliverySupabase.client.from('promo_codes').insert(data);
      }
      if (mounted) {
        widget.onSaved();
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error saving promo: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AdminStrings.saveError)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.promo != null ? _t.tr('admin.promos') : _t.tr('admin.addPromo'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _codeCtrl,
            decoration: InputDecoration(labelText: _t.tr('admin.promoCode')),
            textCapitalization: TextCapitalization.characters,
            enabled: widget.promo == null,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _discountType,
            decoration: InputDecoration(labelText: _t.tr('admin.discountType')),
            items: [
              DropdownMenuItem(
                value: 'fixed',
                child: Text('${_t.tr("admin.fixed")} (${_t.tr("common.shekel")})'),
              ),
              DropdownMenuItem(
                value: 'percent',
                child: Text('${_t.tr("admin.percentage")} (%)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _discountType = v);
            },
          ),
          TextField(
            controller: _valueCtrl,
            decoration: InputDecoration(
              labelText: _discountType == 'percent'
                  ? '${_t.tr("admin.discountValue")} (%)'
                  : '${_t.tr("admin.discountValue")} (${_t.tr("common.shekel")})',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          DateTimePickerField(
            label: _t.tr('admin.validUntil'),
            value: _validUntil,
            onChanged: (v) => setState(() => _validUntil = v),
            minDate: DateTime.now(),
          ),
          TextField(
            controller: _usageLimitCtrl,
            decoration: InputDecoration(
              labelText: AdminStrings.usageLimit,
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: Text(_t.tr('common.cancel')),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_t.tr('common.save')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
