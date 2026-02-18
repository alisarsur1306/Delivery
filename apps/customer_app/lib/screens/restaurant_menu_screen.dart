import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/cart_provider.dart';

final _t = globalTranslationService;

class RestaurantMenuScreen extends ConsumerStatefulWidget {
  final String restaurantId;
  const RestaurantMenuScreen({super.key, required this.restaurantId});

  @override
  ConsumerState<RestaurantMenuScreen> createState() =>
      _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends ConsumerState<RestaurantMenuScreen>
    with SingleTickerProviderStateMixin {
  late ScrollController _scrollController;
  TabController? _tabController;
  List<GlobalKey> _sectionKeys = [];
  bool _scrollingToSection = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _tabController?.dispose();
    super.dispose();
  }

  void _initTabs(int count) {
    if (_tabController != null && _tabController!.length == count) return;
    _tabController?.dispose();
    _tabController = TabController(length: count, vsync: this);
    _sectionKeys = List.generate(count, (_) => GlobalKey());
  }

  void _onScroll() {
    if (_scrollingToSection) return;
    final tc = _tabController;
    if (tc == null || _sectionKeys.isEmpty) return;

    int best = 0;
    double bestOffset = double.maxFinite;
    for (int i = 0; i < _sectionKeys.length; i++) {
      final ctx = _sectionKeys[i].currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null) continue;
      final pos = box.localToGlobal(Offset.zero);
      // Find section whose top is closest to (but not below) 200px from top of screen
      final dist = (pos.dy - 200).abs();
      if (pos.dy <= 200 && dist < bestOffset) {
        bestOffset = dist;
        best = i;
      }
    }
    if (tc.index != best) {
      tc.animateTo(best);
    }
  }

  Future<void> _scrollToSection(int index) async {
    final key = _sectionKeys[index];
    final ctx = key.currentContext;
    if (ctx == null) return;
    _scrollingToSection = true;
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      alignment: 0.0,
    );
    _scrollingToSection = false;
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider(widget.restaurantId));
    final count = cart.values.fold<int>(0, (a, b) => a + b.quantity);
    final cartNotifier = ref.read(cartProvider(widget.restaurantId).notifier);

    final async = ref.watch(_menuProvider(widget.restaurantId));
    final popularIds =
        ref.watch(_popularMenuItemIdsProvider(widget.restaurantId)).value ?? {};

    return Scaffold(
      appBar: AppBar(
        title:
            async.whenOrNull(
              data: (d) => Text((d['restaurant'] as Restaurant).name),
            ) ??
            Text(_t.tr('customer.menu.title')),
        actions: [
          if (count > 0)
            Semantics(
              label: _t.tr('customer.menu.shoppingCart'),
              child: IconButton(
                icon: Badge(
                  label: Text('$count'),
                  child: const Icon(Icons.shopping_cart),
                ),
                onPressed: () => context.push('/cart/${widget.restaurantId}'),
              ),
            ),
        ],
      ),
      body: async.when(
        data: (data) {
          final groups = data['groups'] as List;
          _initTabs(groups.length);
          final tc = _tabController;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(_menuProvider(widget.restaurantId));
              await ref
                  .read(_menuProvider(widget.restaurantId).future)
                  .catchError((_) => <String, dynamic>{});
            },
            child: Column(
              children: [
                if (tc != null && groups.length > 1)
                  Material(
                    color: Theme.of(context).colorScheme.surface,
                    elevation: 2,
                    child: TabBar(
                      controller: tc,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      onTap: (i) => _scrollToSection(i),
                      tabs: [
                        for (final g in groups)
                          Tab(
                            text: (g as Map<String, dynamic>)['name']
                                    ?.toString() ??
                                '',
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    children: [
                      for (int gi = 0; gi < groups.length; gi++) ...[
                        Padding(
                          key: _sectionKeys[gi],
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            DesignTokens.spacingLg,
                            DesignTokens.spacingLg,
                            DesignTokens.spacingLg,
                            DesignTokens.spacingSm,
                          ),
                          child: Text(
                            (groups[gi] as Map<String, dynamic>)['name']
                                    ?.toString() ??
                                '',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        for (final item in ((groups[gi]
                                    as Map<String, dynamic>)['menu_items']
                                as List? ??
                            []))
                          _buildMenuItem(
                            context,
                            item as Map<String, dynamic>,
                            cart,
                            cartNotifier,
                            popularIds,
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => ListView.builder(
          itemCount: 8,
          itemBuilder: (context, i) => const MenuItemSkeleton(),
        ),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('customer.menu.loadError'),
          onRetry: () => ref.invalidate(_menuProvider(widget.restaurantId)),
        ),
      ),
      bottomNavigationBar: count > 0
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: FilledButton(
                  onPressed: () =>
                      context.push('/cart/${widget.restaurantId}'),
                  child: Text(_t.tr('customer.menu.showCart')),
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

  final semanticLabel = [
    name,
    formatPrice(basePrice),
    if (q > 0) _t.tr('customer.menu.qtyLabel', args: {'qty': '$q'}),
    if (!isAvailable) _t.tr('customer.menu.outOfStock'),
    if (isPopular) _t.tr('customer.menu.bestSeller'),
  ].join(', ');

  return Semantics(
    label: semanticLabel,
    explicitChildNodes: true,
    child: Padding(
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
              Expanded(
                child: InkWell(
                onTap: () => _showItemDetailSheet(context, item: item, onAdd: isAvailable ? onAddTap : null),
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                      child: Stack(
                        children: [
                          SizedBox(
                            width: 88,
                            height: 88,
                            child: Container(
                              color: scheme.surfaceContainer,
                              child: imageUrl != null && imageUrl.isNotEmpty
                                  ? Semantics(
                                      label: item['name'] != null
                                          ? _t.tr('customer.menu.imageLabel', args: {'name': item['name'].toString()})
                                          : _t.tr('customer.menu.imageOfItem'),
                                      child: Image.network(
                                        imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (ctx, error, _) =>
                                            _menuItemPlaceholder(ctx),
                                      ),
                                    )
                                  : _menuItemPlaceholder(context),
                            ),
                          ),
                          if (!isAvailable)
                            Positioned.fill(
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: 0.45),
                              ),
                            ),
                          if (!isAvailable)
                            Positioned.fill(
                              child: Center(
                                child: Text(
                                  _t.tr('customer.menu.outOfStock'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: DesignTokens.spacingMd),
                    Expanded(
                      child: SizedBox(
                        height: 88,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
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
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade100,
                                      borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                                    ),
                                    child: Text(
                                      _t.tr('customer.menu.bestSeller'),
                                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        fontSize: 10,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatPrice(basePrice)}${hasModifiers ? ' · ${_t.tr("customer.menu.modifiers")}' : ''}${isAvailable ? '' : ' · ${_t.tr("customer.menu.outOfStock")}'}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (q > 0) ...[
                    Semantics(
                      label: _t.tr('common.decreaseQty'),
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
                    label: _t.tr('common.increaseQty'),
                    child: IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: isAvailable ? onAddTap : null,
                      style: IconButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        minimumSize: const Size(48, 48),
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
  ));
  }

Widget _menuItemPlaceholder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Center(
    child: Icon(
      Icons.fastfood,
      size: 36,
      color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
      semanticLabel: _t.tr('customer.menu.imagePlaceholder'),
    ),
  );
}

void _showItemDetailSheet(
  BuildContext context, {
  required Map<String, dynamic> item,
  VoidCallback? onAdd,
}) {
  final name = item['name']?.toString() ?? '';
  final price = (item['price'] as num?)?.toDouble() ?? 0.0;
  final description = item['description']?.toString();
  final imageUrl = item['image_url'] as String?;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) {
      final scheme = Theme.of(context).colorScheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsetsDirectional.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          if (imageUrl != null && imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              child: Semantics(
                label: item['name'] != null
                    ? _t.tr('customer.menu.imageLabel', args: {'name': item['name'].toString()})
                    : _t.tr('customer.menu.imageOfItem'),
                child: Image.network(
                  imageUrl,
                  height: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, _) => const SizedBox(height: 8),
                ),
              ),
            )
          else
            const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 8),
            child: Text(name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          ),
          if (description != null && description.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
              child: Text(description, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 20),
            child: Row(
              children: [
                Text(
                  formatPrice(price),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                if (onAdd != null)
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(_t.tr('customer.menu.addToCart')),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onAdd();
                    },
                  ),
              ],
            ),
          ),
        ],
      );
    },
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
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsetsDirectional.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsetsDirectional.only(bottom: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                widget.itemName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '${formatPrice(widget.basePrice)}'
                '${_modifiersTotal > 0 ? ' + ${formatPrice(_modifiersTotal)} ${_t.tr("customer.menu.modifiersExtra")}' : ''}',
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
                                  ? Text('+${formatPrice(opt.price)}')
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
                      subtitle: opt.price > 0 ? Text('+${formatPrice(opt.price)}') : null,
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
                  Text(_t.tr('customer.menu.quantity')),
                  Semantics(
                    label: _t.tr('common.decreaseQty'),
                    child: IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                    ),
                  ),
                  Text('$_qty'),
                  Semantics(
                    label: _t.tr('common.increaseQty'),
                    child: IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () => setState(() => _qty++),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '${_t.tr("common.total")}: ${formatPrice(_totalPrice)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: widget.onCancel,
                    child: Text(_t.tr('common.cancel')),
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
                    child: Text(_t.tr('customer.menu.addToCart')),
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

Map<String, dynamic> _parseMenu(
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
  try {
    final groupsRaw = await DeliverySupabase.client
        .from('menu_groups')
        .select('*, menu_items(*)')
        .eq('restaurant_id', restaurantId)
        .order('sort_order');
    final restRaw = await DeliverySupabase.client
        .from('restaurants')
        .select()
        .eq('id', restaurantId)
        .maybeSingle();
    if (restRaw == null) throw Exception('Restaurant not found: $restaurantId');
    return _parseMenu(
      Map<String, dynamic>.from(restRaw),
      List<dynamic>.from(groupsRaw as List),
    );
  } catch (e, st) {
    debugPrint('_menuProvider error for $restaurantId: $e\n$st');
    rethrow;
  }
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
  } catch (e) {
    debugPrint('restaurant_menu_screen popularMenuItemIdsProvider error: $e');
    return {};
  }
});
