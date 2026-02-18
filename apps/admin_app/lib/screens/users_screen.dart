import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

final profilesProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('profiles')
      .select('id, full_name, avatar_url, role, phone, referral_code, email, created_at')
      .order('created_at', ascending: false);
  return (res as List)
      .map((e) => Profile.fromJson(e as Map<String, dynamic>))
      .toList();
});

/// Maps an English role key to its localised Hebrew label.
String _roleLabel(String role) {
  switch (role) {
    case 'customer':
      return _t.tr('admin.roleCustomer');
    case 'courier':
      return _t.tr('admin.roleCourier');
    case 'partner':
      return _t.tr('admin.rolePartner');
    case 'admin':
      return _t.tr('admin.roleAdmin');
    default:
      return role;
  }
}

final adminUserSearchProvider = StateProvider<String>((ref) => '');
final adminUserRoleFilterProvider = StateProvider<String?>((ref) => null);

final filteredProfilesProvider = Provider.autoDispose<List<Profile>>((ref) {
  final async = ref.watch(profilesProvider);
  final query = ref.watch(adminUserSearchProvider).trim().toLowerCase();
  final role = ref.watch(adminUserRoleFilterProvider);
  return async.when(
    data: (list) {
      var filtered = list;
      if (role != null && role.isNotEmpty) {
        filtered = filtered.where((p) => p.role == role).toList();
      }
      if (query.isNotEmpty) {
        filtered = filtered.where((p) {
          final name = (p.fullName ?? '').toLowerCase();
          final id = p.id.toLowerCase();
          final phone = (p.phone ?? '').toLowerCase();
          final email = (p.email ?? '').toLowerCase();
          return name.contains(query) ||
              id.contains(query) ||
              phone.contains(query) ||
              email.contains(query);
        }).toList();
      }
      return filtered;
    },
    loading: () => [],
    error: (e, s) => [],
  );
});

const _roles = ['customer', 'partner', 'courier', 'admin'];

class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(filteredProfilesProvider);
    final async = ref.watch(profilesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_t.tr('admin.users')),
        actions: [
          DropdownButton<String?>(
            value: ref.watch(adminUserRoleFilterProvider),
            hint: Text(_t.tr('admin.role')),
            items: [
              DropdownMenuItem(value: null, child: Text(_t.tr('admin.all'))),
              ..._roles.map(
                (r) => DropdownMenuItem(value: r, child: Text(_roleLabel(r))),
              ),
            ],
            onChanged: (v) =>
                ref.read(adminUserRoleFilterProvider.notifier).state = v,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(8),
            child: TextField(
              decoration: InputDecoration(
                labelText: _t.tr('admin.searchByNameOrEmail'),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (v) =>
                  ref.read(adminUserSearchProvider.notifier).state = v,
            ),
          ),
          Expanded(
            child: async.when(
              data: (_) => list.isEmpty
                  ? EmptyState(
                      title: _t.tr('admin.noUsers'),
                      subtitle: _t.tr('admin.usersWillAppear'),
                      icon: Icons.people,
                    )
                  : ListView.builder(
                      padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 16),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final p = list[i];
                        return ListTile(
                          title: Text(p.fullName ?? p.id),
                          subtitle: Text('${_roleLabel(p.role)} · ${p.id.substring(0, 8)}'),
                          trailing: Icon(
                            Directionality.of(context) == TextDirection.rtl
                                ? Icons.chevron_left
                                : Icons.chevron_right,
                          ),
                          onTap: () => _showEditSheet(context, ref, p),
                        );
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => ErrorRetryState(
                message: _t.tr('admin.loadUsersError'),
                onRetry: () => ref.invalidate(profilesProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditSheet(BuildContext context, WidgetRef ref, Profile p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsetsDirectional.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _UserEditSheet(
          profile: p,
          onSaved: () => ref.invalidate(profilesProvider),
        ),
      ),
    );
  }
}

class _UserEditSheet extends StatefulWidget {
  final Profile profile;
  final VoidCallback onSaved;

  const _UserEditSheet({required this.profile, required this.onSaved});

  @override
  State<_UserEditSheet> createState() => _UserEditSheetState();
}

class _UserEditSheetState extends State<_UserEditSheet> {
  late TextEditingController _nameCtrl;
  late String _role;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.profile.fullName ?? '');
    _role = widget.profile.role;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.profile.role == 'partner' && _role != 'partner') {
      final restaurantsRes = await DeliverySupabase.client
          .from('restaurants')
          .select('id')
          .eq('partner_id', widget.profile.id);
      final hasRestaurant = (restaurantsRes as List).isNotEmpty;
      if (hasRestaurant && mounted) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(_t.tr('admin.updateStatus')),
            content: Text(_t.tr('admin.assignCourierPrompt')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(_t.tr('common.cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(_t.tr('common.confirm')),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }
    setState(() => _saving = true);
    try {
      await DeliverySupabase.client
          .from('profiles')
          .update({
            'full_name': _nameCtrl.text.trim().isEmpty
                ? null
                : _nameCtrl.text.trim(),
            'role': _role,
          })
          .eq('id', widget.profile.id);
      if (mounted) {
        widget.onSaved();
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error saving user: $e');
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
    return Padding(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(AdminStrings.editUser, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Text(
            widget.profile.id.substring(0, 8),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(labelText: AdminStrings.fullName),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: InputDecoration(labelText: _t.tr('admin.role')),
            items: _roles
                .map(
                  (r) => DropdownMenuItem(value: r, child: Text(_roleLabel(r))),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _role = v);
            },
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
                onPressed: _saving ? null : _save,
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
      ),
    );
  }
}
