import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/profile_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/saved_addresses_provider.dart';

final _t = globalTranslationService;

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _saving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _initFields(Profile profile) {
    if (_initialized) return;
    _nameController.text = profile.fullName ?? '';
    _phoneController.text = profile.phone ?? '';
    _initialized = true;
  }

  Future<void> _save() async {
    final uid = currentUserId;
    if (uid == null) return;

    setState(() => _saving = true);
    try {
      await DeliverySupabase.client.from('profiles').update({
        'full_name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
      }).eq('id', uid);
      if (!mounted) return;
      ref.invalidate(profileProvider);
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('customer.profile.profileUpdated'),
          variant: SnackBarVariant.success,
        );
      }
    } catch (e) {
      debugPrint('Profile save error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('customer.profile.profileSaveError'),
          variant: SnackBarVariant.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    await DeliverySupabase.auth.signOut();
    if (mounted) context.go('/auth');
  }

  void _showAddressDialog(BuildContext context, {SavedAddress? existing}) {
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final isEdit = existing != null;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? _t.tr('customer.profile.editAddress') : _t.tr('customer.profile.newAddress')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              decoration: InputDecoration(
                labelText: _t.tr('customer.profile.addressLabel'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: addressCtrl,
              decoration: InputDecoration(
                labelText: _t.tr('customer.profile.fullAddress'),
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final uid = currentUserId;
              if (uid == null) return;
              final label = labelCtrl.text.trim();
              final address = addressCtrl.text.trim();
              if (label.isEmpty || address.isEmpty) return;
              final addresses = await ref.read(savedAddressesProvider.future);
              final duplicate = addresses.any((a) {
                if (isEdit && a.id == existing.id) return false;
                return a.label == label || a.address == address;
              });
              if (duplicate && ctx.mounted) {
                showCustomSnackBar(
                  ctx,
                  message: _t.tr('customer.profile.duplicateAddress'),
                  variant: SnackBarVariant.warning,
                );
                return;
              }
              if (isEdit) {
                await DeliverySupabase.client
                    .from('saved_addresses')
                    .update({
                      'label': label,
                      'address': address,
                    })
                    .eq('id', existing.id);
              } else {
                await DeliverySupabase.client.from('saved_addresses').insert({
                  'customer_id': uid,
                  'label': label,
                  'address': address,
                });
              }
              if (!ctx.mounted) return;
              ref.invalidate(savedAddressesProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isEdit ? _t.tr('customer.profile.update') : _t.tr('common.save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final email = DeliverySupabase.auth.currentUser?.email ?? '';
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(_t.tr('customer.profile.title'))),
      backgroundColor: scheme.surfaceContainerLowest,
      body: profileAsync.when(
        data: (profile) {
          if (profile != null) _initFields(profile);
          final initials = (profile?.fullName ?? email)
              .split(' ')
              .where((s) => s.isNotEmpty)
              .take(2)
              .map((s) => s[0].toUpperCase())
              .join();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(profileProvider);
              ref.invalidate(savedAddressesProvider);
              await Future.wait([
                ref.read(profileProvider.future).catchError((_) => null),
                ref.read(savedAddressesProvider.future).catchError((_) => <SavedAddress>[]),
              ]);
            },
            child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              DesignTokens.spacingLg,
              DesignTokens.spacingLg,
              DesignTokens.spacingLg,
              DesignTokens.spacing2Xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 48,
                    backgroundColor: scheme.primaryContainer,
                    child: Text(
                      initials.isEmpty ? '?' : initials,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingLg),
                // Email (read-only)
                Container(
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
                        _t.tr('customer.profile.email'),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingMd),
                // Full name
                Container(
                  padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    boxShadow: DesignTokens.cardShadow,
                  ),
                  child: TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: _t.tr('customer.profile.fullName'),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingMd),
                // Phone
                Container(
                  padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    boxShadow: DesignTokens.cardShadow,
                  ),
                  child: TextField(
                    controller: _phoneController,
                    decoration: InputDecoration(
                      labelText: _t.tr('customer.profile.phone'),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.phone_outlined),
                      hintText: '05X-XXXXXXX',
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingMd),
                // Dark mode toggle
                Container(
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
                        _t.tr('customer.profile.appearance'),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<ThemeMode>(
                        segments: [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text(_t.tr('customer.profile.system')),
                            icon: const Icon(Icons.settings_brightness),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text(_t.tr('customer.profile.light')),
                            icon: const Icon(Icons.light_mode),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text(_t.tr('customer.profile.dark')),
                            icon: const Icon(Icons.dark_mode),
                          ),
                        ],
                        selected: {ref.watch(themeModeProvider)},
                        onSelectionChanged: (selected) {
                          ref
                              .read(themeModeProvider.notifier)
                              .setMode(selected.first);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingMd),
                // Language
                Container(
                  padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    boxShadow: DesignTokens.cardShadow,
                  ),
                  child: Builder(builder: (context) {
                    final availableAsync = ref.watch(availableLocalesProvider);
                    return LanguagePicker(
                      currentLocale: ref.watch(localeProvider),
                      locales: availableAsync.value,
                      onLocaleChanged: (locale) {
                        ref.read(localeProvider.notifier).setLocale(locale);
                      },
                    );
                  }),
                ),
                const SizedBox(height: DesignTokens.spacingLg),
                // Save button
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_t.tr('customer.profile.saveChanges')),
                ),
                const SizedBox(height: DesignTokens.spacingLg),
                // Saved addresses
                Container(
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
                          Text(
                            _t.tr('customer.profile.savedAddresses'),
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(_t.tr('customer.profile.add')),
                            onPressed: () => _showAddressDialog(context),
                          ),
                        ],
                      ),
                      Builder(builder: (context) {
                        final addressesAsync = ref.watch(savedAddressesProvider);
                        return addressesAsync.when(
                          data: (addresses) {
                            if (addresses.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(_t.tr('customer.profile.noSavedAddresses')),
                              );
                            }
                            return Column(
                              children: addresses.map((a) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Semantics(
                                  label: a.isDefault ? _t.tr('customer.profile.defaultAddress') : _t.tr('customer.profile.setDefault'),
                                  child: IconButton(
                                    icon: Icon(
                                      a.isDefault ? Icons.star : Icons.star_outline,
                                      color: a.isDefault
                                          ? Theme.of(context).colorScheme.primary
                                          : Theme.of(context).colorScheme.onSurfaceVariant,
                                      size: 22,
                                    ),
                                    tooltip: a.isDefault ? _t.tr('customer.profile.isDefault') : _t.tr('customer.profile.setDefault'),
                                    onPressed: a.isDefault ? null : () async {
                                      await DeliverySupabase.client
                                          .from('saved_addresses')
                                          .update({'is_default': true})
                                          .eq('id', a.id);
                                      ref.invalidate(savedAddressesProvider);
                                    },
                                  ),
                                ),
                                title: Text(a.label),
                                subtitle: Text(a.address, maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 20),
                                      tooltip: _t.tr('customer.profile.edit'),
                                      onPressed: () => _showAddressDialog(context, existing: a),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20),
                                      tooltip: _t.tr('common.delete'),
                                      onPressed: () async {
                                        final confirmed = await showConfirmDialog(
                                          context,
                                          title: _t.tr('customer.profile.deleteAddress'),
                                          message: _t.tr('customer.profile.deleteAddressConfirm', args: {'label': a.label}),
                                          confirmLabel: _t.tr('common.delete'),
                                          isDestructive: true,
                                        );
                                        if (!confirmed) return;
                                        await DeliverySupabase.client
                                            .from('saved_addresses')
                                            .delete()
                                            .eq('id', a.id);
                                        ref.invalidate(savedAddressesProvider);
                                      },
                                    ),
                                  ],
                                ),
                              )).toList(),
                            );
                          },
                          loading: () => const Center(child: CircularProgressIndicator()),
                          error: (error, _) => Text(_t.tr('customer.profile.addressLoadError')),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingLg),
                // Logout button
                OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: Text(_t.tr('common.logout')),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    foregroundColor: scheme.error,
                    side: BorderSide(color: scheme.error),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    ),
                  ),
                ),
              ],
            ),
            ),
          );
        },
        loading: () => const ProfileSkeleton(),
        error: (e, _) => ErrorRetryState(
          message: _t.tr('customer.profile.loadError'),
          onRetry: () => ref.invalidate(profileProvider),
        ),
      ),
    );
  }
}
