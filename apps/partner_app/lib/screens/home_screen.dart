import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'settings_screen.dart' show myRestaurantProvider;

final _partnerProfileProvider = FutureProvider.autoDispose(
  (ref) async => getCurrentProfile(),
);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(_partnerProfileProvider);
    return Scaffold(
      backgroundColor: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      appBar: AppBar(
        title: profileAsync.when(
          data: (p) {
            final name = p?.fullName?.trim();
            return Text(
              name != null && name.isNotEmpty ? 'שלום, $name' : 'שותף',
            );
          },
          loading: () => const Text('שותף'),
          error: (error, stackTrace) => const Text('שותף'),
        ),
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
      body: Consumer(
        builder: (context, ref, _) {
          final restAsync = ref.watch(myRestaurantProvider);
          return restAsync.when(
            data: (rest) {
              if (rest == null) {
                return EmptyState(
                  title: 'עדיין לא יצרת מסעדה',
                  subtitle: 'הגדר את המסעדה שלך בהגדרות כדי להתחיל',
                  icon: Icons.restaurant,
                  ctaLabel: 'הגדרות',
                  onCtaPressed: () => context.push('/settings'),
                );
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _NavCard(
                    icon: Icons.list_alt,
                    title: 'הזמנות',
                    subtitle: 'ניהול הזמנות והדפסה',
                    onTap: () => context.push('/orders'),
                  ),
                  const SizedBox(height: 12),
                  _NavCard(
                    icon: Icons.restaurant_menu,
                    title: 'עורך תפריט',
                    subtitle: 'הוספה ועריכת מנות',
                    onTap: () => context.push('/menu'),
                  ),
                  const SizedBox(height: 12),
                  _NavCard(
                    icon: Icons.settings,
                    title: 'הגדרות מסעדה',
                    subtitle: 'פתוח/סגור, מדפסת והגדרות',
                    onTap: () => context.push('/settings'),
                  ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => ErrorRetryState(
              message: 'שגיאה בטעינת הנתונים',
              onRetry: () => ref.invalidate(myRestaurantProvider),
            ),
          );
        },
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
