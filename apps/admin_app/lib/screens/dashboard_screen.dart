import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final adminStatsProvider = FutureProvider.autoDispose((ref) async {
  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);
  final weekStart = todayStart.subtract(Duration(days: now.weekday - 1));
  final ordersRes = await DeliverySupabase.client
      .from('orders')
      .select('id, total, created_at, status');
  final list = (ordersRes as List).cast<Map<String, dynamic>>();
  int todayCount = 0;
  int weekCount = 0;
  double todayRevenue = 0;
  double weekRevenue = 0;
  for (final o in list) {
    final ca = o['created_at'];
    final createdAt = ca != null ? DateTime.tryParse(ca.toString()) : null;
    final total = (o['total'] as num?)?.toDouble() ?? 0;
    final status = o['status']?.toString();
    if (createdAt != null && status == 'DELIVERED') {
      if (createdAt.isAfter(todayStart)) {
        todayCount++;
        todayRevenue += total;
      }
      if (createdAt.isAfter(weekStart)) {
        weekCount++;
        weekRevenue += total;
      }
    }
  }
  final restaurantsRes = await DeliverySupabase.client
      .from('restaurants')
      .select('id')
      .eq('is_open', true);
  final activeRestaurants = (restaurantsRes as List).length;
  return (
    todayCount: todayCount,
    weekCount: weekCount,
    todayRevenue: todayRevenue,
    weekRevenue: weekRevenue,
    activeRestaurants: activeRestaurants,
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
        title: const Text('מנהל'),
        actions: [
          Semantics(
            label: 'התנתק',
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
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'סטטיסטיקות',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _StatRow(
                      label: 'היום',
                      value: '${s.todayCount} הזמנות',
                      subValue: '${s.todayRevenue.toStringAsFixed(0)} ₪',
                    ),
                    const SizedBox(height: 12),
                    _StatRow(
                      label: 'השבוע',
                      value: '${s.weekCount} הזמנות',
                      subValue: '${s.weekRevenue.toStringAsFixed(0)} ₪',
                    ),
                    const SizedBox(height: 12),
                    _StatRow(
                      label: 'מסעדות פעילות',
                      value: '${s.activeRestaurants}',
                      subValue: null,
                    ),
                  ],
                ),
              ),
            ),
            loading: () => Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            error: (error, stackTrace) => ErrorRetryState(
              message: 'שגיאה בטעינת הסטטיסטיקות',
              onRetry: () => ref.invalidate(adminStatsProvider),
            ),
          ),
          const SizedBox(height: 16),
          _NavCard(
            icon: Icons.local_shipping,
            title: 'כל המשלוחים',
            subtitle: 'צפייה בניהול הזמנות',
            onTap: () => context.push('/orders'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.restaurant,
            title: 'מסעדות',
            subtitle: 'ניהול מסעדות ומנהלים',
            onTap: () => context.push('/restaurants'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.local_offer,
            title: 'קודי הנחה',
            subtitle: 'ניהול קודי הנחה',
            onTap: () => context.push('/promo'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.gavel,
            title: 'תלונות',
            subtitle: 'טיפול בתלונות',
            onTap: () => context.push('/disputes'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.people,
            title: 'משתמשים',
            subtitle: 'ניהול משתמשים',
            onTap: () => context.push('/users'),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'הצהרת נגישות',
            child: _NavCard(
              icon: Icons.accessibility_new,
              title: 'הצהרת נגישות',
              subtitle: 'מידע על נגישות האפליקציה',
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
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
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
