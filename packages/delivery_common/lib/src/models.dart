/// Shared data models for Delivery platform (Supabase tables)

import 'strings.dart';

/// Formats a price with the currency symbol from translations.
/// Israeli standard: whole numbers show without decimals (29 ₪),
/// fractional prices show 2 decimals (29.90 ₪).
String formatPrice(num amount) {
  final _t = globalTranslationService;
  final n = amount.toDouble();
  final formatted = n == n.roundToDouble()
      ? n.toStringAsFixed(0)
      : n.toStringAsFixed(2);
  return '$formatted ${_t.tr("common.shekel")}';
}

// Safe parsing: avoid "type 'Null' isn't subtype of type 'String'" when DB returns null
String? _str(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return null;
  if (v is String) return v;
  return v.toString();
}
int? _int(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return null;
}

double? _num(Map<String, dynamic> j, String key) =>
    (j[key] as num?)?.toDouble();
DateTime? _dateTime(Map<String, dynamic> j, String key) {
  final v = _str(j, key);
  return v != null ? DateTime.parse(v) : null;
}

class Profile {
  final String id;
  final String? fullName;
  final String? avatarUrl;
  final String role;
  final String? phone;
  final String? referralCode;
  final String? email;
  Profile(
      {required this.id, this.fullName, this.avatarUrl, required this.role, this.phone, this.referralCode, this.email});
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: _str(j, 'id') ?? '',
        fullName: _str(j, 'full_name'),
        avatarUrl: _str(j, 'avatar_url'),
        role: _str(j, 'role') ?? 'customer',
        phone: _str(j, 'phone'),
        referralCode: _str(j, 'referral_code'),
        email: _str(j, 'email'),
      );
  Map<String, dynamic> toJson() =>
      {'id': id, 'full_name': fullName, 'avatar_url': avatarUrl, 'role': role, 'phone': phone, 'referral_code': referralCode, 'email': email};
}

class Restaurant {
  final String id;
  final String name;
  final double? lat;
  final double? lng;
  final String? address;
  final bool isOpen;
  final String? partnerId;
  final int? prepSpeedMinutes;
  final double? deliveryRadiusKm;
  final double? rating;
  final int? reviewCount;
  final String? imageUrl;
  final String? category;
  /// Opening hours schedule. Key = day of week ("0"=Sun.."6"=Sat),
  /// value = {"open":"HH:MM","close":"HH:MM"}. Null key = closed that day.
  final Map<String, Map<String, String>>? openingHours;
  /// Minimum order amount in ILS (null = no minimum).
  final double? minOrder;

  Restaurant({
    required this.id,
    required this.name,
    this.lat,
    this.lng,
    this.address,
    required this.isOpen,
    this.partnerId,
    this.prepSpeedMinutes,
    this.deliveryRadiusKm,
    this.rating,
    this.reviewCount,
    this.imageUrl,
    this.category,
    this.openingHours,
    this.minOrder,
  });

  /// Whether the restaurant is open right now (hours + manual override).
  bool get isCurrentlyOpen {
    if (!isOpen) return false;
    if (openingHours == null || openingHours!.isEmpty) return isOpen;
    final now = DateTime.now();
    // DateTime.weekday: 1=Mon..7=Sun. DB uses 0=Sun..6=Sat.
    final dbDay = now.weekday == 7 ? '0' : '${now.weekday}';
    final daySchedule = openingHours![dbDay];
    if (daySchedule == null) return false;
    final openTime = daySchedule['open'];
    final closeTime = daySchedule['close'];
    if (openTime == null || closeTime == null) return false;
    final nowTime =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    return nowTime.compareTo(openTime) >= 0 &&
        nowTime.compareTo(closeTime) <= 0;
  }

  static final _timeFormat = RegExp(r'^\d{2}:\d{2}$');

