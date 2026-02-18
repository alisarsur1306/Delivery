import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../thermal_printer_service.dart';

final _t = globalTranslationService;

const _keyAutoPrint = 'partner_auto_print';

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
  } catch (e) {
    debugPrint('partner myRestaurantProvider parse error: $e');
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
  bool _autoPrint = false;

  @override
  void initState() {
    super.initState();
    _loadAutoPrint();
  }

  Future<void> _loadAutoPrint() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _autoPrint = prefs.getBool(_keyAutoPrint) ?? false);
    }
  }

  Future<void> _setAutoPrint(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoPrint, value);
    if (mounted) {
      setState(() => _autoPrint = value);
    }
  }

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
    } catch (e) {
      debugPrint('_createRestaurant error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('partnerSettings.createError'),
          variant: SnackBarVariant.error,
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  bool _togglingOpen = false;

  Future<void> _toggleOpen(Restaurant r) async {
    setState(() => _togglingOpen = true);
    try {
      await DeliverySupabase.client
          .from('restaurants')
          .update({'is_open': !r.isOpen})
          .eq('id', r.id);
      ref.invalidate(myRestaurantProvider);
      if (mounted) {
        showCustomSnackBar(
          context,
          message: !r.isOpen ? _t.tr('partnerSettings.restaurantOpened') : _t.tr('partnerSettings.restaurantClosed'),
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      debugPrint('_toggleOpen error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('partnerSettings.toggleError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    }
    if (mounted) setState(() => _togglingOpen = false);
  }

  Future<void> _showOpeningHoursDialog(BuildContext context, Restaurant r) async {
    // Build initial state from existing hours
    final hours = <int, _DayHours>{};
    for (int d = 0; d < 7; d++) {
      final existing = r.openingHours?['$d'];
      hours[d] = _DayHours(
        enabled: existing != null,
        open: existing?['open'] ?? '09:00',
        close: existing?['close'] ?? '22:00',
      );
    }
    final result = await showModalBottomSheet<Map<int, _DayHours>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _OpeningHoursSheet(initial: hours),
    );
    if (result == null || !context.mounted) return;
    // Convert to JSONB format
    final jsonHours = <String, dynamic>{};
    for (final entry in result.entries) {
      final dh = entry.value;
      if (dh.enabled) {
        jsonHours['${entry.key}'] = {'open': dh.open, 'close': dh.close};
      }
    }
    setState(() => _loading = true);
    try {
      await DeliverySupabase.client
          .from('restaurants')
          .update({'opening_hours': jsonHours.isEmpty ? null : jsonHours})
          .eq('id', r.id);
      ref.invalidate(myRestaurantProvider);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('partnerSettings.openingHoursSaved'),
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      debugPrint('_showOpeningHoursDialog save error: $e');
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('partnerSettings.openingHoursSaveError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  // Task 3.6: printer dialog with test button and configured IP in subtitle.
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
    bool testLoading = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(PartnerSettingsStrings.thermalPrinter),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ipController,
                decoration: InputDecoration(
                  labelText: PartnerSettingsStrings.ipAddress,
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: portController,
                decoration: InputDecoration(
                  labelText: PartnerSettingsStrings.portDefault,
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              // Task 3.6: Test Print button.
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: testLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.print_outlined),
                  label: Text(_t.tr('partnerSettings.testPrint')),
                  onPressed: testLoading
                      ? null
                      : () async {
                          setDialogState(() => testLoading = true);
                          // Save current values first so test uses them.
                          final testIp = ipController.text.trim();
                          final testPort = int.tryParse(portController.text) ?? 9100;
                          if (testIp.isNotEmpty) {
                            await ThermalPrinterService.setPrinter(testIp, testPort);
                          }
                          final ok = await ThermalPrinterService.printTestPage();
                          setDialogState(() => testLoading = false);
                          if (ctx.mounted) {
                            showCustomSnackBar(
                              ctx,
                              message: ok
                                  ? _t.tr('partnerSettings.testPrintSuccess')
                                  : _t.tr('partnerSettings.testPrintFailed'),
                              variant: ok ? SnackBarVariant.success : SnackBarVariant.error,
                              duration: const Duration(seconds: 3),
                            );
                          }
                        },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(PartnerSettingsStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(PartnerSettingsStrings.save),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && context.mounted) {
      final p = int.tryParse(portController.text) ?? 9100;
      await ThermalPrinterService.setPrinter(ipController.text.trim(), p);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          message: PartnerSettingsStrings.printerSaved,
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  // Task 3.8: show editable restaurant details bottom sheet.
  Future<void> _showEditRestaurantDialog(BuildContext context, Restaurant r) async {
    final nameCtrl = TextEditingController(text: r.name);
    final addressCtrl = TextEditingController(text: r.address ?? '');
    bool saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsetsDirectional.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsetsDirectional.only(bottom: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  _t.tr('partnerSettings.editRestaurantDetails'),
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: _t.tr('partnerSettings.restaurantName'),
                  ),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressCtrl,
                  decoration: InputDecoration(
                    labelText: _t.tr('partnerSettings.restaurantAddress'),
                  ),
                  textInputAction: TextInputAction.done,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: saving ? null : () => Navigator.pop(ctx),
                      child: Text(_t.tr('common.cancel')),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final n = nameCtrl.text.trim();
                              if (n.isEmpty) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(_t.tr('partnerSettings.restaurantNameRequired'))),
                                );
                                return;
                              }
                              setSheetState(() => saving = true);
                              try {
                                await DeliverySupabase.client
                                    .from('restaurants')
                                    .update({
                                      'name': n,
                                      'address': addressCtrl.text.trim().isEmpty
                                          ? null
                                          : addressCtrl.text.trim(),
                                    })
                                    .eq('id', r.id);
                                ref.invalidate(myRestaurantProvider);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (context.mounted) {
                                  showCustomSnackBar(
                                    context,
                                    message: _t.tr('partnerSettings.restaurantDetailsSaved'),
                                    variant: SnackBarVariant.success,
                                    duration: const Duration(seconds: 2),
                                  );
                                }
                              } catch (e) {
                                debugPrint('_showEditRestaurantDialog save error: $e');
                                setSheetState(() => saving = false);
                                if (ctx.mounted) {
                                  showCustomSnackBar(
                                    ctx,
                                    message: _t.tr('partnerSettings.restaurantDetailsSaveError'),
                                    variant: SnackBarVariant.error,
                                    duration: const Duration(seconds: 3),
                                  );
                                }
                              }
                            },
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_t.tr('common.save')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myRestaurantProvider);
    return Scaffold(
      appBar: AppBar(title: Text(PartnerSettingsStrings.settings)),
      body: async.when(
        data: (r) {
          if (r == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(PartnerSettingsStrings.createRestaurantPrompt),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _loading ? null : _createRestaurant,
                    child: Text(PartnerSettingsStrings.createRestaurant),
                  ),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsetsDirectional.all(16),
            children: [
              // Task 3.8: editable restaurant details tile.
              ListTile(
                leading: const Icon(Icons.store),
                title: Text(r.name),
                subtitle: Text(
                  (r.address != null && r.address!.isNotEmpty)
                      ? r.address!
                      : _t.tr('partnerSettings.tapToEdit'),
                ),
                trailing: const Icon(Icons.edit),
                onTap: () => _showEditRestaurantDialog(context, r),
              ),
              const Divider(),
              SwitchListTile(
                title: Text(
                  r.isOpen
                      ? PartnerSettingsStrings.open
                      : PartnerSettingsStrings.closed,
                ),
                subtitle: Text(PartnerSettingsStrings.storeAvailability),
                secondary: _togglingOpen
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                value: r.isOpen,
                onChanged: (_loading || _togglingOpen) ? null : (_) => _toggleOpen(r),
              ),
              const Divider(),
              ListTile(
                title: Text(_t.tr('partnerSettings.openingHours')),
                subtitle: Text(
                  r.openingHours != null && r.openingHours!.isNotEmpty
                      ? _t.tr('partnerSettings.daysConfigured', args: {'count': '${r.openingHours!.length}'})
                      : _t.tr('partnerSettings.notConfigured'),
                ),
                trailing: const Icon(Icons.schedule),
                onTap: () => _showOpeningHoursDialog(context, r),
              ),
              const Divider(),
              // Task 3.6: printer tile shows configured IP (or "Not configured").
              _PrinterListTile(
                onTap: () => _showPrinterDialog(context),
              ),
              const Divider(),
              // Task 2.5: auto-print toggle.
              SwitchListTile(
                title: Text(_t.tr('partnerSettings.autoPrint')),
                subtitle: Text(_t.tr('partnerSettings.autoPrintSubtitle')),
                value: _autoPrint,
                onChanged: _setAutoPrint,
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 8),
                child: LanguagePicker(
                  currentLocale: ref.watch(localeProvider),
                  locales: ref.watch(availableLocalesProvider).value,
                  onLocaleChanged: (locale) {
                    ref.read(localeProvider.notifier).setLocale(locale);
                  },
                ),
              ),
              const Divider(),
              Semantics(
                label: _t.tr('common.accessibilityStatement'),
                child: ListTile(
                  leading: const Icon(Icons.accessibility_new),
                  title: Text(_t.tr('common.accessibilityStatement')),
                  onTap: () => context.push('/accessibility'),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ErrorRetryState(
          message: _t.tr('partnerSettings.loadError'),
          onRetry: () => ref.invalidate(myRestaurantProvider),
        ),
      ),
    );
  }
}

/// Task 3.6: Printer tile that asynchronously shows the configured IP as subtitle.
class _PrinterListTile extends StatefulWidget {
  const _PrinterListTile({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_PrinterListTile> createState() => _PrinterListTileState();
}

class _PrinterListTileState extends State<_PrinterListTile> {
  String? _printerAddress;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadAddress();
  }

  Future<void> _loadAddress() async {
    final address = await ThermalPrinterService.getPrinterAddress();
    if (mounted) {
      setState(() {
        _printerAddress = address;
        _loaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = !_loaded
        ? null
        : (_printerAddress != null && _printerAddress!.isNotEmpty)
            ? _printerAddress!
            : _t.tr('partnerSettings.printerNotConfigured');
    return ListTile(
      title: Text(PartnerSettingsStrings.thermalPrinter),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: const Icon(Icons.print),
      onTap: () async {
        widget.onTap();
        // Refresh subtitle after dialog closes.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        _loadAddress();
      },
    );
  }
}

class _DayHours {
  bool enabled;
  String open;
  String close;
  _DayHours({required this.enabled, required this.open, required this.close});
}

class _OpeningHoursSheet extends StatefulWidget {
  final Map<int, _DayHours> initial;
  const _OpeningHoursSheet({required this.initial});

  @override
  State<_OpeningHoursSheet> createState() => _OpeningHoursSheetState();
}

class _OpeningHoursSheetState extends State<_OpeningHoursSheet> {
  late Map<int, _DayHours> _hours;

  @override
  void initState() {
    super.initState();
    _hours = {};
    for (int d = 0; d < 7; d++) {
      final src = widget.initial[d];
      _hours[d] = _DayHours(
        enabled: src?.enabled ?? false,
        open: src?.open ?? '09:00',
        close: src?.close ?? '22:00',
      );
    }
  }

  /// Task 2.1: Copy the first enabled day's open/close times to all 7 days.
  /// If no day is enabled, copies day 0's times.
  void _copyHoursToAllDays() {
    final source = _hours.entries
            .firstWhere(
              (e) => e.value.enabled,
              orElse: () => _hours.entries.first,
            )
            .value;
    setState(() {
      for (int d = 0; d < 7; d++) {
        _hours[d] = _DayHours(
          enabled: _hours[d]!.enabled,
          open: source.open,
          close: source.close,
        );
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_t.tr('partnerSettings.hoursCopiedToAllDays')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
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
              Text(_t.tr('partnerSettings.openingHours'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              for (int d = 0; d < 7; d++) _buildDayRow(d),
              const SizedBox(height: 8),
              // Task 2.1: Copy hours to all days shortcut.
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.copy_all_outlined, size: 18),
                  label: Text(_t.tr('partnerSettings.copyHoursToAllDays')),
                  onPressed: _copyHoursToAllDays,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(_t.tr('common.cancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _hours),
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

  Widget _buildDayRow(int day) {
    final dh = _hours[day]!;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(dayLabels[day],
                style: Theme.of(context).textTheme.bodyMedium),
          ),
          Switch(
            value: dh.enabled,
            onChanged: (v) => setState(() => dh.enabled = v),
          ),
          if (dh.enabled) ...[
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final parts = dh.open.split(':');
                  final initial = TimeOfDay(
                    hour: int.tryParse(parts.first) ?? 9,
                    minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
                  );
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: initial,
                  );
                  if (picked != null) {
                    setState(() => dh.open =
                        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
                  }
                },
                child: Text(dh.open),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text('—'),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final parts = dh.close.split(':');
                  final initial = TimeOfDay(
                    hour: int.tryParse(parts.first) ?? 22,
                    minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
                  );
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: initial,
                  );
                  if (picked != null) {
                    setState(() => dh.close =
                        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
                  }
                },
                child: Text(dh.close),
              ),
            ),
          ] else
            Expanded(
              child: Text(_t.tr('partnerSettings.closed'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
    );
  }
}
