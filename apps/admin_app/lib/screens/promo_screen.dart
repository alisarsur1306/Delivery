import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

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
      appBar: AppBar(title: const Text('קודי הנחה')),
      body: async.when(
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              title: 'אין קודי הנחה',
              subtitle: 'הוסף קוד הנחה באמצעות הכפתור למטה',
              icon: Icons.local_offer,
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final p = list[i];
              final valueStr = p.discountType == 'percent'
                  ? '${p.value}%'
                  : '${p.value.toStringAsFixed(0)} ₪';
              final validStr = p.validUntil != null
                  ? 'עד ${p.validUntil!.toLocal().toString().substring(0, 10)}'
                  : 'ללא תפוגה';
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    p.code,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    '$valueStr · $validStr${p.usageLimit != null ? ' · מגבלה: ${p.usageLimit}' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: 'עריכה',
                        child: IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => _showEditSheet(context, ref, p),
                          tooltip: 'עריכה',
                        ),
                      ),
                      Semantics(
                        label: 'מחיקה',
                        child: IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => _delete(context, ref, p),
                          tooltip: 'מחיקה',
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
          message: 'שגיאה בטעינת קודי ההנחה',
          onRetry: () => ref.invalidate(adminPromoCodesProvider),
        ),
      ),
      floatingActionButton: Semantics(
        label: 'הוסף קוד הנחה',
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
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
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
        title: const Text('מחיקת קוד'),
        content: Text('למחוק את הקוד "${p.code}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ביטול'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('מחק'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await DeliverySupabase.client.from('promo_codes').delete().eq('id', p.id);
      if (context.mounted) ref.invalidate(adminPromoCodesProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('שגיאה: $e')));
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
  late TextEditingController _validUntilCtrl;
  late TextEditingController _usageLimitCtrl;
  late String _discountType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.promo;
    _codeCtrl = TextEditingController(text: p?.code ?? '');
    _valueCtrl = TextEditingController(text: p?.value.toString() ?? '');
    _validUntilCtrl = TextEditingController(
      text: p?.validUntil != null
          ? p!.validUntil!
                .toLocal()
                .toString()
                .substring(0, 16)
                .replaceFirst('T', ' ')
          : '',
    );
    _usageLimitCtrl = TextEditingController(
      text: p?.usageLimit?.toString() ?? '',
    );
    _discountType = p?.discountType ?? 'fixed';
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _valueCtrl.dispose();
    _validUntilCtrl.dispose();
    _usageLimitCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('יש להזין קוד')));
      return;
    }
    final value = double.tryParse(_valueCtrl.text);
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ערך לא תקין')));
      return;
    }
    if (_discountType == 'percent' && value > 100) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('אחוז לא יכול לעבור 100')));
      return;
    }
    setState(() => _saving = true);
    try {
      DateTime? validUntil;
      final validStr = _validUntilCtrl.text.trim();
      if (validStr.isNotEmpty) {
        validUntil = DateTime.tryParse(validStr.replaceFirst(' ', 'T'));
      }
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
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('שגיאה: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.promo != null ? 'עריכת קוד הנחה' : 'הוספת קוד הנחה',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _codeCtrl,
            decoration: const InputDecoration(labelText: 'קוד'),
            textCapitalization: TextCapitalization.characters,
            enabled: widget.promo == null,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _discountType,
            decoration: const InputDecoration(labelText: 'סוג הנחה'),
            items: const [
              DropdownMenuItem(value: 'fixed', child: Text('סכום קבוע (₪)')),
              DropdownMenuItem(value: 'percent', child: Text('אחוז (%)')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _discountType = v);
            },
          ),
          TextField(
            controller: _valueCtrl,
            decoration: InputDecoration(
              labelText: _discountType == 'percent' ? 'ערך (%)' : 'ערך (₪)',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          TextField(
            controller: _validUntilCtrl,
            decoration: const InputDecoration(
              labelText: 'תוקף עד (YYYY-MM-DD HH:MM)',
            ),
          ),
          TextField(
            controller: _usageLimitCtrl,
            decoration: const InputDecoration(
              labelText: 'מגבלת שימושים (ריק = ללא מגבלה)',
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('ביטול'),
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
                    : const Text('שמור'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
