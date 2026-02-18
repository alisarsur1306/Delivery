import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

final myRestaurantForMenuProvider = FutureProvider.autoDispose((ref) async {
  final uid = currentUserId;
  if (uid == null) return null;
  final res = await DeliverySupabase.client
      .from('restaurants')
      .select()
      .eq('partner_id', uid)
      .maybeSingle();
  if (res == null) return null;
  try {
    return Restaurant.fromJson(Map<String, dynamic>.from(res as Map));
  } catch (e) {
    debugPrint('partner restaurantProvider parse error: $e');
    return null;
  }
});

final menuGroupsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      restaurantId,
    ) async {
      final res = await DeliverySupabase.client
          .from('menu_groups')
          .select('*, menu_items(*)')
          .eq('restaurant_id', restaurantId)
          .order('sort_order');
      return (res as List).cast<Map<String, dynamic>>();
    });

class MenuEditorScreen extends ConsumerWidget {
  const MenuEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restAsync = ref.watch(myRestaurantForMenuProvider);
    return Scaffold(
      appBar: AppBar(title: Text(PartnerSettingsStrings.menu)),
      body: restAsync.when(
        data: (rest) {
          if (rest == null) {
            return Center(
              child: Text(_t.tr('partnerSettings.createRestaurantFirst')),
            );
          }
          final groupsAsync = ref.watch(menuGroupsProvider(rest.id));
          return groupsAsync.when(
            data: (groups) => ListView(
              padding: const EdgeInsetsDirectional.all(16),
              children: [
                for (final g in groups) ...[
                  ListTile(
                    title: Text(g['name'] as String? ?? ''),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          label: _t.tr('partnerMenu.addItem'),
                          child: IconButton(
                            // Task 2.3: add icons use primary color.
                            icon: Icon(Icons.add_circle_outline,
                                color: Theme.of(context).colorScheme.primary),
                            onPressed: () => _addItem(
                              context,
                              ref,
                              rest.id,
                              g['id']?.toString() ?? '',
                              categoryName: g['name']?.toString(),
                            ),
                          ),
                        ),
                        Semantics(
                          label: _t.tr('partnerMenu.deleteCategory'),
                          child: IconButton(
                            // Task 2.3: delete icons use error color.
                            icon: Icon(Icons.delete_outline,
                                color: Theme.of(context).colorScheme.error),
                            onPressed: () async {
                              final confirmed = await showConfirmDialog(
                                context,
                                title: _t.tr('partnerMenu.deleteCategoryTitle'),
                                message: _t.tr('partnerMenu.deleteCategoryConfirm', args: {'name': g['name']?.toString() ?? ''}),
                                confirmLabel: _t.tr('common.delete'),
                                isDestructive: true,
                              );
                              if (!confirmed) return;
                              try {
                                await DeliverySupabase.client
                                    .from('menu_groups')
                                    .delete()
                                    .eq('id', g['id']);
                                ref.invalidate(menuGroupsProvider(rest.id));
                              } catch (e) {
                                if (context.mounted) {
                                  showCustomSnackBar(
                                    context,
                                    message: _t.tr('partnerMenu.deleteCategoryError'),
                                    variant: SnackBarVariant.error,
                                    duration: const Duration(seconds: 3),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final item in (g['menu_items'] as List? ?? []))
                    _itemTile(
                      context,
                      ref,
                      rest.id,
                      g['id']?.toString() ?? '',
                      item as Map<String, dynamic>,
                    ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: Text(PartnerSettingsStrings.addCategory),
                  onPressed: () => _addGroup(context, ref, rest.id),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => ErrorRetryState(
              message: _t.tr('partnerMenu.loadMenuError'),
              onRetry: () => ref.invalidate(menuGroupsProvider(rest.id)),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('partnerMenu.loadMenuError'),
          onRetry: () => ref.invalidate(myRestaurantForMenuProvider),
        ),
      ),
    );
  }

  Widget _itemTile(
    BuildContext context,
    WidgetRef ref,
    String restaurantId,
    String groupId,
    Map<String, dynamic> item,
  ) {
    final isAvailable = item['is_available'] as bool? ?? true;
    final hasModifiers =
        item['modifiers'] != null &&
        (item['modifiers'] as Map?)?.isNotEmpty == true;
    return ListTile(
      onTap: () => _editItem(context, ref, restaurantId, groupId, item),
      title: Text(item['name'] as String? ?? ''),
      subtitle: Text(
        '${formatPrice((item['price'] as num?)?.toDouble() ?? 0)}${hasModifiers ? ' · ${_t.tr("customer.menu.modifiers")}' : ''}${isAvailable ? '' : ' · ${_t.tr("customer.menu.outOfStock")}'}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: isAvailable ? _t.tr('partnerMenu.hideItem') : _t.tr('partnerMenu.showItem'),
            child: IconButton(
              icon: Icon(isAvailable ? Icons.visibility : Icons.visibility_off),
              onPressed: () async {
                try {
                  await DeliverySupabase.client
                      .from('menu_items')
                      .update({'is_available': !isAvailable})
                      .eq('id', item['id']);
                  ref.invalidate(menuGroupsProvider(restaurantId));
                } catch (e) {
                  if (context.mounted) {
                    showCustomSnackBar(
                      context,
                      message: _t.tr('partnerMenu.availabilityError'),
                      variant: SnackBarVariant.error,
                      duration: const Duration(seconds: 3),
                    );
                  }
                }
              },
            ),
          ),
          Semantics(
            label: _t.tr('partnerMenu.deleteItem'),
            child: IconButton(
              // Task 2.3: delete icons use error color.
              icon: Icon(Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error),
              onPressed: () async {
                final confirmed = await showConfirmDialog(
                  context,
                  title: _t.tr('partnerMenu.deleteItemTitle'),
                  message: _t.tr('partnerMenu.deleteItemConfirm', args: {'name': item['name']?.toString() ?? ''}),
                  confirmLabel: _t.tr('common.delete'),
                  isDestructive: true,
                );
                if (!confirmed) return;
                try {
                  await DeliverySupabase.client
                      .from('menu_items')
                      .delete()
                      .eq('id', item['id']);
                  ref.invalidate(menuGroupsProvider(restaurantId));
                } catch (e) {
                  if (context.mounted) {
                    showCustomSnackBar(
                      context,
                      message: _t.tr('partnerMenu.deleteItemError'),
                      variant: SnackBarVariant.error,
                      duration: const Duration(seconds: 3),
                    );
                  }
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  void _editItem(
    BuildContext context,
    WidgetRef ref,
    String restaurantId,
    String groupId,
    Map<String, dynamic> item,
  ) {
    final nameCtrl = TextEditingController(
      text: item['name']?.toString() ?? '',
    );
    final priceCtrl = TextEditingController(
      text: (item['price'] as num?)?.toString() ?? '',
    );
    MenuItemModifiers modifiers = item['modifiers'] != null
        ? MenuItemModifiers.fromJson(
            Map<String, dynamic>.from(item['modifiers'] as Map),
          )
        : MenuItemModifiers(groups: []);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ModifierEditorSheet(
        itemId: item['id']?.toString() ?? '',
        nameCtrl: nameCtrl,
        priceCtrl: priceCtrl,
        initialModifiers: modifiers,
        onSave: (updatedModifiers) async {
          final n = nameCtrl.text.trim();
          final p = double.tryParse(priceCtrl.text) ?? 0;
          if (n.isEmpty) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(content: Text(_t.tr('partnerMenu.enterItemName'))),
            );
            return;
          }
          if (p <= 0) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(content: Text(_t.tr('partnerMenu.priceRequired'))),
            );
            return;
          }
          try {
            await DeliverySupabase.client
                .from('menu_items')
                .update({
                  'name': n,
                  'price': p,
                  'modifiers': updatedModifiers.groups.isEmpty
                      ? null
                      : updatedModifiers.toJson(),
                })
                .eq('id', item['id']);
            ref.invalidate(menuGroupsProvider(restaurantId));
            if (ctx.mounted) Navigator.pop(ctx);
          } catch (e) {
            if (ctx.mounted) {
              showCustomSnackBar(
                ctx,
                message: _t.tr('partnerMenu.updateItemError'),
                variant: SnackBarVariant.error,
                duration: const Duration(seconds: 3),
              );
            }
          }
        },
        onCancel: () => Navigator.pop(ctx),
      ),
    );
  }

  void _addGroup(BuildContext context, WidgetRef ref, String restaurantId) {
    final name = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(PartnerSettingsStrings.newCategory),
        content: TextField(
          controller: name,
          decoration: InputDecoration(
            labelText: PartnerSettingsStrings.name,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(PartnerSettingsStrings.cancel),
          ),
          FilledButton(
            onPressed: () async {
              final n = name.text.trim();
              if (n.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(_t.tr('partnerMenu.enterCategoryName'))),
                );
                return;
              }
              try {
                await DeliverySupabase.client.from('menu_groups').insert({
                  'restaurant_id': restaurantId,
                  'name': n,
                  'sort_order': 0,
                });
                ref.invalidate(menuGroupsProvider(restaurantId));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (ctx.mounted) {
                  showCustomSnackBar(
                    ctx,
                    message: _t.tr('partnerMenu.createCategoryError'),
                    variant: SnackBarVariant.error,
                    duration: const Duration(seconds: 3),
                  );
                }
              }
            },
            child: Text(PartnerSettingsStrings.add),
          ),
        ],
      ),
    );
  }

  void _addItem(
    BuildContext context,
    WidgetRef ref,
    String restaurantId,
    String groupId, {
    String? categoryName,
  }) {
    final name = TextEditingController();
    final price = TextEditingController();
    final description = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        // Task 3.5: show category name in dialog title when available.
        title: Text(
          categoryName != null && categoryName.isNotEmpty
              ? _t.tr('partnerMenu.newItemInCategory', args: {'category': categoryName})
              : PartnerSettingsStrings.newItem,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: PartnerSettingsStrings.name,
                ),
              ),
              TextField(
                controller: price,
                decoration: InputDecoration(
                  labelText: PartnerSettingsStrings.price,
                ),
                keyboardType: TextInputType.number,
              ),
              // Task 3.5: description field.
              TextField(
                controller: description,
                decoration: InputDecoration(
                  labelText: _t.tr('partnerMenu.descriptionOptional'),
                ),
                maxLines: 2,
                textInputAction: TextInputAction.done,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(PartnerSettingsStrings.cancel),
          ),
          FilledButton(
            onPressed: () async {
              final n = name.text.trim();
              final p = double.tryParse(price.text) ?? 0;
              final d = description.text.trim();
              if (n.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(_t.tr('partnerMenu.enterItemName'))),
                );
                return;
              }
              if (p <= 0) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(_t.tr('partnerMenu.priceRequired'))),
                );
                return;
              }
              try {
                await DeliverySupabase.client.from('menu_items').insert({
                  'group_id': groupId,
                  'name': n,
                  'price': p,
                  if (d.isNotEmpty) 'description': d,
                });
                ref.invalidate(menuGroupsProvider(restaurantId));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (ctx.mounted) {
                  showCustomSnackBar(
                    ctx,
                    message: _t.tr('partnerMenu.addItemError'),
                    variant: SnackBarVariant.error,
                    duration: const Duration(seconds: 3),
                  );
                }
              }
            },
            child: Text(PartnerSettingsStrings.add),
          ),
        ],
      ),
    );
  }
}

