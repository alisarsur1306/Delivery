import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/cart_provider.dart';
import '../providers/location_provider.dart';
import '../providers/saved_addresses_provider.dart';
import '../services/location_service.dart';
import '../eta_client.dart';

const _kPaymentMethodKey = 'last_payment_method';

/// Fetches min_order for the restaurant (null if no minimum or field missing).
final _restaurantMinOrderProvider = FutureProvider.autoDispose
    .family<double?, String>((ref, restaurantId) async {
      try {
        final res = await DeliverySupabase.client
            .from('restaurants')
            .select('min_order')
            .eq('id', restaurantId)
            .maybeSingle();
        if (res == null) return null;
        return (res['min_order'] as num?)?.toDouble();
      } catch (e) {
        debugPrint('_restaurantMinOrderProvider error: $e');
        return null;
      }
    });

final _t = globalTranslationService;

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
  String _orderType = 'delivery'; // 'delivery' | 'pickup'
  String _paymentMethod = 'cash'; // 'cash' | 'credit_card'
  String? _etaSnapshotId; // from pre-checkout ETA when returned by Edge Function

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSavedPaymentMethod();
      _loadPreCheckoutEta();
    });
  }

  Future<void> _loadSavedPaymentMethod() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kPaymentMethodKey);
    if (saved != null && mounted) {
      setState(() => _paymentMethod = saved);
    }
  }

  Future<void> _savePaymentMethod(String method) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPaymentMethodKey, method);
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
    if (!mounted) return;
    setState(() {
      if (pre != null) {
        _etaMinutes = pre.etaMinutes;
        _deliveryFee = pre.deliveryFee;
      } else {
        // ETA request failed (e.g. 500, network): use fallbacks so user can still place delivery order
        _etaMinutes = 35;
        _deliveryFee = 15.0;
      }
      _etaLoaded = true;
    });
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
          final discount = (data!['discount'] as num).toDouble().clamp(
            0.0,
            subtotal,
          );
          setState(() {
            _promoDiscount = discount;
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
    } catch (e) {
      debugPrint('Promo validation error: $e');
      if (mounted) {
        setState(() {
          _promoError = CartStrings.validateFailed;
          _promoChecking = false;
        });
      }
    }
  }

  Future<void> _checkout() async {
    final cart = ref.read(cartProvider(widget.restaurantId));
    if (cart.isEmpty) return;

    final isPickup = _orderType == 'pickup';
    final address = isPickup
        ? _t.tr('common.pickup')
        : _useManualAddress
        ? _addressOverride.text.trim()
        : (ref.read(deliveryLocationProvider).value?.address)?.trim();

    if (!isPickup && (address == null || address.isEmpty)) {
      setState(
        () => _error = _useManualAddress
            ? _t.tr('customer.cart.enterDeliveryAddress')
            : _t.tr('customer.cart.detectOrEnterAddress'),
      );
      return;
    }

    // Confirmation dialog before placing order
    final itemCount = cart.values.fold<int>(0, (s, i) => s + i.quantity);
    final subtotal = cart.values.fold<double>(
      0,
      (s, i) => s + i.price * i.quantity,
    );
    final effectiveFee = isPickup ? 0.0 : _deliveryFee;
    final total = subtotal + effectiveFee - _promoDiscount;
    final confirmed = await showConfirmDialog(
      context,
      title: _t.tr('customer.cart.confirmOrder'),
      message:
          '$itemCount ${_t.tr('common.items')} · ${formatPrice(total)}\n'
          '${isPickup ? _t.tr('common.pickup') : address ?? ''}',
      confirmLabel: _t.tr('customer.cart.orderButton'),
    );
    if (!confirmed || !mounted) return;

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
      final actualDeliveryFee = isPickup ? 0.0 : _deliveryFee;
      // Pickup: p_order_type='pickup', p_delivery_address=pickup label, p_delivery_fee=0
      final params = <String, dynamic>{
        'p_restaurant_id': widget.restaurantId,
        'p_delivery_address': address ?? _t.tr('common.pickup'),
        'p_delivery_notes': _notes.text.trim().isEmpty
            ? null
            : _notes.text.trim(),
        'p_delivery_fee': actualDeliveryFee,
        'p_eta_minutes': _etaMinutes,
        'p_promo_discount': _promoDiscount,
        'p_items': items,
        'p_payment_method': _paymentMethod,
        'p_order_type': _orderType,
      };
      if (_promoDiscount > 0) {
        params['p_promo_code'] = _promoController.text.trim().toUpperCase();
      }
      // Always pass so PostgREST can disambiguate if DB has overload with p_eta_snapshot_id.
      params['p_eta_snapshot_id'] = (!isPickup && _etaSnapshotId != null && _etaSnapshotId!.isNotEmpty)
          ? _etaSnapshotId
          : null;
      final orderId = await DeliverySupabase.client.rpc(
        'create_order_from_cart',
        params: params,
      );
      final id = orderId?.toString();
      if (id == null || id.isEmpty) {
        if (mounted) {
          setState(() {
            _error = _t.tr('customer.cart.orderFailed');
            _loading = false;
          });
        }
        return;
      }
      ref.read(cartProvider(widget.restaurantId).notifier).clear();
      if (mounted) {
        HapticFeedback.mediumImpact();
        showCustomSnackBar(
          context,
          message: _t.tr('customer.cart.orderSuccess'),
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 2),
        );
        context.go('/order/$id');
      }
    } catch (e, st) {
      debugPrint('Checkout error: $e');
      debugPrint('Stack trace: $st');
      String errMsg = _t.tr('customer.cart.networkError');
      try {
        final message = (e as dynamic).message as String?;
        if (message != null && message.isNotEmpty) {
          errMsg = message.length > 200
              ? '${message.substring(0, 200)}...'
              : message;
        }
      } catch (e) {
        debugPrint('cart checkout parse error message: $e');
      }
      if (mounted) {
        setState(() {
          _error = errMsg;
          _loading = false;
        });
      }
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
    final isPickup = _orderType == 'pickup';
    final effectiveDeliveryFee = isPickup ? 0.0 : _deliveryFee;
    final total = subtotal + effectiveDeliveryFee - _promoDiscount;
    final notifier = ref.read(cartProvider(widget.restaurantId).notifier);
    final minOrderAsync = ref.watch(
      _restaurantMinOrderProvider(widget.restaurantId),
    );
    final minOrder = minOrderAsync.value;
    final belowMinOrder = minOrder != null && subtotal < minOrder;

    if (items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(_t.tr('customer.cart.title'))),
        body: EmptyState(
          title: _t.tr('customer.cart.emptyCart'),
          subtitle: _t.tr('customer.cart.addItemsHint'),
          icon: Icons.shopping_cart_outlined,
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_t.tr('customer.cart.checkout'))),
      backgroundColor: scheme.surfaceContainerLowest,
      bottomNavigationBar: _buildStickyCheckout(context, total, belowMinOrder),
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildOrderTypeSection(context),
            const SizedBox(height: DesignTokens.spacingMd),
            if (!isPickup) ...[
              _buildAddressSection(context, locAsync),
              const SizedBox(height: DesignTokens.spacingMd),
            ],
            _buildPaymentMethodSection(context),
            const SizedBox(height: DesignTokens.spacingMd),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      DesignTokens.spacingLg,
                      DesignTokens.spacingMd,
                      DesignTokens.spacingLg,
                      DesignTokens.spacingSm,
                    ),
                    child: Text(
                      _t.tr('customer.cart.yourItems'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ...items.map((i) => _buildCartItem(context, i, notifier)),
                  const SizedBox(height: DesignTokens.spacingSm),
                ],
              ),
            ),
            const SizedBox(height: DesignTokens.spacingMd),
            _buildPromoSection(context, subtotal),
            const SizedBox(height: DesignTokens.spacingMd),
            _buildPriceBreakdown(
              context,
              subtotal,
              effectiveDeliveryFee,
              total,
              minOrder,
            ),
            const SizedBox(height: DesignTokens.spacingMd),
            TextField(
              controller: _notes,
              decoration: InputDecoration(
                hintText: _t.tr('customer.cart.deliveryNotes'),
                filled: true,
                fillColor: scheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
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
                padding: const EdgeInsetsDirectional.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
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
      padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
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
                _t.tr('customer.cart.deliveryAddress'),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: DesignTokens.spacingMd),
          // Saved addresses dropdown
          Builder(
            builder: (context) {
              final savedAsync = ref.watch(savedAddressesProvider);
              final saved = savedAsync.value ?? [];
              if (saved.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: DesignTokens.spacingMd,
                ),
                child: DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: _t.tr('customer.cart.savedAddresses'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    ...saved.map(
                      (a) => DropdownMenuItem(
                        value: a.address,
                        child: Text('${a.label} — ${a.address}'),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _useManualAddress = true;
                        _addressOverride.text = v;
                      });
                    }
                  },
                ),
              );
            },
          ),
          if (_useManualAddress)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _addressOverride,
                  decoration: InputDecoration(
                    hintText: _t.tr('customer.cart.enterFullAddress'),
                    border: const OutlineInputBorder(),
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
                  label: Text(_t.tr('customer.cart.useCurrentLocation')),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                locAsync.when(
                  data: (DeliveryLocation? loc) => Text(
                    loc?.address ?? _t.tr('customer.cart.noLocation'),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  loading: () => Row(
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(_t.tr('customer.home.detectingLocation')),
                    ],
                  ),
                  error: (error, stackTrace) => Text(
                    _t.tr('customer.cart.locationFailed'),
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
                      label: Text(_t.tr('customer.cart.refreshLocation')),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => _useManualAddress = true),
                      icon: const Icon(Icons.edit_location_alt, size: 18),
                      label: Text(_t.tr('customer.cart.enterManually')),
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
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('${i.menuItemId}_${i.selectedModifiers.hashCode}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 20),
        margin: const EdgeInsetsDirectional.only(
          bottom: DesignTokens.spacingSm,
        ),
        decoration: BoxDecoration(
          color: scheme.error,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        ),
        child: Icon(Icons.delete_outline, color: scheme.onError),
      ),
      confirmDismiss: (_) async {
        notifier.setQty(
          i.menuItemId,
          i.name,
          i.basePrice,
          i.selectedModifiers,
          0,
        );
        return false; // We handle it manually above
      },
      child: _buildCartItemContent(context, i, notifier),
    );
  }

  Widget _buildCartItemContent(
    BuildContext context,
    CartItem i,
    CartNotifier notifier,
  ) {
    final modsText =
        i.selectedModifiers != null && i.selectedModifiers!.isNotEmpty
        ? i.selectedModifiers!
              .map(
                (s) =>
                    '${s.name}${s.price > 0 ? ' +${formatPrice(s.price)}' : ''}',
              )
              .join(', ')
        : null;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: DesignTokens.spacingSm),
      padding: const EdgeInsetsDirectional.all(DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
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
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (modsText != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 4),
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
                  '${i.quantity} x ${formatPrice(i.price)}',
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
                label: _t.tr('common.decreaseQty'),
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
                label: _t.tr('common.increaseQty'),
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

  Widget _buildOrderTypeSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _t.tr('customer.cart.orderType'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: DesignTokens.spacingMd),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'delivery',
                icon: const Icon(Icons.delivery_dining),
                label: Text(_t.tr('common.deliveryLabel')),
              ),
              ButtonSegment(
                value: 'pickup',
                icon: const Icon(Icons.store),
                label: Text(_t.tr('common.pickup')),
              ),
            ],
            selected: {_orderType},
            onSelectionChanged: (v) => setState(() => _orderType = v.first),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        boxShadow: DesignTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _t.tr('customer.cart.paymentMethod'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: DesignTokens.spacingMd),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'cash',
                icon: const Icon(Icons.money),
                label: Text(_t.tr('common.cash')),
              ),
              ButtonSegment(
                value: 'credit_card',
                icon: const Icon(Icons.credit_card),
                label: Text(_t.tr('common.creditCard')),
              ),
            ],
            selected: {_paymentMethod},
            onSelectionChanged: (v) {
              setState(() => _paymentMethod = v.first);
              _savePaymentMethod(v.first);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPromoSection(BuildContext context, double subtotal) {
    final isNarrow = MediaQuery.sizeOf(context).width < 400;
    final showField = _promoExpanded || _promoDiscount > 0;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!showField)
            TextButton.icon(
              onPressed: () => setState(() => _promoExpanded = true),
              icon: const Icon(Icons.local_offer_outlined, size: 20),
              label: Text(_t.tr('customer.cart.promoHint')),
            )
          else ...[
            if (isNarrow)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _promoController,
                    decoration: InputDecoration(
                      hintText: _t.tr('customer.cart.promoCode'),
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
                          child: Text(_t.tr('customer.cart.removeCode')),
                        ),
                      const Spacer(),
                      FilledButton.tonal(
                        onPressed: (_promoChecking || _promoDiscount > 0)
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
                            : Text(_t.tr('customer.cart.apply')),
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
                        hintText: _t.tr('customer.cart.promoCode'),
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
                      child: Text(_t.tr('customer.cart.remove')),
                    ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: (_promoChecking || _promoDiscount > 0)
                        ? null
                        : () => _applyPromo(subtotal),
                    child: _promoChecking
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_t.tr('customer.cart.apply')),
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
                '${_t.tr('customer.cart.discount')}: -${formatPrice(_promoDiscount)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildPriceBreakdown(
    BuildContext context,
    double subtotal,
    double deliveryFee,
    double total,
    double? minOrder,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isPickup = _orderType == 'pickup';

    Widget row(String label, double amount, {bool bold = false, Color? color}) {
      final style = bold
          ? Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            )
          : Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: color ?? scheme.onSurface);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: style),
            Text(
              '${amount < 0 ? '-' : ''}${formatPrice(amount.abs())}',
              style: style,
            ),
          ],
        ),
      );
    }

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(_t.tr('customer.cart.subtotal'), subtotal),
            if (!isPickup) ...[
              if (!_etaLoaded)
                ShimmerSkeleton(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 4),
                      SkeletonBox(
                        height: 16,
                        width: 200,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      SkeletonBox(
                        height: 16,
                        width: 140,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                )
              else
                row(_t.tr('customer.cart.deliveryFee'), deliveryFee),
            ],
            if (_promoDiscount > 0)
              row(
                _t.tr('customer.cart.discountEmoji'),
                -_promoDiscount,
                color: Colors.green[700],
              ),
            if (minOrder != null && subtotal < minOrder)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: scheme.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _t.tr(
                          'customer.cart.minOrderWarning',
                          args: {'amount': formatPrice(minOrder)},
                        ),
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: scheme.error),
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 20),
            row(_t.tr('customer.cart.totalPayment'), total, bold: true),
            if (_etaLoaded && _etaMinutes != null && !isPickup)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _t.tr(
                        'customer.cart.estimatedArrival',
                        args: {'minutes': '$_etaMinutes'},
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyCheckout(
    BuildContext context,
    double total,
    bool belowMinOrder,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: scheme.surface,
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t.tr('common.total'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  formatPrice(total),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Builder(
                builder: (context) {
                  final isDelivery = _orderType == 'delivery';
                  final disabled =
                      _loading || (isDelivery && !_etaLoaded) || belowMinOrder;
                  return FilledButton(
                    onPressed: disabled ? null : _checkout,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusSm,
                        ),
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : (isDelivery && !_etaLoaded)
                        ? Text(
                            _t.tr('ui.calculating'),
                            style: const TextStyle(fontSize: 16),
                          )
                        : Text(
                            _t.tr('customer.cart.orderNow'),
                            style: const TextStyle(fontSize: 16),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
