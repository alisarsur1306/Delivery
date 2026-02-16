import 'dart:convert';

import 'package:flutter_riverpod/legacy.dart';
import 'package:delivery_common/delivery_common.dart';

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
}

final cartProvider = StateNotifierProvider.family<CartNotifier,
    Map<String, CartItem>, String>((ref, restaurantId) => CartNotifier(restaurantId));

class CartNotifier extends StateNotifier<Map<String, CartItem>> {
  CartNotifier(this.restaurantId) : super({});
  final String restaurantId;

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
  }

  void clear() => state = {};
}