class _ModifierEditorSheet extends StatefulWidget {
  final String itemId;
  final TextEditingController nameCtrl;
  final TextEditingController priceCtrl;
  final MenuItemModifiers initialModifiers;
  final void Function(MenuItemModifiers) onSave;
  final VoidCallback onCancel;

  const _ModifierEditorSheet({
    required this.itemId,
    required this.nameCtrl,
    required this.priceCtrl,
    required this.initialModifiers,
    required this.onSave,
    required this.onCancel,
  });

  @override
  State<_ModifierEditorSheet> createState() => _ModifierEditorSheetState();
}

class _ModifierEditorSheetState extends State<_ModifierEditorSheet> {
  late List<ModifierGroup> _groups;
  // Task 2.2: track whether the modifier editor has unsaved changes.
  bool _modifiersDirty = false;

  @override
  void initState() {
    super.initState();
    _groups = widget.initialModifiers.groups.map((g) => _copyGroup(g)).toList();
  }

  ModifierGroup _copyGroup(ModifierGroup g) => ModifierGroup(
    id: g.id,
    name: g.name,
    min: g.min,
    max: g.max,
    options: g.options
        .map((o) => ModifierOption(id: o.id, name: o.name, price: o.price))
        .toList(),
  );

  void _addGroup() {
    final id = 'g_${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _modifiersDirty = true;
      _groups.add(
        ModifierGroup(id: id, name: _t.tr('partnerMenu.newGroup'), min: 0, max: 1, options: []),
      );
    });
  }

  void _removeGroup(int idx) {
    setState(() {
      _modifiersDirty = true;
      _groups.removeAt(idx);
    });
  }

  void _updateGroup(int idx, ModifierGroup g) {
    setState(() {
      _modifiersDirty = true;
      _groups[idx] = g;
    });
  }

  void _addOption(int groupIdx) {
    final g = _groups[groupIdx];
    final optId = 'o_${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _modifiersDirty = true;
      _groups[groupIdx] = ModifierGroup(
        id: g.id,
        name: g.name,
        min: g.min,
        max: g.max,
        options: [
          ...g.options,
          ModifierOption(id: optId, name: _t.tr('partnerMenu.option'), price: 0),
        ],
      );
    });
  }

  void _removeOption(int groupIdx, int optIdx) {
    final g = _groups[groupIdx];
    final opts = List<ModifierOption>.from(g.options)..removeAt(optIdx);
    setState(() {
      _modifiersDirty = true;
      _groups[groupIdx] = ModifierGroup(
        id: g.id,
        name: g.name,
        min: g.min,
        max: g.max,
        options: opts,
      );
    });
  }

  void _updateOption(int groupIdx, int optIdx, ModifierOption opt) {
    final g = _groups[groupIdx];
    final opts = List<ModifierOption>.from(g.options)..[optIdx] = opt;
    setState(() {
      _modifiersDirty = true;
      _groups[groupIdx] = ModifierGroup(
        id: g.id,
        name: g.name,
        min: g.min,
        max: g.max,
        options: opts,
      );
    });
  }

  // Task 2.2: show confirmation dialog if there are unsaved modifier changes.
  Future<void> _handleCancel() async {
    if (!_modifiersDirty) {
      widget.onCancel();
      return;
    }
    final discard = await showConfirmDialog(
      context,
      title: _t.tr('partner.unsavedChanges'),
      message: _t.tr('partner.unsavedChangesMessage'),
      confirmLabel: _t.tr('partner.discardChanges'),
      isDestructive: true,
    );
    if (discard && context.mounted) {
      widget.onCancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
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
              Text(_t.tr('partnerMenu.editItem'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: widget.nameCtrl,
                decoration: InputDecoration(labelText: _t.tr('partnerSettings.name')),
              ),
              TextField(
                controller: widget.priceCtrl,
                decoration: InputDecoration(labelText: _t.tr('partnerSettings.price')),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _t.tr('partnerMenu.modifiersAndOptions'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(_t.tr('partnerMenu.addGroup')),
                    onPressed: _addGroup,
                  ),
                ],
              ),
              for (int i = 0; i < _groups.length; i++) ...[
                _GroupEditor(
                  group: _groups[i],
                  onUpdate: (g) => _updateGroup(i, g),
                  onRemove: () => _removeGroup(i),
                  onAddOption: () => _addOption(i),
                  onRemoveOption: (optIdx) => _removeOption(i, optIdx),
                  onUpdateOption: (optIdx, opt) =>
                      _updateOption(i, optIdx, opt),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Task 2.2: use _handleCancel to guard unsaved changes.
                  TextButton(
                    onPressed: _handleCancel,
                    child: Text(_t.tr('common.cancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      // Task 2.2: reset dirty flag on save.
                      setState(() => _modifiersDirty = false);
                      widget.onSave(MenuItemModifiers(groups: _groups));
                    },
                    child: Text(_t.tr('common.save')),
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

class _GroupEditor extends StatefulWidget {
  final ModifierGroup group;
  final void Function(ModifierGroup) onUpdate;
  final VoidCallback onRemove;
  final VoidCallback onAddOption;
  final void Function(int) onRemoveOption;
  final void Function(int, ModifierOption) onUpdateOption;

  const _GroupEditor({
    required this.group,
    required this.onUpdate,
    required this.onRemove,
    required this.onAddOption,
    required this.onRemoveOption,
    required this.onUpdateOption,
  });

  @override
  State<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<_GroupEditor> {
  late TextEditingController _nameCtrl;
  late TextEditingController _minCtrl;
  late TextEditingController _maxCtrl;
  final List<TextEditingController> _optionNames = [];
  final List<TextEditingController> _optionPrices = [];

  @override
  void initState() {
    super.initState();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant _GroupEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.id != widget.group.id ||
        oldWidget.group.options.length != widget.group.options.length) {
      _syncControllers();
    }
  }

  void _syncControllers() {
    _nameCtrl = TextEditingController(text: widget.group.name);
    _minCtrl = TextEditingController(text: '${widget.group.min}');
    _maxCtrl = TextEditingController(text: '${widget.group.max}');
    for (final c in _optionNames) {
      c.dispose();
    }
    for (final c in _optionPrices) {
      c.dispose();
    }
    _optionNames.clear();
    _optionPrices.clear();
    for (final o in widget.group.options) {
      _optionNames.add(TextEditingController(text: o.name));
      _optionPrices.add(TextEditingController(text: '${o.price}'));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _minCtrl.dispose();
    _maxCtrl.dispose();
    for (final c in _optionNames) {
      c.dispose();
    }
    for (final c in _optionPrices) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final isNarrow = MediaQuery.sizeOf(context).width < 400;
    return Card(
      margin: const EdgeInsetsDirectional.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isNarrow) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.groupName')),
                      controller: _nameCtrl,
                      onChanged: (v) => widget.onUpdate(
                        ModifierGroup(
                          id: g.id,
                          name: v,
                          min: g.min,
                          max: g.max,
                          options: g.options,
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    label: _t.tr('partnerMenu.deleteModifierGroup'),
                    child: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: widget.onRemove,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.min')),
                      controller: _minCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => widget.onUpdate(
                        ModifierGroup(
                          id: g.id,
                          name: g.name,
                          min: int.tryParse(v) ?? 0,
                          max: g.max,
                          options: g.options,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.max')),
                      controller: _maxCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => widget.onUpdate(
                        ModifierGroup(
                          id: g.id,
                          name: g.name,
                          min: g.min,
                          max: int.tryParse(v) ?? 1,
                          options: g.options,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.groupName')),
                      controller: _nameCtrl,
                      onChanged: (v) => widget.onUpdate(
                        ModifierGroup(
                          id: g.id,
                          name: v,
                          min: g.min,
                          max: g.max,
                          options: g.options,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 60,
                    child: TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.min')),
                      controller: _minCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => widget.onUpdate(
                        ModifierGroup(
                          id: g.id,
                          name: g.name,
                          min: int.tryParse(v) ?? 0,
                          max: g.max,
                          options: g.options,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 60,
                    child: TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.max')),
                      controller: _maxCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => widget.onUpdate(
                        ModifierGroup(
                          id: g.id,
                          name: g.name,
                          min: g.min,
                          max: int.tryParse(v) ?? 1,
                          options: g.options,
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    label: _t.tr('partnerMenu.deleteModifierGroup'),
                    child: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: widget.onRemove,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            for (int j = 0; j < g.options.length; j++) ...[
              if (isNarrow)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      decoration: InputDecoration(labelText: _t.tr('partnerMenu.option')),
                      controller: _optionNames[j],
                      onChanged: (v) => widget.onUpdateOption(
                        j,
                        ModifierOption(
                          id: g.options[j].id,
                          name: v,
                          price: g.options[j].price,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: InputDecoration(
                              labelText: _t.tr('partnerSettings.price'),
                            ),
                            controller: _optionPrices[j],
                            keyboardType: TextInputType.number,
                            onChanged: (v) => widget.onUpdateOption(
                              j,
                              ModifierOption(
                                id: g.options[j].id,
                                name: g.options[j].name,
                                price: double.tryParse(v) ?? 0,
                              ),
                            ),
                          ),
                        ),
                        Semantics(
                          label: _t.tr('partnerMenu.removeOption'),
                          child: IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => widget.onRemoveOption(j),
                          ),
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
                        decoration: InputDecoration(labelText: _t.tr('partnerMenu.option')),
                        controller: _optionNames[j],
                        onChanged: (v) => widget.onUpdateOption(
                          j,
                          ModifierOption(
                            id: g.options[j].id,
                            name: v,
                            price: g.options[j].price,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 70,
                      child: TextField(
                        decoration: InputDecoration(labelText: _t.tr('partnerSettings.price')),
                        controller: _optionPrices[j],
                        keyboardType: TextInputType.number,
                        onChanged: (v) => widget.onUpdateOption(
                          j,
                          ModifierOption(
                            id: g.options[j].id,
                            name: g.options[j].name,
                            price: double.tryParse(v) ?? 0,
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      label: _t.tr('partnerMenu.removeOption'),
                      child: IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => widget.onRemoveOption(j),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 4),
            ],
            TextButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: Text(_t.tr('partnerMenu.addOption')),
              onPressed: widget.onAddOption,
            ),
          ],
        ),
      ),
    );
  }
}
