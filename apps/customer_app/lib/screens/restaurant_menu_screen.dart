import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/cart_provider.dart';

class RestaurantMenuScreen extends ConsumerWidget {
  final String restaurantId;
  const RestaurantMenuScreen({super.key, required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider(restaurantId));
    final count = cart.values.fold<int>(0, (a, b) => a + b.quantity);
    final cartNotifier = ref.read(cartProvider(restaurantId).notifier);

    final async = ref.watch(_menuProvider(restaurantId));
    final popularIds =
        ref.watch(_popularMenuItemIdsProvider(restaurantId)).value ?? {};
    return Scaffold(
      appBar: AppBar(
        title:
            async.whenOrNull(
              data: (d) => Text((d['restaurant'] as Restaurant).name),
            ) ??
            const Text('תפריט'),
        actions: [
          if (count > 0)
            Semantics(
              label: 'עגלת קניות',
              child: IconButton(
                icon: Badge(
                  label: Text('$count'),
                  child: const Icon(Icons.shopping_cart),
                ),
                onPressed: () => context.push('/cart/$restaurantId'),
              ),
            ),
        ],
      ),
      body: async.when(
        data: (data) {
          final groups = data['groups'] as List;
          return ListView(
            children: [
              for (final g in groups) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    DesignTokens.spacingLg,
                    DesignTokens.spacingLg,
                    DesignTokens.spacingLg,
                    DesignTokens.spacingSm,
                  ),
                  child: Text(
                    (g as Map<String, dynamic>)['name']?.toString() ?? '',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                for (final item in (g['menu_items'] as List? ?? []))
                  _buildMenuItem(
                    context,
                    item as Map<String, dynamic>,
                    cart,
                    cartNotifier,
                    popularIds,
                  ),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת התפריט',
          onRetry: () => ref.invalidate(_menuProvider(restaurantId)),
        ),
      ),
      bottomNavigationBar: count > 0
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed: () => context.push('/cart/$restaurantId'),
                  child: const Text('הצג עגלה'),
                ),
              ),
            )
          : null,
    );
  }
}

Widget _buildMenuItem(
  BuildContext context,
  Map<String, dynamic> item,
  Map<String, CartItem> cart,
  CartNotifier cartNotifier,
  Set<String> popularIds,
) {
  final id = item['id']?.toString() ?? '';
  final name = item['name']?.toString() ?? '';
  final basePrice = (item['price'] as num?)?.toDouble() ?? 0.0;
  final isAvailable = item['is_available'] as bool? ?? true;
  final modifiersDef =
      item['modifiers'] != null &&
          (item['modifiers'] as Map?)?.isNotEmpty == true
      ? MenuItemModifiers.fromJson(
          Map<String, dynamic>.from(item['modifiers'] as Map),
        )
      : null;
  final hasModifiers = modifiersDef != null && modifiersDef.groups.isNotEmpty;

  final q = hasModifiers
      ? cart.values
            .where((c) => c.menuItemId == id)
            .fold<int>(0, (s, c) => s + c.quantity)
      : (cart[cartItemKey(id, null)]?.quantity ?? 0);

  final isPopular = popularIds.contains(id);

  void onAddTap() {
    if (!hasModifiers) {
      cartNotifier.add(id, name, basePrice, 1);
      return;
    }
    _showModifierSheet(
      context,
      name: name,
      basePrice: basePrice,
      modifiersDef: modifiersDef,
      onAdd: (selected, qty) =>
          cartNotifier.addWithModifiers(id, name, basePrice, selected, qty),
    );
  }

  void onRemoveTap() {
    if (!hasModifiers) {
      cartNotifier.setQty(id, name, basePrice, null, q - 1);
      return;
    }
    final entries = cart.entries
        .where((e) => e.value.menuItemId == id)
        .toList();
    if (entries.isEmpty) return;
    final entry = entries.first;
    cartNotifier.setQty(
      id,
      name,
      entry.value.basePrice,
      entry.value.selectedModifiers,
      entry.value.quantity - 1,
    );
  }

  final scheme = Theme.of(context).colorScheme;
  final imageUrl = item['image_url'] as String?;

  return Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      DesignTokens.spacingLg,
      0,
      DesignTokens.spacingLg,
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: DesignTokens.spacingMd),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius:
                    BorderRadius.circular(DesignTokens.radiusXs),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Container(
                    color: scheme.surfaceContainer,
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _menuItemPlaceholder(context),
                          )
                        : _menuItemPlaceholder(context),
                  ),
                ),
              ),
              const SizedBox(width: DesignTokens.spacingMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isPopular)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(
                                DesignTokens.radiusXs,
                              ),
                            ),
                            child: Text(
                              'הכי נמכר',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 10,
                                    color: scheme.onPrimaryContainer,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$basePrice ₪${hasModifiers ? ' · תוספות' : ''}${isAvailable ? '' : ' · אזל'}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (q > 0) ...[
                    Semantics(
                      label: 'הפחת כמות',
                      child: IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: onRemoveTap,
                        style: IconButton.styleFrom(
                          backgroundColor: scheme.surfaceContainerHighest,
                          minimumSize: const Size(36, 36),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '$q',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                  Semantics(
                    label: 'הוסף כמות',
                    child: IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: isAvailable ? onAddTap : null,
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
        ),
        const Divider(height: 1),
      ],
    ),
  );
}

