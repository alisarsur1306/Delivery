import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';

/// Reads the current user's favorite restaurant IDs from
/// `profiles.favorite_restaurant_ids` (uuid[] column added by migration
/// 20260220000008_favorites.sql).
final favoriteRestaurantIdsProvider =
    FutureProvider.autoDispose<Set<String>>((ref) async {
  final uid = currentUserId;
  if (uid == null) return {};
  try {
    final res = await DeliverySupabase.client
        .from('profiles')
        .select('favorite_restaurant_ids')
        .eq('id', uid)
        .maybeSingle();
    if (res == null) return {};
    final raw = res['favorite_restaurant_ids'];
    if (raw is! List) return {};
    return raw.map((e) => e.toString()).toSet();
  } catch (e) {
    debugPrint('favoriteRestaurantIdsProvider error: $e');
    return {};
  }
});

/// Notifier that exposes a [toggle] method to add/remove a restaurant from
/// `profiles.favorite_restaurant_ids` via the `toggle_favorite` RPC.
class FavoritesNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final uid = currentUserId;
    if (uid == null) return {};
    try {
      final res = await DeliverySupabase.client
          .from('profiles')
          .select('favorite_restaurant_ids')
          .eq('id', uid)
          .maybeSingle();
      if (res == null) return {};
      final raw = res['favorite_restaurant_ids'];
      if (raw is! List) return {};
      return raw.map((e) => e.toString()).toSet();
    } catch (e) {
      debugPrint('FavoritesNotifier.build error: $e');
      return {};
    }
  }

  /// Toggles [restaurantId] in the current user's favorites list.
  /// Uses the `toggle_favorite` PostgreSQL function (SECURITY DEFINER).
  Future<void> toggle(String restaurantId) async {
    final uid = currentUserId;
    if (uid == null) return;
    try {
      await DeliverySupabase.client.rpc(
        'toggle_favorite',
        params: {'p_restaurant_id': restaurantId},
      );
      // Invalidate both providers so all widgets see the update.
      ref.invalidateSelf();
      ref.invalidate(favoriteRestaurantIdsProvider);
    } catch (e) {
      debugPrint('FavoritesNotifier.toggle error: $e');
    }
  }
}

final favoritesNotifierProvider =
    AsyncNotifierProvider<FavoritesNotifier, Set<String>>(
  FavoritesNotifier.new,
);
