import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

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
  } catch (_) {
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
      appBar: AppBar(title: const Text(PartnerSettingsStrings.menu)),
      body: restAsync.when(
        data: (rest) {
          if (rest == null)
            return const Center(
              child: Text(PartnerSettingsStrings.createRestaurantFirst),
            );
          final groupsAsync = ref.watch(menuGroupsProvider(rest.id));
          return groupsAsync.when(
            data: (groups) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final g in groups) ...[
                  ListTile(
                    title: Text(g['name'] as String? ?? ''),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          label: 'הוסף מנה',
                          child: IconButton(
                            icon: const Icon(Icons.add),
                            onPressed: () => _addItem(
                              context,
                              ref,
                              rest.id,
                              g['id']?.toString() ?? '',
                            ),
                          ),
                        ),
                        Semantics(
                          label: 'מחק קטגוריה',
                          child: IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () async {
                              await DeliverySupabase.client
                                  .from('menu_groups')
                                  .delete()
                                  .eq('id', g['id']);
                              ref.invalidate(menuGroupsProvider(rest.id));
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
                  label: const Text(PartnerSettingsStrings.addCategory),
                  onPressed: () => _addGroup(context, ref, rest.id),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => ErrorRetryState(
              message: 'שגיאה בטעינת התפריט',
              onRetry: () => ref.invalidate(menuGroupsProvider(rest.id)),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת התפריט',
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
        '${item['price']} ₪${hasModifiers ? ' · תוספות' : ''}${isAvailable ? '' : ' · אזל'}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: isAvailable ? 'הסתר מנה מתפריט' : 'הצג מנה בתפריט',
            child: IconButton(
              icon: Icon(isAvailable ? Icons.visibility : Icons.visibility_off),
              onPressed: () async {
                await DeliverySupabase.client
                    .from('menu_items')
                    .update({'is_available': !isAvailable})
                    .eq('id', item['id']);
                ref.invalidate(menuGroupsProvider(restaurantId));
              },
            ),
          ),
          Semantics(
            label: 'מחק מנה',
            child: IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () async {
                await DeliverySupabase.client
                    .from('menu_items')
                    .delete()
                    .eq('id', item['id']);
                ref.invalidate(menuGroupsProvider(restaurantId));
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
          await DeliverySupabase.client
              .from('menu_items')
              .update({
                'name': nameCtrl.text,
                'price': double.tryParse(priceCtrl.text) ?? 0,
                'modifiers': updatedModifiers.groups.isEmpty
                    ? null
                    : updatedModifiers.toJson(),
              })
              .eq('id', item['id']);
          ref.invalidate(menuGroupsProvider(restaurantId));
          if (ctx.mounted) Navigator.pop(ctx);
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
        title: const Text(PartnerSettingsStrings.newCategory),
        content: TextField(
          controller: name,
          decoration: const InputDecoration(
            labelText: PartnerSettingsStrings.name,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(PartnerSettingsStrings.cancel),
          ),
          FilledButton(
            onPressed: () async {
              await DeliverySupabase.client.from('menu_groups').insert({
                'restaurant_id': restaurantId,
                'name': name.text,
                'sort_order': 0,
              });
              ref.invalidate(menuGroupsProvider(restaurantId));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text(PartnerSettingsStrings.add),
          ),
        ],
      ),
    );
  }

  void _addItem(
    BuildContext context,
    WidgetRef ref,
    String restaurantId,
    String groupId,
  ) {
    final name = TextEditingController();
    final price = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(PartnerSettingsStrings.newItem),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: PartnerSettingsStrings.name,
              ),
            ),
            TextField(
              controller: price,
              decoration: const InputDecoration(
                labelText: PartnerSettingsStrings.price,
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(PartnerSettingsStrings.cancel),
          ),
          FilledButton(
            onPressed: () async {
              await DeliverySupabase.client.from('menu_items').insert({
                'group_id': groupId,
                'name': name.text,
                'price': double.tryParse(price.text) ?? 0,
              });
              ref.invalidate(menuGroupsProvider(restaurantId));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text(PartnerSettingsStrings.add),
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
      _groups.add(
        ModifierGroup(id: id, name: 'קבוצה חדשה', min: 0, max: 1, options: []),
      );
    });
  }

  void _removeGroup(int idx) {
    setState(() => _groups.removeAt(idx));
  }

  void _updateGroup(int idx, ModifierGroup g) {
    setState(() => _groups[idx] = g);
  }

  void _addOption(int groupIdx) {
    final g = _groups[groupIdx];
    final optId = 'o_${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _groups[groupIdx] = ModifierGroup(
        id: g.id,
        name: g.name,
        min: g.min,
        max: g.max,
        options: [
          ...g.options,
          ModifierOption(id: optId, name: 'אופציה', price: 0),
        ],
      );
    });
  }

  void _removeOption(int groupIdx, int optIdx) {
    final g = _groups[groupIdx];
    final opts = List<ModifierOption>.from(g.options)..removeAt(optIdx);
    setState(() {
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
      _groups[groupIdx] = ModifierGroup(
        id: g.id,
        name: g.name,
        min: g.min,
        max: g.max,
        options: opts,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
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
              Text('עריכת מנה', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: widget.nameCtrl,
                decoration: const InputDecoration(labelText: 'שם'),
              ),
              TextField(
                controller: widget.priceCtrl,
                decoration: const InputDecoration(labelText: 'מחיר'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'תוספות ואופציות',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('הוסף קבוצה'),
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
                  TextButton(
                    onPressed: widget.onCancel,
                    child: const Text('ביטול'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () =>
                        widget.onSave(MenuItemModifiers(groups: _groups)),
                    child: const Text('שמור'),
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
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isNarrow) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(labelText: 'שם קבוצה'),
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
                    label: 'מחק קבוצת תוספות',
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
                      decoration: const InputDecoration(labelText: 'מינ'),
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
                      decoration: const InputDecoration(labelText: 'מקס'),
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
                      decoration: const InputDecoration(labelText: 'שם קבוצה'),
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
                      decoration: const InputDecoration(labelText: 'מינ'),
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
                      decoration: const InputDecoration(labelText: 'מקס'),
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
                    label: 'מחק קבוצת תוספות',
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
                      decoration: const InputDecoration(labelText: 'אופציה'),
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
                            decoration: const InputDecoration(
                              labelText: 'מחיר',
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
                          label: 'הסר אופציה',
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
                        decoration: const InputDecoration(labelText: 'אופציה'),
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
                        decoration: const InputDecoration(labelText: 'מחיר'),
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
                      label: 'הסר אופציה',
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
              label: const Text('הוסף אופציה'),
              onPressed: widget.onAddOption,
            ),
          ],
        ),
      ),
    );
  }
}