Widget _menuItemPlaceholder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Center(
    child: Icon(
      Icons.restaurant,
      size: 32,
      color: scheme.onSurfaceVariant,
      semanticLabel: 'תמונה',
    ),
  );
}

void _showModifierSheet(
  BuildContext context, {
  required String name,
  required double basePrice,
  required MenuItemModifiers modifiersDef,
  required void Function(List<SelectedModifier>? selected, int qty) onAdd,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _ModifierSelectionSheet(
      itemName: name,
      basePrice: basePrice,
      modifiersDef: modifiersDef,
      onAdd: onAdd,
      onCancel: () => Navigator.pop(ctx),
    ),
  );
}

class _ModifierSelectionSheet extends StatefulWidget {
  final String itemName;
  final double basePrice;
  final MenuItemModifiers modifiersDef;
  final void Function(List<SelectedModifier>? selected, int qty) onAdd;
  final VoidCallback onCancel;

  const _ModifierSelectionSheet({
    required this.itemName,
    required this.basePrice,
    required this.modifiersDef,
    required this.onAdd,
    required this.onCancel,
  });

  @override
  State<_ModifierSelectionSheet> createState() =>
      _ModifierSelectionSheetState();
}

class _ModifierSelectionSheetState extends State<_ModifierSelectionSheet> {
  final Map<String, List<SelectedModifier>> _selectedByGroup = {};
  int _qty = 1;

  double get _modifiersTotal {
    double sum = 0;
    for (final list in _selectedByGroup.values) {
      for (final s in list) {
        sum += s.price;
      }
    }
    return sum;
  }

  double get _totalPrice => (widget.basePrice + _modifiersTotal) * _qty;