  factory Restaurant.fromJson(Map<String, dynamic> j) {
    Map<String, Map<String, String>>? hours;
    if (j['opening_hours'] != null && j['opening_hours'] is Map) {
      hours = {};
      (j['opening_hours'] as Map).forEach((k, v) {
        if (v is Map) {
          final open = v['open']?.toString() ?? '';
          final close = v['close']?.toString() ?? '';
          // Only include valid HH:MM entries
          if (_timeFormat.hasMatch(open) && _timeFormat.hasMatch(close)) {
            hours![k.toString()] = {'open': open, 'close': close};
          }
        }
      });
    }
    return Restaurant(
      id: _str(j, 'id') ?? '',
      name: _str(j, 'name') ?? '',
      lat: _num(j, 'lat'),
      lng: _num(j, 'lng'),
      address: _str(j, 'address'),
      isOpen: j['is_open'] as bool? ?? false,
      partnerId: _str(j, 'partner_id'),
      prepSpeedMinutes: _int(j, 'prep_speed_minutes'),
      deliveryRadiusKm: _num(j, 'delivery_radius_km'),
      rating: _num(j, 'rating'),
      reviewCount: _int(j, 'review_count'),
      imageUrl: _str(j, 'image_url'),
      category: _str(j, 'category'),
      openingHours: hours,
      minOrder: _num(j, 'min_order'),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'address': address,
        'is_open': isOpen,
        if (partnerId != null) 'partner_id': partnerId,
        'prep_speed_minutes': prepSpeedMinutes,
        'delivery_radius_km': deliveryRadiusKm,
        'rating': rating,
        'review_count': reviewCount,
        'image_url': imageUrl,
        if (category != null) 'category': category,
        if (openingHours != null) 'opening_hours': openingHours,
        if (minOrder != null) 'min_order': minOrder,
      };
}

class MenuGroup {
  final String id;
  final String restaurantId;
  final String name;
  final int sortOrder;
  MenuGroup(
      {required this.id,
      required this.restaurantId,
      required this.name,
      required this.sortOrder});
  factory MenuGroup.fromJson(Map<String, dynamic> j) => MenuGroup(
        id: _str(j, 'id') ?? '',
        restaurantId: _str(j, 'restaurant_id') ?? '',
        name: _str(j, 'name') ?? '',
        sortOrder: _int(j, 'sort_order') ?? 0,
      );
}

/// Modifier option within a group (e.g. "גדול" +5 ₪)
class ModifierOption {
  final String id;
  final String name;
  final double price;
  ModifierOption({required this.id, required this.name, required this.price});
  factory ModifierOption.fromJson(Map<String, dynamic> j) => ModifierOption(
        id: _str(j, 'id') ?? '',
        name: _str(j, 'name') ?? '',
        price: _num(j, 'price') ?? 0,
      );
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'price': price};
}

/// Modifier group (e.g. "גודל" with options small/large)
class ModifierGroup {
  final String id;
  final String name;
  final int min;
  final int max;
  final List<ModifierOption> options;
  ModifierGroup(
      {required this.id,
      required this.name,
      required this.min,
      required this.max,
      required this.options});
  factory ModifierGroup.fromJson(Map<String, dynamic> j) {
    final opts = j['options'] as List?;
    return ModifierGroup(
      id: _str(j, 'id') ?? '',
      name: _str(j, 'name') ?? '',
      min: _int(j, 'min') ?? 0,
      max: _int(j, 'max') ?? 1,
      options: opts
              ?.map((e) =>
                  ModifierOption.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
    );
  }
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'min': min,
        'max': max,
        'options': options.map((o) => o.toJson()).toList(),
      };
}

