import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

final adminRestaurantsProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('restaurants')
      .select('*, profiles!partner_id(id, full_name)')
      .order('name');
  return (res as List)
      .map(
        (e) => (
          restaurant: Restaurant.fromJson(_extractRestaurant(e)),
          partnerName: _partnerName(e),
        ),
      )
      .toList();
});

Map<String, dynamic> _extractRestaurant(Map<String, dynamic> e) {
  final m = Map<String, dynamic>.from(e);
  m.remove('profiles');
  return m;
}

String _partnerName(Map<String, dynamic> e) {
  final p = e['profiles'];
  if (p == null) return '';
  if (p is Map) {
    return (p['full_name'] as String?) ??
        (p['id'] as String? ?? '').toString().substring(0, 8);
  }
  return '';
}

final partnerProfilesProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('profiles')
      .select('id, full_name')
      .eq('role', 'partner')
      .order('full_name');
  return (res as List).cast<Map<String, dynamic>>();
});

class RestaurantsScreen extends ConsumerWidget {
  const RestaurantsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminRestaurantsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_t.tr('admin.restaurants'))),
      body: async.when(
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              title: _t.tr('admin.noRestaurants'),
              subtitle: _t.tr('admin.restaurantsWillAppear'),
              icon: Icons.restaurant,
            );
          }
          return ListView.builder(
            padding: const EdgeInsetsDirectional.all(16),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final entry = list[i];
              final r = entry.restaurant;
              return Card(
                margin: const EdgeInsetsDirectional.only(bottom: 8),
                child: ListTile(
                  title: Text(r.name),
                  subtitle: Text(
                    '${r.address ?? ''}\n${entry.partnerName.isNotEmpty ? "${_t.tr("admin.users")}: ${entry.partnerName}" : ""} · ${r.isOpen ? _t.tr("admin.open") : _t.tr("common.close")}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                  ),
                  onTap: () => _showEditSheet(context, ref, r),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('admin.loadRestaurantsError'),
          onRetry: () => ref.invalidate(adminRestaurantsProvider),
        ),
      ),
      floatingActionButton: Semantics(
        label: _t.tr('admin.restaurants'),
        child: FloatingActionButton(
          onPressed: () => _showAddSheet(context, ref),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  void _showEditSheet(BuildContext context, WidgetRef ref, Restaurant r) {
    _RestaurantEditSheet.show(context, ref, restaurant: r);
  }

  void _showAddSheet(BuildContext context, WidgetRef ref) {
    _RestaurantEditSheet.show(context, ref);
  }
}

class _RestaurantEditSheet extends StatefulWidget {
  final Restaurant? restaurant;

  const _RestaurantEditSheet({this.restaurant});

  static void show(
    BuildContext context,
    WidgetRef ref, {
    Restaurant? restaurant,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        expand: false,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: EdgeInsetsDirectional.fromSTEB(
            16,
            16,
            16,
            16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: _RestaurantEditSheet(restaurant: restaurant),
        ),
      ),
    );
  }

  @override
  State<_RestaurantEditSheet> createState() => _RestaurantEditSheetState();
}

class _RestaurantEditSheetState extends State<_RestaurantEditSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _latCtrl;
  late TextEditingController _lngCtrl;
  late TextEditingController _prepCtrl;
  late TextEditingController _radiusCtrl;
  String? _partnerId;
  bool _isOpen = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final r = widget.restaurant;
    _nameCtrl = TextEditingController(text: r?.name ?? '');
    _addressCtrl = TextEditingController(text: r?.address ?? '');
    _latCtrl = TextEditingController(text: r?.lat?.toString() ?? '');
    _lngCtrl = TextEditingController(text: r?.lng?.toString() ?? '');
    _prepCtrl = TextEditingController(
      text: (r?.prepSpeedMinutes ?? 30).toString(),
    );
    _radiusCtrl = TextEditingController(
      text: r?.deliveryRadiusKm?.toString() ?? '',
    );
    _partnerId = r?.partnerId;
    _isOpen = r?.isOpen ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _prepCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(WidgetRef ref) async {
    if (_nameCtrl.text.trim().isEmpty) return;
    String? partnerId = _partnerId ?? widget.restaurant?.partnerId;
    if (partnerId == null && widget.restaurant == null) {
      final partners = ref.read(partnerProfilesProvider).value;
      partnerId = partners?.isNotEmpty == true
          ? partners!.first['id']?.toString()
          : null;
    }
    if (partnerId == null && widget.restaurant == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_t.tr('admin.noUsers'))));
      return;
    }
    setState(() => _saving = true);
    try {
      final data = {
        'name': _nameCtrl.text.trim(),
        'address': _addressCtrl.text.trim().isEmpty
            ? null
            : _addressCtrl.text.trim(),
        'lat': double.tryParse(_latCtrl.text),
        'lng': double.tryParse(_lngCtrl.text),
        'is_open': _isOpen,
        'prep_speed_minutes': int.tryParse(_prepCtrl.text) ?? 30,
        'delivery_radius_km': double.tryParse(_radiusCtrl.text),
        // ignore: use_null_aware_elements - omit key when no partner (API expects absent key)
        if (partnerId != null) 'partner_id': partnerId,
      };
      if (widget.restaurant != null) {
        await DeliverySupabase.client
            .from('restaurants')
            .update(data)
            .eq('id', widget.restaurant!.id);
      } else {
        await DeliverySupabase.client.from('restaurants').insert(data);
      }
      if (mounted) {
        ref.invalidate(adminRestaurantsProvider);
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error saving restaurant: $e');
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
    return Consumer(
      builder: (context, ref, _) {
        final partnersAsync = ref.watch(partnerProfilesProvider);
        return Column(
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
              widget.restaurant != null
                  ? AdminStrings.editRestaurant
                  : AdminStrings.addRestaurant,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: AdminStrings.restaurantName),
            ),
            TextField(
              controller: _addressCtrl,
              decoration: InputDecoration(labelText: AdminStrings.address),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _latCtrl,
                    decoration: const InputDecoration(labelText: 'Lat'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _lngCtrl,
                    decoration: const InputDecoration(labelText: 'Lng'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              title: Text(_t.tr('admin.open')),
              value: _isOpen,
              onChanged: (v) => setState(() => _isOpen = v),
            ),
            TextField(
              controller: _prepCtrl,
              decoration: InputDecoration(labelText: AdminStrings.prepTime),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: _radiusCtrl,
              decoration: InputDecoration(labelText: AdminStrings.deliveryRadius),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 8),
            partnersAsync.when(
              data: (partners) {
                if (partners.isEmpty) {
                  return Text(_t.tr('admin.noUsers'));
                }
                return DropdownButtonFormField<String?>(
                  initialValue:
                      _partnerId ??
                      (widget.restaurant?.partnerId ??
                          (partners.isNotEmpty
                              ? partners.first['id']?.toString()
                              : null)),
                  decoration: InputDecoration(labelText: _t.tr('admin.users')),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(_t.tr('admin.all')),
                    ),
                    ...partners.map((p) {
                      final id = p['id']?.toString();
                      final name =
                          p['full_name'] as String? ??
                          id?.substring(0, 8) ??
                          '';
                      return DropdownMenuItem(value: id, child: Text(name));
                    }),
                  ],
                  onChanged: (v) => setState(() => _partnerId = v),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (error, stackTrace) => Text(_t.tr('admin.loadRestaurantsError')),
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
                  onPressed: _saving ? null : () => _save(ref),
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
        );
      },
    );
  }
}