  bool _isValid() {
    for (final g in widget.modifiersDef.groups) {
      final count = _selectedByGroup[g.id]?.length ?? 0;
      if (count < g.min || count > g.max) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      expand: false,
      builder: (context, scrollCtrl) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.itemName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.basePrice} ₪'
                '${_modifiersTotal > 0 ? ' + ${_modifiersTotal.toStringAsFixed(0)} ₪ תוספות' : ''}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              for (final g in widget.modifiersDef.groups) ...[
                Text(g.name, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                if (g.max == 1)
                  RadioGroup<String>(
                    groupValue: _selectedByGroup[g.id]?.isNotEmpty == true
                        ? _selectedByGroup[g.id]!.first.optionId
                        : null,
                    onChanged: (v) {
                      setState(() {
                        if (v == null) {
                          _selectedByGroup[g.id] = [];
                        } else {
                          final opt = g.options.firstWhere((o) => o.id == v);
                          _selectedByGroup[g.id] = [
                            SelectedModifier(
                              groupId: g.id,
                              optionId: opt.id,
                              name: opt.name,
                              price: opt.price,
                            ),
                          ];
                        }
                      });
                    },
                    child: Column(
                      children: g.options
                          .map(
                            (opt) => RadioListTile<String>(
                              title: Text(opt.name),
                              subtitle: opt.price > 0
                                  ? Text('+${opt.price} ₪')
                                  : null,
                              value: opt.id,
                            ),
                          )
                          .toList(),
                    ),
                  )
                else
                  ...g.options.map((opt) {
                    final list = _selectedByGroup[g.id] ?? [];
                    return CheckboxListTile(
                      title: Text(opt.name),
                      subtitle: opt.price > 0 ? Text('+${opt.price} ₪') : null,
                      value: list.any((s) => s.optionId == opt.id),
                      onChanged: (checked) {
                        setState(() {
                          final next = List<SelectedModifier>.from(list);
                          if (checked == true) {
                            next.add(
                              SelectedModifier(
                                groupId: g.id,
                                optionId: opt.id,
                                name: opt.name,
                                price: opt.price,
                              ),
                            );
                          } else {
                            next.removeWhere((s) => s.optionId == opt.id);
                          }
                          if (next.isEmpty) {
                            _selectedByGroup.remove(g.id);
                          } else {
                            _selectedByGroup[g.id] = next;
                          }
                        });
                      },
                    );
                  }),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('כמות:'),
                  Semantics(
                    label: 'הפחת כמות',
                    child: IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                    ),
                  ),
                  Text('$_qty'),
                  Semantics(
                    label: 'הוסף כמות',
                    child: IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () => setState(() => _qty++),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'סה"כ: ${_totalPrice.toStringAsFixed(0)} ₪',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: widget.onCancel,
                    child: const Text('ביטול'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _isValid()
                        ? () {
                            final selected = _selectedByGroup.values
                                .expand((e) => e)
                                .toList();
                            widget.onAdd(
                              selected.isEmpty ? null : selected,
                              _qty,
                            );
                            Navigator.pop(context);
                          }
                        : null,
                    child: const Text('הוסף לעגלה'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parses menu response off the UI thread to avoid jank on large menus.
Map<String, dynamic> _parseMenuInIsolate(
  Map<String, dynamic> restRaw,
  List<dynamic> groupsRaw,
) {
  return {
    'restaurant': Restaurant.fromJson(Map<String, dynamic>.from(restRaw)),
    'groups': List<dynamic>.from(groupsRaw),
  };
}

final _menuProvider = FutureProvider.family<Map<String, dynamic>, String>((
  ref,
  restaurantId,
) async {
  final groupsRaw = await DeliverySupabase.client
      .from('menu_groups')
      .select('*, menu_items(*)')
      .eq('restaurant_id', restaurantId)
      .order('sort_order');
  final restRaw = await DeliverySupabase.client
      .from('restaurants')
      .select()
      .eq('id', restaurantId)
      .single();
  return _parseMenuInIsolate(
    Map<String, dynamic>.from(restRaw as Map),
    List<dynamic>.from(groupsRaw as List),
  );
});

/// Top-selling menu item IDs for this restaurant ("הכי נמכר").
final _popularMenuItemIdsProvider = FutureProvider.family<Set<String>, String>((
  ref,
  restaurantId,
) async {
  try {
    final res = await DeliverySupabase.client
        .from('menu_item_sales')
        .select('menu_item_id')
        .eq('restaurant_id', restaurantId)
        .order('sale_count', ascending: false)
        .limit(10);
    return (res as List)
        .map((e) {
          final v = (e as Map<String, dynamic>)['menu_item_id'];
          return v is String ? v : v?.toString();
        })
        .whereType<String>()
        .toSet();
  } catch (_) {
    return {};
  }
});
