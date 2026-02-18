/// Cache entry with TTL. [isExpired] is true when [DateTime.now] - [timestamp] > [ttl].
class CacheEntry<T> {
  CacheEntry({required this.data, required this.timestamp, required this.ttl});

  final T data;
  final DateTime timestamp;
  final Duration ttl;

  bool get isExpired =>
      DateTime.now().difference(timestamp) > ttl;
}

/// In-memory cache with TTL. Use for restaurants, menu, profile, etc.
/// Invalidation: call [invalidate] or [clear]; optionally clear on logout.
class CacheManager {
  final Map<String, CacheEntry<Object>> _store = {};

  /// Returns cached data or null if missing or expired.
  /// Expired entries are removed on read to avoid unbounded growth.
  T? get<T>(String key) {
    final entry = _store[key];
    if (entry == null) return null;
    if (entry.isExpired) {
      _store.remove(key);
      return null;
    }
    return entry.data as T;
  }

  void set<T>(String key, T data, Duration ttl) {
    _store[key] = CacheEntry<Object>(
      data: data as Object,
      timestamp: DateTime.now(),
      ttl: ttl,
    );
  }

  void invalidate(String key) {
    _store.remove(key);
  }

  void clear() {
    _store.clear();
  }
}

/// Standard cache key and TTL for restaurants list.
const String cacheKeyRestaurants = 'restaurants';
const Duration cacheTtlRestaurants = Duration(minutes: 5);

/// Cache key for menu: use 'menu_$restaurantId'.
String cacheKeyMenu(String restaurantId) => 'menu_$restaurantId';
const Duration cacheTtlMenu = Duration(minutes: 10);

/// Standard key and TTL for user profile.
const String cacheKeyUserProfile = 'user_profile';
const Duration cacheTtlUserProfile = Duration(minutes: 30);

/// Standard key and TTL for user addresses.
const String cacheKeyUserAddresses = 'user_addresses';
const Duration cacheTtlUserAddresses = Duration(minutes: 15);
