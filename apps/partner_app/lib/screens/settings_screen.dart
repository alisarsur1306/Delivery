import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../thermal_printer_service.dart';

final myRestaurantProvider = FutureProvider.autoDispose((ref) async {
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

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loading = false;

  Future<void> _createRestaurant() async {
    final uid = currentUserId;
    if (uid == null) return;
    setState(() => _loading = true);
    try {
      await DeliverySupabase.client.from('restaurants').insert({
        'name': 'My Restaurant',
        'partner_id': uid,
        'is_open': false,
      });
      ref.invalidate(myRestaurantProvider);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleOpen(Restaurant r) async {
    setState(() => _loading = true);
    try {
      await DeliverySupabase.client
          .from('restaurants')
          .update({'is_open': !r.isOpen})
          .eq('id', r.id);
      ref.invalidate(myRestaurantProvider);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _showPrinterDialog(BuildContext context) async {
    final address = await ThermalPrinterService.getPrinterAddress();
    String ip = '';
    int port = 9100;
    if (address != null) {
      final parts = address.split(':');
      ip = parts[0];
      if (parts.length > 1) port = int.tryParse(parts[1]) ?? 9100;
    }
    if (!context.mounted) return;
    final ipController = TextEditingController(text: ip);
    final portController = TextEditingController(text: port.toString());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(PartnerSettingsStrings.thermalPrinter),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ipController,
              decoration: const InputDecoration(
                labelText: PartnerSettingsStrings.ipAddress,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: portController,
              decoration: const InputDecoration(
                labelText: PartnerSettingsStrings.portDefault,
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(PartnerSettingsStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(PartnerSettingsStrings.save),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final p = int.tryParse(portController.text) ?? 9100;
      await ThermalPrinterService.setPrinter(ipController.text.trim(), p);
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(PartnerSettingsStrings.printerSaved)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myRestaurantProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(PartnerSettingsStrings.settings)),
      body: async.when(
        data: (r) {
          if (r == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(PartnerSettingsStrings.createRestaurantPrompt),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _loading ? null : _createRestaurant,
                    child: const Text(PartnerSettingsStrings.createRestaurant),
                  ),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SwitchListTile(
                title: Text(
                  r.isOpen
                      ? PartnerSettingsStrings.open
                      : PartnerSettingsStrings.closed,
                ),
                subtitle: const Text(PartnerSettingsStrings.storeAvailability),
                value: r.isOpen,
                onChanged: _loading ? null : (_) => _toggleOpen(r),
              ),
              const Divider(),
              ListTile(
                title: const Text(PartnerSettingsStrings.thermalPrinter),
                subtitle: const Text(PartnerSettingsStrings.networkPrinterIp),
                trailing: const Icon(Icons.print),
                onTap: () => _showPrinterDialog(context),
              ),
              const Divider(),
              Semantics(
                label: 'הצהרת נגישות',
                child: ListTile(
                  leading: const Icon(Icons.accessibility_new),
                  title: const Text('הצהרת נגישות'),
                  onTap: () => context.push('/accessibility'),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: 'שגיאה בטעינת ההגדרות',
          onRetry: () => ref.invalidate(myRestaurantProvider),
        ),
      ),
    );
  }
}
