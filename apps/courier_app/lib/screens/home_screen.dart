import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

import 'available_screen.dart' show courierOnlineProvider;

final _t = globalTranslationService;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _togglingOnline = false;

  /// Checks location permission and, if needed, requests it.
  /// Shows an explanation dialog before requesting. Returns true if
  /// permission is granted (or already granted), false otherwise.
  Future<bool> _ensureLocationPermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      return true;
    }

    if (!mounted) return false;

    // Show explanation dialog before requesting permission.
    final shouldRequest = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t.tr('courier.locationPermissionRequired')),
        content: Text(_t.tr('courier.locationPermissionExplanation')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_t.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_t.tr('common.confirm')),
          ),
        ],
      ),
    );

    if (shouldRequest != true || !mounted) return false;

    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      return true;
    }

    if (!mounted) return false;
    showCustomSnackBar(
      context,
      message: _t.tr('courier.locationPermissionDenied'),
      variant: SnackBarVariant.error,
      duration: const Duration(seconds: 4),
    );
    return false;
  }

  Future<void> _toggleOnline(bool value) async {
    // When going online, ensure location permission is granted first.
    if (value) {
      final granted = await _ensureLocationPermission();
      if (!granted) return;
    }

    final uid = currentUserId;
    if (uid == null) return;
    if (!mounted) return;
    setState(() => _togglingOnline = true);
    HapticFeedback.mediumImpact();
    try {
      final updates = <String, dynamic>{'is_online': value};
      if (value) {
        try {
          final pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 10),
          );
          updates['last_lat'] = pos.latitude;
          updates['last_lng'] = pos.longitude;
          updates['last_location_at'] =
              DateTime.now().toUtc().toIso8601String();
        } catch (e) {
          debugPrint('home toggleOnline getCurrentPosition error: $e');
        }
      }
      await DeliverySupabase.client
          .from('profiles')
          .update(updates)
          .eq('id', uid);
      ref.invalidate(courierOnlineProvider);
    } catch (e) {
      debugPrint('home toggleOnline error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('courier.loadError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingOnline = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOnlineAsync = ref.watch(courierOnlineProvider);
    final isOnline = isOnlineAsync.value ?? false;

    return Scaffold(
      backgroundColor: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      appBar: AppBar(
        title: Text(_t.tr('courier.home')),
        actions: [
          Semantics(
            label: _t.tr('common.logout'),
            child: IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await DeliverySupabase.auth.signOut();
                if (context.mounted) {
                  context.go('/auth');
                }
              },
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          // Online / Offline toggle card
          _OnlineToggleCard(
            isOnline: isOnline,
            toggling: _togglingOnline,
            onToggle: _toggleOnline,
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.delivery_dining,
            title: _t.tr('courier.availableDeliveries'),
            subtitle: _t.tr('courier.take'),
            onTap: () => context.push('/available'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.local_shipping,
            title: _t.tr('courier.activeDelivery'),
            subtitle: _t.tr('courier.trackAndDeliver'),
            onTap: () => context.push('/active'),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
            child: LanguagePicker(
              currentLocale: ref.watch(localeProvider),
              locales: ref.watch(availableLocalesProvider).value,
              onLocaleChanged: (locale) {
                ref.read(localeProvider.notifier).setLocale(locale);
              },
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: _t.tr('accessibility.title'),
            child: _NavCard(
              icon: Icons.accessibility_new,
              title: _t.tr('accessibility.title'),
              subtitle: _t.tr('accessibility.intro'),
              onTap: () => context.push('/accessibility'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prominent full-width toggle card displayed at the top of the home screen.
class _OnlineToggleCard extends StatelessWidget {
  const _OnlineToggleCard({
    required this.isOnline,
    required this.toggling,
    required this.onToggle,
  });

  final bool isOnline;
  final bool toggling;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bgColor = isOnline
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest;
    final fgColor = isOnline
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final label = isOnline
        ? _t.tr('courier.online')
        : _t.tr('courier.offline');
    final semanticsLabel = isOnline
        ? _t.tr('courier.goOffline')
        : _t.tr('courier.goOnline');

    return Semantics(
      label: semanticsLabel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: toggling ? null : () => onToggle(!isOnline),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            child: Row(
              children: [
                Icon(
                  isOnline ? Icons.wifi : Icons.wifi_off,
                  size: 32,
                  color: fgColor,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: fgColor,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        isOnline
                            ? _t.tr('courier.goOffline')
                            : _t.tr('courier.goOnline'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: fgColor.withValues(alpha: 0.75),
                            ),
                      ),
                    ],
                  ),
                ),
                toggling
                    ? SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: fgColor,
                        ),
                      )
                    : Switch(
                        value: isOnline,
                        onChanged: onToggle,
                        activeThumbColor: scheme.primary,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NavCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: Semantics(
        label: title,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsetsDirectional.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 28,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left
                      : Icons.chevron_right,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
