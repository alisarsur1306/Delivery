import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../eta_client.dart';
import '../providers/cart_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/location_provider.dart';
import '../providers/profile_provider.dart';
import '../services/location_service.dart';

final _t = globalTranslationService;

final cacheManagerProvider = Provider((ref) => CacheManager());

final restaurantsProvider = FutureProvider.autoDispose((ref) async {
  final cache = ref.watch(cacheManagerProvider);
  final cached = cache.get<List<Restaurant>>(cacheKeyRestaurants);
  if (cached != null) return cached;
  final res = await DeliverySupabase.client
      .from('restaurants')
      .select()
      .order('name');
  final all = (res as List)
      .map((e) => Restaurant.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
  // Filter by opening hours + manual override (isCurrentlyOpen checks both)
  final list = all.where((r) => r.isCurrentlyOpen).toList();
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

/// Selected category key for filtering (Foodu / Speedy Chow style).
/// Stored as translation key suffix (e.g. 'catAll', 'catPizza').
final selectedCategoryProvider = StateProvider<String>((ref) => 'catAll');

const _kCategoryKeys = [
  ('catAll', '🍽️'),
  ('catPizza', '🍕'),
  ('catBurgers', '🍔'),
  ('catAsian', '🍜'),
  ('catCoffee', '☕'),
  ('catSushi', '🍱'),
];

/// Maps category key to the DB category value for filtering.
const _kCategoryDbValues = {
  'catPizza': 'pizza',
  'catBurgers': 'burgers',
  'catAsian': 'asian',
  'catCoffee': 'coffee',
  'catSushi': 'sushi',
};

/// Recently ordered restaurants (up to 3, deduped, sorted by latest order).
final recentRestaurantsProvider = FutureProvider.autoDispose<List<Restaurant>>((
  ref,
) async {
  final uid = currentUserId;
  if (uid == null) return [];
  final ordersRes = await DeliverySupabase.client
      .from('orders')
      .select('restaurant_id, created_at')
      .eq('customer_id', uid)
      .order('created_at', ascending: false)
      .limit(20);
  final seenIds = <String>{};
  final recentIds = <String>[];
  for (final row in ordersRes as List) {
    final id = (row as Map<String, dynamic>)['restaurant_id']?.toString();
    if (id != null && seenIds.add(id)) {
      recentIds.add(id);
      if (recentIds.length == 3) {
        break;
      }
    }
  }
  if (recentIds.isEmpty) return [];
  final allRestaurants = await ref.watch(restaurantsProvider.future);
  return recentIds
      .map((id) => allRestaurants.where((r) => r.id == id).firstOrNull)
      .whereType<Restaurant>()
      .toList();
});

// favoriteRestaurantIdsProvider is defined in providers/favorites_provider.dart

/// Wolt-style home: address bar, search, restaurant cards
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  bool _firstLoad = true;
  int _lastCartCount = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locAsync = ref.watch(deliveryLocationProvider);
    final async = ref.watch(restaurantsProvider);
    final etaAsync = ref.watch(discoveryEtaProvider);
    final search = ref.watch(restaurantSearchProvider);
    final favoriteIds = ref.watch(favoritesNotifierProvider).value ?? {};

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopBar(context, locAsync),
            _buildSearchBar(context, search),
            _buildCategoryChips(context),
            _buildCartBanner(context),
            Expanded(
              child: async.when(
                data: (list) {
                  if (list.isEmpty) {
                    return EmptyState(
                      title: _t.tr('customer.home.noOpenRestaurants'),
                      subtitle: _t.tr('customer.home.tryLater'),
                      icon: Icons.restaurant,
                    );
                  }
                  final query = search.trim().toLowerCase();
                  final categoryKey = ref.watch(selectedCategoryProvider);
                  var filtered = query.isEmpty
                      ? list
                      : list
                            .where((r) => r.name.toLowerCase().contains(query))
                            .toList();
                  if (categoryKey != 'catAll') {
                    final dbValue = _kCategoryDbValues[categoryKey];
                    if (dbValue != null) {
                      filtered = filtered
                          .where((r) => r.category?.toLowerCase() == dbValue)
                          .toList();
                    }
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
                  final recentRestaurants =
                      ref.watch(recentRestaurantsProvider).value ?? [];

                  // Search active but no results
                  if (filtered.isEmpty && query.isNotEmpty) {
                    return EmptyState(
                      title: _t.tr('customer.home.noResults'),
                      subtitle: _t.tr('customer.home.tryOtherSearch'),
                      icon: Icons.search_off,
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      setState(() {
                        _firstLoad = false;
                      });
                      ref.invalidate(restaurantsProvider);
                      ref.invalidate(discoveryEtaProvider);
                      await ref.read(restaurantsProvider.future);
                    },
                    child: CustomScrollView(
                      slivers: [
                        if (recentRestaurants.isNotEmpty && query.isEmpty) ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 8),
                              child: Text(
                                _t.tr('customer.home.recentOrders'),
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 160,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                                itemCount: recentRestaurants.length,
                                itemBuilder: (_, i) => SizedBox(
                                  width: 140,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(end: 10),
                                    child: RestaurantCard(
                                      restaurant: recentRestaurants[i],
                                      etaMinutes: etaMap[recentRestaurants[i].id],
                                      isFavorite: favoriteIds.contains(recentRestaurants[i].id),
                                      compact: true,
                                      onTap: () => context.push('/restaurant/${recentRestaurants[i].id}'),
                                      onFavoriteToggle: () => ref
                                          .read(favoritesNotifierProvider.notifier)
                                          .toggle(recentRestaurants[i].id),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 4),
                              child: Text(
                                _t.tr('customer.home.allRestaurants'),
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                        SliverPadding(
                          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 80),
                          sliver: SliverGrid(
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: isPhone(context) ? 2 : isTablet(context) ? 3 : 4,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.85,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (_, i) {
                                final card = RestaurantCard(
                                  restaurant: filtered[i],
                                  etaMinutes: etaMap[filtered[i].id],
                                  isFavorite: favoriteIds.contains(filtered[i].id),
                                  compact: true,
                                  onTap: () => context.push('/restaurant/${filtered[i].id}'),
                                  onFavoriteToggle: () => ref
                                      .read(favoritesNotifierProvider.notifier)
                                      .toggle(filtered[i].id),
                                );
                                if (!_firstLoad) {
                                  return card;
                                }
                                return AnimatedBuilder(
                                  animation: _animController,
                                  builder: (_, child) {
                                    final delay = (i * 50).clamp(0, 400);
                                    final anim = CurvedAnimation(
                                      parent: _animController,
                                      curve: Interval(
                                        delay / 600.0,
                                        (delay + 400) / 600.0,
                                        curve: Curves.easeOutCubic,
                                      ),
                                    );
                                    return FadeTransition(
                                      opacity: anim,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, 0.08),
                                          end: Offset.zero,
                                        ).animate(anim),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: card,
                                );
                              },
                              childCount: filtered.length,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
                loading: () => GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isPhone(context) ? 2 : isTablet(context) ? 3 : 4,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 80),
                  itemCount: 6,
                  itemBuilder: (context, i) => const RestaurantCardSkeleton(),
                ),
                error: (e, _) => ErrorRetryState(
                  message: _t.tr('customer.home.loadError'),
                  onRetry: () => ref.invalidate(restaurantsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AsyncValue<DeliveryLocation?> locAsync,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final profileAsync = ref.watch(profileProvider);
    final userName = profileAsync.value?.fullName ?? 'אורח';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            scheme.primary.withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ),
      ),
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
                'שלום, $userName 👋',
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Semantics(
                label: _t.tr('customer.home.loyaltyAndRewards'),
                child: IconButton(
                  icon: const Icon(Icons.card_giftcard),
                  onPressed: () => context.push('/rewards'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: _t.tr('customer.home.deliveryAddressHint'),
            child: InkWell(
              onTap: () => ref.invalidate(deliveryLocationProvider),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: scheme.primary,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: locAsync.when(
                        data: (DeliveryLocation? loc) => Text(
                          loc?.address ?? _t.tr('customer.home.detectingLocation'),
                          style: Theme.of(context).textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        loading: () => Text(
                          _t.tr('customer.home.detectingLocation'),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        error: (error, stackTrace) => Text(
                          _t.tr('customer.home.tapToSelectLocation'),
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

  Widget _buildSearchBar(BuildContext context, String search) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      padding: const EdgeInsetsDirectional.fromSTEB(
        DesignTokens.spacingLg,
        0,
        DesignTokens.spacingLg,
        DesignTokens.spacingMd,
      ),
      child: SearchBarCustom(
        hint: _t.tr('customer.home.searchHint'),
        semanticLabel: _t.tr('customer.home.searchLabel'),
        onChanged: (v) => ref.read(restaurantSearchProvider.notifier).state = v,
      ),
    );
  }

  Widget _buildCategoryChips(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedKey = ref.watch(selectedCategoryProvider);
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
            for (final (key, emoji) in _kCategoryKeys)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Semantics(
                  label: _t.tr(
                    'customer.home.categoryLabel',
                    args: {'name': _t.tr('customer.home.$key')},
                  ),
                  button: true,
                  selected: selectedKey == key,
                  child: GestureDetector(
                    onTap: () {
                      ref.read(selectedCategoryProvider.notifier).state = key;
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      constraints: const BoxConstraints(
                        minWidth: 80,
                        maxHeight: DesignTokens.categoryChipHeight,
                      ),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selectedKey == key
                            ? (DesignTokens.categoryColors[key] ?? scheme.primary)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: DesignTokens.categoryColors[key] ?? scheme.primary,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(emoji, style: const TextStyle(fontSize: 14)),
                          const SizedBox(width: 4),
                          Text(
                            _t.tr('customer.home.$key'),
                            style: TextStyle(
                              fontSize: 12,
                              color: selectedKey == key
                                  ? Colors.white
                                  : (DesignTokens.categoryColors[key] ?? scheme.primary),
                              fontWeight: selectedKey == key
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartBanner(BuildContext context) {
    final activeCart = ref.watch(activeCartProvider).value;
    if (activeCart == null) {
      return const SizedBox.shrink();
    }

    // Detect count increase and schedule a state update to restart the bounce key
    final currentCount = activeCart.itemCount;
    if (currentCount > _lastCartCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _lastCartCount = currentCount;
          });
        }
      });
    }

    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: _t.tr(
        'customer.home.cartBanner',
        args: {'count': '$currentCount'},
      ),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(_lastCartCount),
        tween: Tween(begin: 1.05, end: 1.0),
        duration: const Duration(milliseconds: 200),
        builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
        child: GestureDetector(
          onTap: () => context.push('/restaurant/${activeCart.restaurantId}'),
          child: Container(
            margin: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
            child: Row(
              children: [
                Icon(Icons.shopping_cart, size: 20, color: scheme.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t.tr(
                      'customer.home.cartBanner',
                      args: {'count': '$currentCount'},
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left
                      : Icons.chevron_right,
                  color: scheme.onPrimaryContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

}