/// Menu item modifiers definition (groups + options)
class MenuItemModifiers {
  final List<ModifierGroup> groups;
  MenuItemModifiers({required this.groups});
  factory MenuItemModifiers.fromJson(Map<String, dynamic>? j) {
    if (j == null) return MenuItemModifiers(groups: []);
    final g = j['groups'] as List?;
    return MenuItemModifiers(
      groups: g
              ?.map((e) =>
                  ModifierGroup.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
    );
  }
  Map<String, dynamic> toJson() =>
      {'groups': groups.map((g) => g.toJson()).toList()};
}

/// Selected modifier at order time (snapshot)
class SelectedModifier {
  final String groupId;
  final String optionId;
  final String name;
  final double price;
  SelectedModifier(
      {required this.groupId,
      required this.optionId,
      required this.name,
      required this.price});
  factory SelectedModifier.fromJson(Map<String, dynamic> j) => SelectedModifier(
        groupId: _str(j, 'groupId') ?? _str(j, 'group_id') ?? '',
        optionId: _str(j, 'optionId') ?? _str(j, 'option_id') ?? '',
        name: _str(j, 'name') ?? '',
        price: _num(j, 'price') ?? 0,
      );
  Map<String, dynamic> toJson() =>
      {'group_id': groupId, 'option_id': optionId, 'name': name, 'price': price};
}

/// Order item modifiers snapshot (selected options)
class OrderItemModifiers {
  final List<SelectedModifier> selected;
  OrderItemModifiers({required this.selected});
  factory OrderItemModifiers.fromJson(Map<String, dynamic>? j) {
    if (j == null) return OrderItemModifiers(selected: []);
    final s = j['selected'] as List?;
    return OrderItemModifiers(
      selected: s
              ?.map((e) => SelectedModifier.fromJson(
                  Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
    );
  }
  Map<String, dynamic> toJson() =>
      {'selected': selected.map((s) => s.toJson()).toList()};
}

/// Sum of modifier prices for checkout/display.
///
/// Used when computing cart totals and checkout amounts.
double computeModifiersTotal(List<SelectedModifier> selected) =>
    selected.fold(0.0, (sum, s) => sum + s.price);

/// Format order item modifiers for display (e.g. "גדול, תוספת גבינה +3 ₪").
///
/// Used in order confirmation and cart display. Handles price display for selected options.
String formatOrderItemModifiersForDisplay(Map<String, dynamic>? modifiers) {
  if (modifiers == null) return '';
  final oim = OrderItemModifiers.fromJson(modifiers);
  if (oim.selected.isEmpty) return '';
  return oim.selected
      .map((s) =>
          s.name + (s.price > 0 ? ' +${formatPrice(s.price)}' : ''))
      .join(', ');
}

class MenuItem {
  final String id;
  final String groupId;
  final String name;
  final double price;
  final String? description;
  final String? imageUrl;
  final Map<String, dynamic>? modifiers;
  final int? prepTimeMinutes;
  final String? category;
  final bool isAvailable;
  MenuItem({
    required this.id,
    required this.groupId,
    required this.name,
    required this.price,
    this.description,
    this.imageUrl,
    this.modifiers,
    this.prepTimeMinutes,
    this.category,
    this.isAvailable = true,
  });
  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: _str(j, 'id') ?? '',
        groupId: _str(j, 'group_id') ?? '',
        name: _str(j, 'name') ?? '',
        price: _num(j, 'price') ?? 0,
        description: _str(j, 'description'),
        imageUrl: _str(j, 'image_url'),
        modifiers: j['modifiers'] != null
            ? Map<String, dynamic>.from(j['modifiers'] as Map)
            : null,
        prepTimeMinutes: _int(j, 'prep_time_minutes'),
        category: _str(j, 'category'),
        isAvailable: j['is_available'] as bool? ?? true,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'group_id': groupId,
        'name': name,
        'price': price,
        'description': description,
        'image_url': imageUrl,
        'modifiers': modifiers,
        'prep_time_minutes': prepTimeMinutes,
        'category': category,
        'is_available': isAvailable,
      };

  /// Parsed modifiers (groups + options) if present
  MenuItemModifiers? get modifiersDef =>
      modifiers != null && modifiers!.isNotEmpty
          ? MenuItemModifiers.fromJson(Map<String, dynamic>.from(modifiers!))
          : null;
}

/// Order status state machine per document
const orderStatusFlow = [
  'CREATED',
  'CONFIRMED',
  'REJECTED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
  'CANCELLED',
];

/// Forward-only delivery status flow (excluding terminal REJECTED/CANCELLED).
const deliveryStatusFlow = [
  'CREATED',
  'CONFIRMED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
];

/// Pickup status flow (no OUT_FOR_DELIVERY step).
const pickupStatusFlow = [
  'CREATED',
  'CONFIRMED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'DELIVERED',
];

/// Terminal states that cannot transition further.
const terminalStatuses = {'DELIVERED', 'REJECTED', 'CANCELLED'};

/// Returns valid next statuses from a given status.
Set<String> validNextStatuses(String current) {
  if (terminalStatuses.contains(current)) return {};
  final idx = deliveryStatusFlow.indexOf(current);
  if (idx < 0) return {'CANCELLED'};
  final next = <String>{};
  if (idx + 1 < deliveryStatusFlow.length) {
    next.add(deliveryStatusFlow[idx + 1]);
  }
  // REJECTED only from CREATED
  if (current == 'CREATED') {
    next.add('REJECTED');
  }
  // CANCELLED allowed from any non-terminal state
  next.add('CANCELLED');
  return next;
}

class Order {
  final String id;
  final int? orderNumber;
  final String customerId;
  final String? customerName;
  final String restaurantId;
  final String? courierId;
  final String status;
  final String deliveryAddress;
  final String? deliveryNotes;
  final double total;
  final double? deliveryFee;
  final int? etaMinutes;
  final int? prepMinutes; // Partner-selected prep time when approving (5–60)
  final String? paymentStatus;
  final String? paymentMethod; // 'cash' | 'credit_card'
  final String? orderType; // 'delivery' | 'pickup'
  final String? invoiceRef;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Restaurant? restaurant;
  final List<OrderItem>? items;
  final CourierLocation? courierLocation;
  Order({
    required this.id,
    this.orderNumber,
    required this.customerId,
    this.customerName,
    required this.restaurantId,
    this.courierId,
    required this.status,
    required this.deliveryAddress,
    this.deliveryNotes,
    required this.total,
    this.deliveryFee,
    this.etaMinutes,
    this.prepMinutes,
    this.paymentStatus,
    this.paymentMethod,
    this.orderType,
    this.invoiceRef,
    this.createdAt,
    this.updatedAt,
    this.restaurant,
    this.items,
    this.courierLocation,
  });
  factory Order.fromJson(Map<String, dynamic> j) {
    final itemsList = j['order_items'] as List?;
    return Order(
      id: _str(j, 'id') ?? '',
      orderNumber: _int(j, 'order_number'),
      customerId: _str(j, 'customer_id') ?? '',
      customerName: _str(j, 'customer_name'),
      restaurantId: _str(j, 'restaurant_id') ?? '',
      courierId: _str(j, 'courier_id'),
      status: _str(j, 'status') ?? 'CREATED',
      deliveryAddress: _str(j, 'delivery_address') ?? '',
      deliveryNotes: _str(j, 'delivery_notes'),
      total: _num(j, 'total') ?? 0,
      deliveryFee: _num(j, 'delivery_fee'),
      etaMinutes: _int(j, 'eta_minutes'),
      prepMinutes: _int(j, 'prep_minutes'),
      paymentStatus: _str(j, 'payment_status'),
      paymentMethod: _str(j, 'payment_method'),
      orderType: _str(j, 'order_type'),
      invoiceRef: _str(j, 'invoice_ref'),
      createdAt: _dateTime(j, 'created_at'),
      updatedAt: _dateTime(j, 'updated_at'),
      restaurant: j['restaurants'] != null
          ? Restaurant.fromJson(
              Map<String, dynamic>.from(j['restaurants'] as Map))
          : null,
      items: itemsList != null
          ? (itemsList)
              .map((e) =>
                  OrderItem.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : null,
      courierLocation: j['courier_locations'] != null
          ? CourierLocation.fromJson(
              Map<String, dynamic>.from(j['courier_locations'] as Map))
          : null,
    );
  }

  /// Display label for order (numeric if available, else hex prefix).
  String get displayNumber =>
      orderNumber != null ? '#$orderNumber' : '#${id.substring(0, 8)}';
}

class OrderItem {
  final String id;
  final String orderId;
  final String menuItemId;
  final int quantity;
  final double priceSnapshot;
  final Map<String, dynamic>? modifiers;
  final String? pickingStatus;
  final MenuItem? menuItem;
  OrderItem({
    required this.id,
    required this.orderId,
    required this.menuItemId,
    required this.quantity,
    required this.priceSnapshot,
    this.modifiers,
    this.pickingStatus,
    this.menuItem,
  });
  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        id: _str(j, 'id') ?? '',
        orderId: _str(j, 'order_id') ?? '',
        menuItemId: _str(j, 'menu_item_id') ?? '',
        quantity: _int(j, 'quantity') ?? 1,
        priceSnapshot: _num(j, 'price_snapshot') ?? 0,
        modifiers: j['modifiers'] != null
            ? Map<String, dynamic>.from(j['modifiers'] as Map)
            : null,
        pickingStatus: _str(j, 'picking_status'),
        menuItem: j['menu_items'] != null
            ? MenuItem.fromJson(
                Map<String, dynamic>.from(j['menu_items'] as Map))
            : null,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'order_id': orderId,
        'menu_item_id': menuItemId,
        'quantity': quantity,
        'price_snapshot': priceSnapshot,
        'modifiers': modifiers,
      };
}

class CourierLocation {
  final String id;
  final String courierId;
  final String orderId;
  final double lat;
  final double lng;
  final DateTime? updatedAt;
  CourierLocation(
      {required this.id,
      required this.courierId,
      required this.orderId,
      required this.lat,
      required this.lng,
      this.updatedAt});
  factory CourierLocation.fromJson(Map<String, dynamic> j) => CourierLocation(
        id: _str(j, 'id') ?? '',
        courierId: _str(j, 'courier_id') ?? '',
        orderId: _str(j, 'order_id') ?? '',
        lat: _num(j, 'lat') ?? 0,
        lng: _num(j, 'lng') ?? 0,
        updatedAt: _dateTime(j, 'updated_at'),
      );
}

/// Customer saved address (user_addresses table) for geo search and pre-checkout ETA
class UserAddress {
  final String id;
  final String userId;
  final String? label;
  final String addressText;
  final double? lat;
  final double? lng;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  UserAddress({
    required this.id,
    required this.userId,
    this.label,
    required this.addressText,
    this.lat,
    this.lng,
    this.createdAt,
    this.updatedAt,
  });
  factory UserAddress.fromJson(Map<String, dynamic> j) => UserAddress(
        id: _str(j, 'id') ?? '',
        userId: _str(j, 'user_id') ?? '',
        label: _str(j, 'label'),
        addressText: _str(j, 'address_text') ?? '',
        lat: _num(j, 'lat'),
        lng: _num(j, 'lng'),
        createdAt: _dateTime(j, 'created_at'),
        updatedAt: _dateTime(j, 'updated_at'),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'label': label,
        'address_text': addressText,
        'lat': lat,
        'lng': lng,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };
}

/// Promo code for checkout discounts (admin-managed)
class PromoCode {
  final String id;
  final String code;
  final String discountType;
  final double value;
  final DateTime? validUntil;
  final int? usageLimit;
  final DateTime? createdAt;
  PromoCode({
    required this.id,
    required this.code,
    required this.discountType,
    required this.value,
    this.validUntil,
    this.usageLimit,
    this.createdAt,
  });
  factory PromoCode.fromJson(Map<String, dynamic> j) => PromoCode(
        id: _str(j, 'id') ?? '',
        code: _str(j, 'code') ?? '',
        discountType: _str(j, 'discount_type') ?? 'fixed',
        value: _num(j, 'value') ?? 0,
        validUntil: _dateTime(j, 'valid_until'),
        usageLimit: _int(j, 'usage_limit'),
        createdAt: _dateTime(j, 'created_at'),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'discount_type': discountType,
        'value': value,
        'valid_until': validUntil?.toUtc().toIso8601String(),
        'usage_limit': usageLimit,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };
}

/// Order review (customer rating + comment after delivery)
class OrderReview {
  final String id;
  final String orderId;
  final String customerId;
  final String restaurantId;
  final int rating;
  final String? comment;
  final DateTime? createdAt;
  OrderReview({
    required this.id,
    required this.orderId,
    required this.customerId,
    required this.restaurantId,
    required this.rating,
    this.comment,
    this.createdAt,
  });
  factory OrderReview.fromJson(Map<String, dynamic> j) => OrderReview(
        id: _str(j, 'id') ?? '',
        orderId: _str(j, 'order_id') ?? '',
        customerId: _str(j, 'customer_id') ?? '',
        restaurantId: _str(j, 'restaurant_id') ?? '',
        rating: _int(j, 'rating') ?? 0,
        comment: _str(j, 'comment'),
        createdAt: _dateTime(j, 'created_at'),
      );
  Map<String, dynamic> toJson() => {
        'order_id': orderId,
        'customer_id': customerId,
        'restaurant_id': restaurantId,
        'rating': rating,
        if (comment != null) 'comment': comment,
      };
}

/// Dispute (admin module): order_id, raised_by, type, description, status, resolved_at/resolved_by
class Dispute {
  final String id;
  final String orderId;
  final String raisedBy;
  final String? type;
  final String? description;
  final List<dynamic>? attachmentsUrls;
  final String status;
  final DateTime? createdAt;
  final DateTime? resolvedAt;
  final String? resolvedBy;
  Dispute({
    required this.id,
    required this.orderId,
    required this.raisedBy,
    this.type,
    this.description,
    this.attachmentsUrls,
    required this.status,
    this.createdAt,
    this.resolvedAt,
    this.resolvedBy,
  });
  factory Dispute.fromJson(Map<String, dynamic> j) => Dispute(
        id: _str(j, 'id') ?? '',
        orderId: _str(j, 'order_id') ?? '',
        raisedBy: _str(j, 'raised_by') ?? '',
        type: _str(j, 'type'),
        description: _str(j, 'description'),
        attachmentsUrls: j['attachments_urls'] as List<dynamic>?,
        status: _str(j, 'status') ?? 'open',
        createdAt: _dateTime(j, 'created_at'),
        resolvedAt: _dateTime(j, 'resolved_at'),
        resolvedBy: _str(j, 'resolved_by'),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'order_id': orderId,
        'raised_by': raisedBy,
        'type': type,
        'description': description,
        'attachments_urls': attachmentsUrls,
        'status': status,
        'created_at': createdAt?.toIso8601String(),
        'resolved_at': resolvedAt?.toIso8601String(),
        'resolved_by': resolvedBy,
      };
}
