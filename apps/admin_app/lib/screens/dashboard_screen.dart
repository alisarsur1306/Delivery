import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

final adminStatsProvider = FutureProvider.autoDispose((ref) async {
  // Throws on any error so the widget's error: branch with ErrorRetryState is reached.
  final res = await DeliverySupabase.client.rpc('admin_dashboard_stats');
  final data = res as Map<String, dynamic>?;
  if (data == null) {
    throw Exception('admin_dashboard_stats returned null (migration 20260220000007 applied?)');
  }
  return (
    todayCount: (data['today_count'] as num?)?.toInt() ?? 0,
    weekCount: (data['week_count'] as num?)?.toInt() ?? 0,
    todayRevenue: (data['today_revenue'] as num?)?.toDouble() ?? 0.0,
    weekRevenue: (data['week_revenue'] as num?)?.toDouble() ?? 0.0,
    activeRestaurants: (data['active_restaurants'] as num?)?.toInt() ?? 0,
  );
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminStatsProvider);
    return Scaffold(
      backgroundColor: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      appBar: AppBar(
        title: Text(_t.tr('admin.dashboard')),
        actions: [
          Semantics(
            label: _t.tr('common.logout'),
            child: IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await DeliverySupabase.auth.signOut();
                if (context.mounted) context.go('/auth');
              },
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          statsAsync.when(
            data: (s) => Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t.tr('admin.totalOrders'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _StatRow(
                      label: _t.tr('admin.totalOrders'),
                      value: '${s.todayCount} ${_t.tr("admin.orders")}',
                      subValue: formatPrice(s.todayRevenue),
                    ),
                    const SizedBox(height: 12),
                    _StatRow(
                      label: _t.tr('admin.totalRevenue'),
                      value: '${s.weekCount} ${_t.tr("admin.orders")}',
                      subValue: formatPrice(s.weekRevenue),
                    ),
                    const SizedBox(height: 12),
                    _StatRow(
                      label: _t.tr('admin.totalRestaurants'),
                      value: '${s.activeRestaurants}',
                      subValue: null,
                    ),
                  ],
                ),
              ),
            ),
            loading: () => Card(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(24),
                child: Center(
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            error: (error, stackTrace) => ErrorRetryState(
              message: _t.tr('admin.loadError'),
              onRetry: () => ref.invalidate(adminStatsProvider),
            ),
          ),
          const SizedBox(height: 16),
          _NavCard(
            icon: Icons.local_shipping,
            title: _t.tr('admin.allDeliveries'),
            subtitle: _t.tr('admin.orders'),
            onTap: () => context.push('/orders'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.restaurant,
            title: _t.tr('admin.restaurants'),
            subtitle: _t.tr('admin.restaurants'),
            onTap: () => context.push('/restaurants'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.local_offer,
            title: _t.tr('admin.promos'),
            subtitle: _t.tr('admin.promos'),
            onTap: () => context.push('/promo'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.gavel,
            title: _t.tr('admin.disputes'),
            subtitle: _t.tr('admin.disputes'),
            onTap: () => context.push('/disputes'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.people,
            title: _t.tr('admin.users'),
            subtitle: _t.tr('admin.users'),
            onTap: () => context.push('/users'),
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

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final String? subValue;

  const _StatRow({required this.label, required this.value, this.subValue});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            textAlign: TextAlign.end,
          ),
        ),
        if (subValue != null) ...[
          const SizedBox(width: 8),
          Text(
            subValue!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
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
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
    );
  }
}
