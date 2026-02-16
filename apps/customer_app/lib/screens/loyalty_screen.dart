import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';

final loyaltyAccountProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return null;
  try {
    final res = await DeliverySupabase.client
        .from('loyalty_accounts')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
    if (res == null) return null;
    return Map<String, dynamic>.from(res as Map);
  } catch (_) {
    return null;
  }
});

final myReferralCodeProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return null;
  try {
    final res = await DeliverySupabase.client
        .from('profiles')
        .select('referral_code')
        .eq('id', uid)
        .maybeSingle();
    if (res == null) return null;
    final code = (res as Map)['referral_code'] as String?;
    return code;
  } catch (_) {
    return null;
  }
});

/// Referral-earned promo codes (Give $10 Get $10) - unused, assigned to current user.
final myReferralCouponsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final uid = currentUserId;
  if (uid == null) return [];
  try {
    final promos = await DeliverySupabase.client
        .from('promo_codes')
        .select('id, code, value, discount_type, valid_until')
        .eq('assigned_user_id', uid);
    final redemptions = await DeliverySupabase.client
        .from('promo_redemptions')
        .select('promo_code_id')
        .eq('user_id', uid);
    final usedIds = (redemptions as List)
        .map((e) => (e as Map<String, dynamic>)['promo_code_id']?.toString())
        .whereType<String>()
        .toSet();
    final now = DateTime.now().toUtc();
    return (promos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((p) {
          if (usedIds.contains(p['id']?.toString())) return false;
          final v = p['valid_until'];
          if (v != null) {
            final dt = DateTime.tryParse(v.toString());
            if (dt != null && dt.isBefore(now)) return false;
          }
          return true;
        })
        .toList();
  } catch (_) {
    return [];
  }
});

class LoyaltyScreen extends ConsumerWidget {
  const LoyaltyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loyaltyAsync = ref.watch(loyaltyAccountProvider);
    final codeAsync = ref.watch(myReferralCodeProvider);
    final couponsAsync = ref.watch(myReferralCouponsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('הנאות ונאמנות'),
        leading: Semantics(
          label: 'חזרה',
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          loyaltyAsync.when(
            data: (data) {
              final points = (data?['points'] as num?)?.toInt() ?? 0;
              final streak = (data?['streak_weeks'] as num?)?.toInt() ?? 0;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'נקודות זמינות: $points',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (streak > 0)
                        Text(
                          'רצף שבועות: $streak',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) =>
                const Text('ההנאות יהיו זמינות בקרוב.'),
          ),
          const SizedBox(height: 16),
          const Text(
            'הזמנת חברים',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          codeAsync.when(
            data: (code) {
              if (code == null || code.isEmpty) {
                return const Text('קוד ההפניה שלך יופעל בקרוב.');
              }
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      code,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 18,
                      ),
                    ),
                  ),
                  Semantics(
                    label: 'העתק קוד הפניה',
                    child: IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copyCode(context, code),
                    ),
                  ),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (error, stackTrace) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),
          couponsAsync.when(
            data: (coupons) {
              if (coupons.isEmpty) return const SizedBox.shrink();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'קופוני הפניה זמינים',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      ...coupons.map((c) {
                        final code = c['code'] as String? ?? '';
                        final val = (c['value'] as num?)?.toDouble() ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$code · ${val.toStringAsFixed(0)} ₪',
                                  style: const TextStyle(fontFamily: 'monospace'),
                                ),
                              ),
                              Semantics(
                                label: 'העתק קוד קופון',
                                child: IconButton(
                                  icon: const Icon(Icons.copy),
                                  onPressed: () => _copyCode(context, code),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          const Text(
            'היכנס קוד הפניה',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _EnterReferralCodeSection(),
          const SizedBox(height: 32),
          Semantics(
            label: 'הצהרת נגישות',
            child: ListTile(
              leading: const Icon(Icons.accessibility_new),
              title: const Text('הצהרת נגישות'),
              onTap: () => context.push('/accessibility'),
            ),
          ),
          Semantics(
            label: 'התנתק',
            child: ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('התנתק'),
              onTap: () async {
                await DeliverySupabase.auth.signOut();
                if (context.mounted) context.go('/auth');
              },
            ),
          ),
        ],
      ),
    );
  }

  void _copyCode(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('הועתק: $code')));
  }
}

class _EnterReferralCodeSection extends ConsumerStatefulWidget {
  @override
  ConsumerState<_EnterReferralCodeSection> createState() =>
      _EnterReferralCodeSectionState();
}

class _EnterReferralCodeSectionState
    extends ConsumerState<_EnterReferralCodeSection> {
  final _codeController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;
    final uid = currentUserId;
    if (uid == null) return;
    setState(() => _loading = true);
    try {
      final refId = await DeliverySupabase.client.rpc(
        'get_referrer_id_by_code',
        params: {'code': code},
      );
      final referrerId = refId is String ? refId : refId?.toString();
      if (referrerId != null && referrerId != uid) {
        await DeliverySupabase.client.from('referrals').insert({
          'referrer_id': referrerId,
          'referred_id': uid,
          'referral_code': code,
          'status': 'signed_up',
        });
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('קוד ההפניה נרשם בהצלחה')),
          );
      } else {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('קוד לא תקין או כבר נרשמת')),
          );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('שגיאה ברישום קוד')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _codeController,
            decoration: const InputDecoration(
              hintText: 'קוד הפניה',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('שלח'),
        ),
      ],
    );
  }
}
