import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      appBar: AppBar(
        title: const Text('שליח'),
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
          _NavCard(
            icon: Icons.delivery_dining,
            title: 'משלוחים פנויים',
            subtitle: 'אקח משלוח חדש',
            onTap: () => context.push('/available'),
          ),
          const SizedBox(height: 12),
          _NavCard(
            icon: Icons.local_shipping,
            title: 'המשלוח הפעיל שלי',
            subtitle: 'מעקב ומסירה',
            onTap: () => context.push('/active'),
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
      ),
    );
  }
}
