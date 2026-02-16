import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/cart_provider.dart';
import '../providers/location_provider.dart';
import '../services/location_service.dart';
import '../eta_client.dart';

class CartScreen extends ConsumerStatefulWidget {
  final String restaurantId;
  const CartScreen({super.key, required this.restaurantId});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final _addressOverride = TextEditingController();
  final _notes = TextEditingController();
  bool _loading = false;
  String? _error;
  int? _etaMinutes;
  double _deliveryFee = 0;
  bool _etaLoaded = false;
  double _promoDiscount = 0;
  String? _promoError;
  bool _promoChecking = false;
  final _promoController = TextEditingController();
  bool _useManualAddress = false;
  bool _promoExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPreCheckoutEta());
  }

  Future<void> _loadPreCheckoutEta() async {
    final loc = await ref.read(deliveryLocationProvider.future);
    double? lat;
    double? lng;
    if (loc != null) {
      lat = loc.lat;
      lng = loc.lng;
    }
    final pre = await fetchPreCheckoutEta(
      restaurantId: widget.restaurantId,
      lat: lat,
      lng: lng,
    );
    if (mounted && pre != null) {
      setState(() {
        _etaMinutes = pre.etaMinutes;
        _deliveryFee = pre.deliveryFee;
        _etaLoaded = true;
      });
    }
  }

  @override
  void dispose() {
    _addressOverride.dispose();
    _notes.dispose();
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _applyPromo(double subtotal) async {
    final code = _promoController.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _promoChecking = true;
      _promoError = null;
    });
    try {
      final res = await DeliverySupabase.client.functions.invoke(
        'validate-promo',
        body: {'code': code, 'subtotal': subtotal},
      );
      final data = res.data as Map<String, dynamic>?;
      if (data?['valid'] == true && data?['discount'] != null) {
        if (mounted) {
          setState(() {
            _promoDiscount = (data!['discount'] as num).toDouble();
            _promoError = null;
            _promoChecking = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _promoDiscount = 0;
            _promoError = data?['error'] as String? ?? CartStrings.invalidCode;
            _promoChecking = false;
          });
        }
      }
    } catch (_) {
      if (mounted)
        setState(() {
          _promoError = CartStrings.validateFailed;
          _promoChecking = false;
        });
    }
  }

  Future<void> _checkout() async {
    final cart = ref.read(cartProvider(widget.restaurantId));
    if (cart.isEmpty) return;

    final address = _useManualAddress
        ? _addressOverride.text.trim()
        : (ref.read(deliveryLocationProvider).value?.address)?.trim();

    if (address == null || address.isEmpty) {
      setState(
        () => _error = _useManualAddress
            ? 'הזן כתובת משלוח'
            : 'מזהה מיקום או הזן כתובת ידנית',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = cart.values.map((i) {
        final m = i.selectedModifiers?.isNotEmpty == true
            ? OrderItemModifiers(selected: i.selectedModifiers!).toJson()
            : null;
        return {
          'menu_item_id': i.menuItemId,
          'quantity': i.quantity,
          // ignore: use_null_aware_elements - omit key when modifiers empty (API expects absent key)
          if (m != null) 'modifiers': m,
        };
      }).toList();
      final params = <String, dynamic>{
        'p_restaurant_id': widget.restaurantId,
        'p_delivery_address': address,
        'p_delivery_notes': _notes.text.trim().isEmpty
            ? null
            : _notes.text.trim(),
        'p_delivery_fee': _deliveryFee,
        'p_eta_minutes': _etaMinutes,
        'p_promo_discount': _promoDiscount,
        'p_items': items,
      };
      // Only send p_promo_code when using a promo (8-param RPC). Omit when null
      // so older 7-param create_order_from_cart (apply_migrations.sql) still works.
      if (_promoDiscount > 0) {
        params['p_promo_code'] =
            _promoController.text.trim().toUpperCase();
      }
      final orderId = await DeliverySupabase.client.rpc(
        'create_order_from_cart',
        params: params,
      );
      final id = orderId?.toString();
      if (id == null || id.isEmpty) {
        if (mounted)
          setState(() {
            _error = 'ההזמנה לא הושלמה. נסה שוב.';
            _loading = false;
          });
        return;
      }
      ref.read(cartProvider(widget.restaurantId).notifier).clear();
      if (mounted) context.go('/order/$id');
    } catch (e, st) {
      debugPrint('Checkout error: $e');
      debugPrint('Stack trace: $st');
      if (mounted)
        setState(() {
          _error = 'ההזמנה לא הושלמה. נסה שוב.';
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locAsync = ref.watch(deliveryLocationProvider);
    final cart = ref.watch(cartProvider(widget.restaurantId));
    final items = cart.values.toList();
    final subtotal = items.fold<double>(
      0.0,
      (s, i) => s + i.price * i.quantity,
    );
    final total = subtotal + _deliveryFee - _promoDiscount;
    final notifier = ref.read(cartProvider(widget.restaurantId).notifier);

    if (items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('הסל')),
        body: const EmptyState(
          title: 'הסל ריק',
          subtitle: 'הוסף מנות מהתפריט כדי להזמין',
          icon: Icons.shopping_cart_outlined,
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('השלמת הזמנה')),
      backgroundColor: scheme.surfaceContainerLowest,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
          DesignTokens.spacing2Xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildAddressSection(context, locAsync),
            const SizedBox(height: DesignTokens.spacingLg),
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 4,
                bottom: DesignTokens.spacingSm,
              ),
              child: Text(
                'הפריטים שלך',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            ...items.map((i) => _buildCartItem(context, i, notifier)),
            const SizedBox(height: DesignTokens.spacingLg),
            if (_etaLoaded && _etaMinutes != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(Icons.schedule, size: 18, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Text(
                      'הגעה משוערת: $_etaMinutes דקות',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            if (_etaLoaded)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.delivery_dining,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'דמי משלוח: $_deliveryFee ₪',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            _buildPromoSection(context, subtotal),
            const SizedBox(height: DesignTokens.spacingLg),
            Container(
              padding: const EdgeInsets.all(DesignTokens.spacingLg),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius:
                    BorderRadius.circular(DesignTokens.radiusSm),
                boxShadow: DesignTokens.cardShadow,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'סה"כ',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '$total ₪',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              decoration: InputDecoration(
                hintText: 'הערות למשלוח (אופציונלי)',
                filled: true,
                fillColor: scheme.surface,
                border: OutlineInputBorder(
                  borderRadius:
                      BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.spacingLg,
                  vertical: DesignTokens.spacingMd,
                ),
              ),
              maxLines: 2,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _checkout,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(DesignTokens.radiusSm),
                ),
              ),
              child: _loading
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('לאישור ההזמנה'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddressSection(
    BuildContext context,
    AsyncValue<DeliveryLocation?> locAsync,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(DesignTokens.spacingLg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius:
            BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on,
                color: Theme.of(context).colorScheme.primary,
                size: 24,
              ),
              const SizedBox(width: DesignTokens.spacingMd),
              Text(
                'כתובת משלוח',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: DesignTokens.spacingMd),
          if (_useManualAddress)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _addressOverride,
                  decoration: const InputDecoration(
                    hintText: 'הזן כתובת מלאה',
                    border: OutlineInputBorder(),
                    filled: true,
                  ),
                  maxLines: 2,
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _useManualAddress = false;
                      _addressOverride.clear();
                    });
                  },
                  icon: const Icon(Icons.my_location),
                  label: const Text('השתמש במיקום הנוכחי'),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                locAsync.when(
                  data: (DeliveryLocation? loc) => Text(
                    loc?.address ?? 'אין מיקום',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  loading: () => const Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('מזהה מיקום...'),
                    ],
                  ),
                  error: (error, stackTrace) => Text(
                    'לא הצלחנו לזהות מיקום',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => ref.invalidate(deliveryLocationProvider),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('רענן מיקום'),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => _useManualAddress = true),
                      icon: const Icon(Icons.edit_location_alt, size: 18),
                      label: const Text('הזן ידנית'),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCartItem(
    BuildContext context,
    CartItem i,
    CartNotifier notifier,
  ) {
    final modsText =
        i.selectedModifiers != null && i.selectedModifiers!.isNotEmpty
        ? i.selectedModifiers!
              .map((s) => '${s.name}${s.price > 0 ? ' +${s.price} ₪' : ''}')
              .join(', ')
        : null;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: DesignTokens.spacingSm),
      padding: const EdgeInsets.all(DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius:
            BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (modsText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      modsText,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  '${i.quantity} x ${i.price.toStringAsFixed(0)} ₪',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: 'הפחת כמות',
                child: IconButton(
                  icon: const Icon(Icons.remove),
                  onPressed: () => notifier.setQty(
                    i.menuItemId,
                    i.name,
                    i.basePrice,
                    i.selectedModifiers,
                    i.quantity - 1,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHighest,
                    minimumSize: const Size(36, 36),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${i.quantity}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Semantics(
                label: 'הוסף כמות',
                child: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => notifier.addWithModifiers(
                    i.menuItemId,
                    i.name,
                    i.basePrice,
                    i.selectedModifiers,
                    1,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    minimumSize: const Size(36, 36),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPromoSection(BuildContext context, double subtotal) {
    final isNarrow = MediaQuery.sizeOf(context).width < 400;
    final showField = _promoExpanded || _promoDiscount > 0;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!showField)
            TextButton.icon(
              onPressed: () => setState(() => _promoExpanded = true),
              icon: const Icon(Icons.local_offer_outlined, size: 20),
              label: const Text('יש לך קוד הנחה? הוסף'),
            )
          else ...[
            if (isNarrow)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _promoController,
                    decoration: InputDecoration(
                      hintText: 'קוד הנחה',
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusSm,
                        ),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: DesignTokens.spacingSm),
                  Row(
                    children: [
                      if (_promoDiscount > 0)
                        TextButton(
                          onPressed: () => setState(() {
                            _promoDiscount = 0;
                            _promoError = null;
                            _promoExpanded = false;
                          }),
                          child: const Text('הסר קוד'),
                        ),
                      const Spacer(),
                      FilledButton.tonal(
                        onPressed: _promoChecking
                            ? null
                            : () => _applyPromo(subtotal),
                        child: _promoChecking
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('החל'),
                      ),
                    ],
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promoController,
                      decoration: InputDecoration(
                        hintText: 'קוד הנחה',
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            DesignTokens.radiusSm,
                          ),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  if (_promoDiscount > 0)
                    TextButton(
                      onPressed: () => setState(() {
                        _promoDiscount = 0;
                        _promoError = null;
                        _promoExpanded = false;
                      }),
                      child: const Text('הסר'),
                    ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _promoChecking
                        ? null
                        : () => _applyPromo(subtotal),
                    child: _promoChecking
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('החל'),
                  ),
                ],
              ),
            if (_promoError != null)
              Text(
                _promoError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                ),
              ),
            if (_promoDiscount > 0)
              Text(
                'הנחה: -$_promoDiscount ₪',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
          ],
        ],
      ),
    );
  }
}
