import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../eta_client.dart';
import '../providers/location_provider.dart';
import '../services/location_service.dart';

final cacheManagerProvider = Provider((ref) => CacheManager());

final restaurantsProvider = FutureProvider.autoDispose((ref) async {
  final cache = ref.watch(cacheManagerProvider);
  final cached = cache.get<List<Restaurant>>(cacheKeyRestaurants);
  if (cached != null) return cached;
  final res = await DeliverySupabase.client
      .from('restaurants')
      .select()
      .eq('is_open', true)
      .order('name');
  final list = (res as List)
      .map((e) => Restaurant.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
  cache.set(cacheKeyRestaurants, list, cacheTtlRestaurants);
  return list;
});

final discoveryEtaProvider = FutureProvider.autoDispose<Map<String, int>>((
  ref,
) async {
  final list = await ref.watch(restaurantsProvider.future);
  if (list.isEmpty) return {};
  final loc = await ref.watch(deliveryLocationProvider.future);
  return fetchDiscoveryEta(
    list.map((r) => r.id).toList(),
    lat: loc?.lat,
    lng: loc?.lng,
  );
});

final restaurantSearchProvider = StateProvider<String>((ref) => '');

/// Selected category for filtering (Foodu / Speedy Chow style).
final selectedCategoryProvider = StateProvider<String>((ref) => 'הכל');

const _kCategories = ['הכל', 'פיצה', 'המבורגרים', 'אסיאתי', 'קפה'];

final favoriteRestaurantIdsProvider = FutureProvider.autoDispose<Set<String>>((
  ref,
) async {
  final uid = currentUserId;
  if (uid == null) return {};
  final res = await DeliverySupabase.client
      .from('orders')
      .select('restaurant_id')
      .eq('customer_id', uid);
  return (res as List)
      .map((e) {
        final v = (e as Map<String, dynamic>)['restaurant_id'];
        return v is String ? v : v?.toString();
      })
      .whereType<String>()
      .toSet();
});

/// Wolt-style home: address bar, search, restaurant cards
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locAsync = ref.watch(deliveryLocationProvider);
    final async = ref.watch(restaurantsProvider);
    final etaAsync = ref.watch(discoveryEtaProvider);
    final search = ref.watch(restaurantSearchProvider);
    final favoriteIds =
        ref.watch(favoriteRestaurantIdsProvider).value ?? {};

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopBar(context, ref, locAsync),
            _buildSearchBar(context, ref, search),
            _buildCategoryChips(context, ref),
            Expanded(
              child: async.when(
                data: (list) {
                  if (list.isEmpty) {
                    return const EmptyState(
                      title: 'אין מסעדות פתוחות כרגע',
                      subtitle: 'נסה שוב מאוחר יותר',
                      icon: Icons.restaurant,
                    );
                  }
                  final query = search.trim().toLowerCase();
                  final category = ref.watch(selectedCategoryProvider);
                  var filtered = query.isEmpty
                      ? list
                      : list
                            .where((r) => r.name.toLowerCase().contains(query))
                            .toList();
                  if (category != 'הכל') {
                    final catLower = category.toLowerCase();
                    filtered = filtered
                        .where((r) => r.name.toLowerCase().contains(catLower))
                        .toList();
                  }
                  final etaMap = etaAsync.value ?? {};
                  filtered.sort((a, b) {
                    final aFav = favoriteIds.contains(a.id);
                    final bFav = favoriteIds.contains(b.id);
                    if (aFav != bFav) return aFav ? -1 : 1;
                    final aEta = etaMap[a.id] ?? 999;
                    final bEta = etaMap[b.id] ?? 999;
                    if (aEta != bEta) return aEta.compareTo(bEta);
                    return a.name.compareTo(b.name);
                  });
                  return GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.85,
                    ),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      8,
                      16,
                      80,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => RestaurantCard(
                      restaurant: filtered[i],
                      etaMinutes: etaMap[filtered[i].id],
                      isFavorite: favoriteIds.contains(filtered[i].id),
                      compact: true,
                      onTap: () =>
                          context.push('/restaurant/${filtered[i].id}'),
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ErrorRetryState(
                  message: 'שגיאה בטעינה',
                  onRetry: () => ref.invalidate(restaurantsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<DeliveryLocation?> locAsync,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      padding: const EdgeInsetsDirectional.fromSTEB(
        DesignTokens.spacingLg,
        14,
        DesignTokens.spacingLg,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Delivery',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Semantics(
                label: 'הנאות ונאמנות',
                child: IconButton(
                  icon: const Icon(Icons.card_giftcard),
                  onPressed: () => context.push('/rewards'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'כתובת משלוח - לחץ לשינוי',
            child: InkWell(
              onTap: () => ref.invalidate(deliveryLocationProvider),
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  16,
                  12,
                  16,
                  12,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius:
                      BorderRadius.circular(DesignTokens.radiusSm),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: Theme.of(context).colorScheme.primary,
                      size: 24,
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: locAsync.when(
                      data: (DeliveryLocation? loc) => Text(
                        loc?.address ?? 'מזהה מיקום...',
                        style: Theme.of(context).textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      loading: () => Text(
                        'מזהה מיקום...',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      error: (error, stackTrace) => Text(
                        'לחץ לבחירת מיקום',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down,
                    size: 24,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, WidgetRef ref, String search) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      padding: const EdgeInsetsDirectional.fromSTEB(
        DesignTokens.spacingLg,
        0,
        DesignTokens.spacingLg,
        DesignTokens.spacingMd,
      ),
      child: TextField(
        decoration: InputDecoration(
          hintText: 'חיפוש מסעדות...',
          prefixIcon: const Icon(Icons.search, semanticLabel: 'חיפוש'),
          filled: true,
          fillColor: scheme.surfaceContainerHighest,
          border: OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(DesignTokens.radiusSm),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsetsDirectional.fromSTEB(
            16,
            12,
            16,
            12,
          ),
        ),
        onChanged: (v) => ref.read(restaurantSearchProvider.notifier).state = v,
      ),
    );
  }

  Widget _buildCategoryChips(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final selected = ref.watch(selectedCategoryProvider);
    return Container(
      color: scheme.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingLg,
          0,
          DesignTokens.spacingLg,
          DesignTokens.spacingMd,
        ),
        child: Row(
        children: [
          for (final cat in _kCategories)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Semantics(
                label: 'קטגוריה: $cat',
                button: true,
                child: FilterChip(
                  label: Text(
                    cat,
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: selected == cat,
                  showCheckmark: false,
                  onSelected: (v) {
                    ref.read(selectedCategoryProvider.notifier).state = cat;
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  selectedColor: scheme.primaryContainer,
                  checkmarkColor: scheme.onPrimaryContainer,
                  labelStyle: TextStyle(
                    color: selected == cat
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                    fontWeight:
                        selected == cat ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(icon: Icons.home, label: 'בית', selected: true, semanticLabel: 'מסך בית'),
              _NavItem(
                icon: Icons.receipt_long,
                label: 'הזמנות',
                semanticLabel: 'הזמנות שלי',
                onTap: () => context.push('/orders'),
              ),
              _NavItem(
                icon: Icons.card_giftcard,
                label: 'הנאות',
                semanticLabel: 'הנאות ונאמנות',
                onTap: () => context.push('/rewards'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final widget = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: selected
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
              semanticLabel: semanticLabel ?? label,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: selected
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
    return semanticLabel != null
        ? Semantics(label: semanticLabel, child: widget)
        : widget;
  }
}

