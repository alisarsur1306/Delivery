import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Computes a stable cart key: menuItemId alone, or menuItemId + modifiers hash
String cartItemKey(String menuItemId, List<SelectedModifier>? modifiers) {
  if (modifiers == null || modifiers.isEmpty) return menuItemId;
  final sorted = List<SelectedModifier>.from(modifiers)
    ..sort((a, b) {
      final g = a.groupId.compareTo(b.groupId);
      return g != 0 ? g : a.optionId.compareTo(b.optionId);
    });
  return '$menuItemId|${jsonEncode(sorted.map((m) => m.toJson()).toList())}';
}

class CartItem {
  final String menuItemId;
  final String name;
  final double basePrice;
  final List<SelectedModifier>? selectedModifiers;
  int quantity;

  /// Total price per unit (base + modifiers)
  double get price =>
      basePrice + computeModifiersTotal(selectedModifiers ?? []);

  CartItem({
    required this.menuItemId,
    required this.name,
    required this.basePrice,
    this.selectedModifiers,
    this.quantity = 1,
  });

  /// Modifiers total for display
  double get modifiersTotal =>
      computeModifiersTotal(selectedModifiers ?? []);

  Map<String, dynamic> toJson() => {
        'menuItemId': menuItemId,
        'name': name,
        'basePrice': basePrice,
        'quantity': quantity,
        if (selectedModifiers != null)
          'selectedModifiers':
              selectedModifiers!.map((m) => m.toJson()).toList(),
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        menuItemId: j['menuItemId'] as String? ?? '',
        name: j['name'] as String? ?? '',
        basePrice: (j['basePrice'] as num?)?.toDouble() ?? 0,
        quantity: j['quantity'] as int? ?? 1,
        selectedModifiers: (j['selectedModifiers'] as List?)
            ?.map((e) =>
                SelectedModifier.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

final cartProvider = StateNotifierProvider.family<CartNotifier,
    Map<String, CartItem>, String>((ref, restaurantId) => CartNotifier(restaurantId));

class CartNotifier extends StateNotifier<Map<String, CartItem>> {
  CartNotifier(this.restaurantId) : super({}) {
    _load();
  }
  final String restaurantId;
  Timer? _debounce;

  static const _prefix = 'cart_';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix$restaurantId');
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final loaded = <String, CartItem>{};
      for (final entry in map.entries) {
        loaded[entry.key] =
            CartItem.fromJson(Map<String, dynamic>.from(entry.value as Map));
      }
      if (mounted) state = loaded;
    } catch (e) {
      debugPrint('Cart load error ($restaurantId): $e');
    }
  }

  void _debouncedSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _save);
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (state.isEmpty) {
        await prefs.remove('$_prefix$restaurantId');
      } else {
        final map = state.map((k, v) => MapEntry(k, v.toJson()));
        await prefs.setString('$_prefix$restaurantId', jsonEncode(map));
      }
    } catch (e) {
      debugPrint('Cart save error ($restaurantId): $e');
    }
  }

  void add(String menuItemId, String name, double price, [int q = 1]) {
    addWithModifiers(menuItemId, name, price, null, q);
  }

  void addWithModifiers(
    String menuItemId,
    String name,
    double basePrice,
    List<SelectedModifier>? modifiers,
    [int q = 1]) {
    state = Map.from(state);
    final key = cartItemKey(menuItemId, modifiers);
    final c = state[key];
    if (c != null) {
      state[key] = CartItem(
        menuItemId: menuItemId,
        name: name,
        basePrice: basePrice,
        selectedModifiers: modifiers,
        quantity: c.quantity + q,
      );
    } else {
      state[key] = CartItem(
        menuItemId: menuItemId,
        name: name,
        basePrice: basePrice,
        selectedModifiers: modifiers,
        quantity: q,
      );
    }
    _debouncedSave();
  }

  void setQty(String menuItemId, String name, double basePrice,
      List<SelectedModifier>? modifiers, int q) {
    state = Map.from(state);
    final key = cartItemKey(menuItemId, modifiers);
    if (q <= 0) {
      state.remove(key);
    } else {
      state[key] = CartItem(
        menuItemId: menuItemId,
        name: name,
        basePrice: basePrice,
        selectedModifiers: modifiers,
        quantity: q,
      );
    }
    _debouncedSave();
  }

  void clear() {
    state = {};
    _debouncedSave();
  }
}

/// Finds the first restaurant ID that has a non-empty cart in SharedPreferences.
/// Returns (restaurantId, itemCount) or null if no active cart exists.
final activeCartProvider =
    FutureProvider.autoDispose<({String restaurantId, int itemCount})?>(
  (ref) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith('cart_'));
      for (final key in keys) {
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) continue;
        final map = jsonDecode(raw) as Map<String, dynamic>;
        if (map.isNotEmpty) {
          int count = 0;
          for (final v in map.values) {
            count += ((v as Map)['quantity'] as int?) ?? 1;
          }
          return (restaurantId: key.substring(5), itemCount: count);
        }
      }
    } catch (e) {
      debugPrint('activeCartProvider error: $e');
    }
    return null;
  },
);
