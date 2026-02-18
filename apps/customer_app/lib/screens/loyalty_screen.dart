import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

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
  } catch (e) {
    debugPrint('loyaltyAccountProvider error: $e');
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
  } catch (e) {
    debugPrint('myReferralCodeProvider error: $e');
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
  } catch (e) {
    debugPrint('myReferralCouponsProvider error: $e');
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
        title: Text(_t.tr('customer.loyalty.title')),
        leading: Semantics(
          label: _t.tr('common.back'),
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(loyaltyAccountProvider);
          ref.invalidate(myReferralCodeProvider);
          ref.invalidate(myReferralCouponsProvider);
          await Future.wait([
            ref.read(loyaltyAccountProvider.future).catchError((_) => null),
            ref.read(myReferralCodeProvider.future).catchError((_) => null),
            ref.read(myReferralCouponsProvider.future).catchError((_) => <Map<String, dynamic>>[]),
          ]);
        },
        child: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          // How it works — expandable explanation
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.info_outline),
              title: Text(
                _t.tr('ui.howLoyaltyWorks'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
                  child: Text(
                    _t.tr('ui.loyaltyExplanation'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          loyaltyAsync.when(
            data: (data) {
              final points = (data?['points'] as num?)?.toInt() ?? 0;
              final streak = (data?['streak_weeks'] as num?)?.toInt() ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t.tr('customer.loyalty.availablePoints', args: {'points': '$points'}),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (streak > 0)
                            Text(
                              _t.tr('customer.loyalty.weekStreak', args: {'weeks': '$streak'}),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _RedemptionSection(availablePoints: points),
                ],
              );
            },
            loading: () => const LoyaltyCardSkeleton(),
            error: (error, stackTrace) => ErrorRetryState(
              message: _t.tr('customer.loyalty.comingSoon'),
              onRetry: () => ref.invalidate(loyaltyAccountProvider),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _t.tr('customer.loyalty.referFriends'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          codeAsync.when(
            data: (code) {
              if (code == null || code.isEmpty) {
                return Text(_t.tr('customer.loyalty.referralCodeSoon'));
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
                    label: _t.tr('customer.loyalty.copyReferralCode'),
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
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t.tr('customer.loyalty.referralCoupons'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      ...coupons.map((c) {
                        final code = c['code'] as String? ?? '';
                        final val = (c['value'] as num?)?.toDouble() ?? 0;
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$code · ${formatPrice(val)}',
                                  style: const TextStyle(fontFamily: 'monospace'),
                                ),
                              ),
                              Semantics(
                                label: _t.tr('customer.loyalty.copyCoupon'),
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
            error: (e, st) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          Text(
            _t.tr('customer.loyalty.enterReferralCode'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _EnterReferralCodeSection(),
          const SizedBox(height: 32),
        ],
      ),
      ),
    );
  }

  void _copyCode(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    showCustomSnackBar(context, message: _t.tr('customer.loyalty.copied', args: {'code': code}), variant: SnackBarVariant.info);
  }
}

// ---------------------------------------------------------------------------
// Redemption tiers
// ---------------------------------------------------------------------------

/// Redemption tier definition.
class _RedemptionTier {
  const _RedemptionTier({required this.points, required this.valueIls});
  final int points;
  final double valueIls;
}

const _kRedemptionTiers = [
  _RedemptionTier(points: 100, valueIls: 10),
  _RedemptionTier(points: 200, valueIls: 20),
  _RedemptionTier(points: 500, valueIls: 50),
];

/// Shows the "Redeem Points" card with the available tiers.
class _RedemptionSection extends ConsumerStatefulWidget {
  const _RedemptionSection({required this.availablePoints});

  final int availablePoints;

  @override
  ConsumerState<_RedemptionSection> createState() => _RedemptionSectionState();
}

class _RedemptionSectionState extends ConsumerState<_RedemptionSection> {
  bool _loading = false;

  Future<void> _redeem(_RedemptionTier tier) async {
    final uid = currentUserId;
    if (uid == null) return;
    if (widget.availablePoints < tier.points) return;

    setState(() => _loading = true);
    try {
      // TODO(backend): replace with RPC `redeem_loyalty_points` once available.
      // For now we directly insert a promo code for the user.
      final code = 'LOYALTY${tier.points}_${DateTime.now().millisecondsSinceEpoch}';
      await DeliverySupabase.client.from('promo_codes').insert({
        'code': code,
        'discount_type': 'fixed',
        'value': tier.valueIls,
        'assigned_user_id': uid,
        'valid_until':
            DateTime.now().toUtc().add(const Duration(days: 30)).toIso8601String(),
      });
      ref.invalidate(loyaltyAccountProvider);
      ref.invalidate(myReferralCouponsProvider);
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr(
            'customer.loyalty.redeemSuccess',
            args: {'code': code, 'amount': formatPrice(tier.valueIls)},
          ),
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 5),
        );
      }
    } catch (e) {
      debugPrint('loyalty redeem error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('customer.loyalty.redeemError'),
          variant: SnackBarVariant.error,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t.tr('customer.loyalty.redeemTitle'),
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              _t.tr('customer.loyalty.redeemSubtitle'),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            ..._kRedemptionTiers.map((tier) {
              final canRedeem = widget.availablePoints >= tier.points;
              return Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t.tr(
                              'customer.loyalty.redeemTierLabel',
                              args: {
                                'points': '${tier.points}',
                                'amount': formatPrice(tier.valueIls),
                              },
                            ),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: canRedeem
                                      ? scheme.onSurface
                                      : scheme.onSurfaceVariant,
                                ),
                          ),
                          if (!canRedeem)
                            Text(
                              _t.tr(
                                'customer.loyalty.redeemNeedMore',
                                args: {
                                  'missing': '${tier.points - widget.availablePoints}',
                                },
                              ),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: (_loading || !canRedeem) ? null : () => _redeem(tier),
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_t.tr('customer.loyalty.redeemButton')),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Enter referral code
// ---------------------------------------------------------------------------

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
        if (mounted) {
          showCustomSnackBar(
            context,
            message: _t.tr('customer.loyalty.referralSuccess'),
            variant: SnackBarVariant.success,
          );
        }
      } else {
        if (mounted) {
          showCustomSnackBar(
            context,
            message: _t.tr('customer.loyalty.referralInvalid'),
            variant: SnackBarVariant.error,
          );
        }
      }
    } catch (e) {
      debugPrint('loyalty register referral error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('customer.loyalty.referralError'),
          variant: SnackBarVariant.error,
        );
      }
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
            decoration: InputDecoration(
              hintText: _t.tr('customer.loyalty.referralCodeHint'),
              border: const OutlineInputBorder(),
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
              : Text(_t.tr('customer.loyalty.submit')),
        ),
      ],
    );
  }
}
