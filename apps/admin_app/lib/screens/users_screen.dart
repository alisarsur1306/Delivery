import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final profilesProvider = FutureProvider.autoDispose((ref) async {
  final res = await DeliverySupabase.client
      .from('profiles')
      .select()
      .order('created_at', ascending: false);
  return (res as List)
      .map((e) => Profile.fromJson(e as Map<String, dynamic>))
      .toList();
});

const _roles = ['customer', 'partner', 'courier', 'admin'];

class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(profilesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('משתמשים')),
      body: async.when(
        data: (list) => list.isEmpty
            ? const EmptyState(
                title: 'אין משתמשים',
                subtitle: 'משתמשים יופיעו כאן לאחר הרשמה',
                icon: Icons.people,
              )
            : ListView.builder(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  return ListTile(
                    title: Text(p.fullName ?? p.id),
                    subtitle: Text('${p.role} · ${p.id.substring(0, 8)}'),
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
          message: 'שגיאה בטעינת המשתמשים',
          onRetry: () => ref.invalidate(profilesProvider),
        ),
      ),
    );
  }

  void _showEditSheet(BuildContext context, WidgetRef ref, Profile p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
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
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('שגיאה: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('עריכת משתמש', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Text(
            widget.profile.id.substring(0, 8),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'שם מלא'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: const InputDecoration(labelText: 'תפקיד'),
            items: _roles
                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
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
                child: const Text('ביטול'),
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
                    : const Text('שמור'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
