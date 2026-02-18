import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'settings_screen.dart' show myRestaurantProvider;

final _t = globalTranslationService;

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
              name != null && name.isNotEmpty
                  ? _t.tr('partner.greeting', args: {'name': name})
                  : _t.tr('partner.partner'),
            );
          },
          loading: () => Text(_t.tr('partner.partner')),
          error: (error, stackTrace) => Text(_t.tr('partner.partner')),
        ),
        actions: [
          Semantics(
            label: _t.tr('common.logout'),
            child: IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                final confirmed = await showConfirmDialog(
                  context,
                  title: _t.tr('common.logout'),
                  message: _t.tr('common.logoutConfirm'),
                  confirmLabel: _t.tr('common.logout'),
                  isDestructive: true,
                );
                if (!confirmed) return;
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
                  title: _t.tr('partner.noRestaurantYet'),
                  subtitle: _t.tr('partner.setupRestaurantHint'),
                  icon: Icons.restaurant,
                  ctaLabel: _t.tr('partnerSettings.settings'),
                  onCtaPressed: () => context.push('/settings'),
                );
              }
              return ListView(
                padding: const EdgeInsetsDirectional.all(16),
                children: [
                  _NavCard(
                    icon: Icons.list_alt,
                    title: _t.tr('partner.ordersNav'),
                    subtitle: _t.tr('partner.ordersNavSub'),
                    onTap: () => context.push('/orders'),
                  ),
                  const SizedBox(height: 12),
                  _NavCard(
                    icon: Icons.restaurant_menu,
                    title: _t.tr('partner.menuEditorNav'),
                    subtitle: _t.tr('partner.menuEditorNavSub'),
                    onTap: () => context.push('/menu'),
                  ),
                  const SizedBox(height: 12),
                  _NavCard(
                    icon: Icons.settings,
                    title: _t.tr('partner.settingsNav'),
                    subtitle: _t.tr('partner.settingsNavSub'),
                    onTap: () => context.push('/settings'),
                  ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => ErrorRetryState(
              message: _t.tr('partner.loadError'),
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
