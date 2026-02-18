import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';

class SavedAddress {
  final String id;
  final String label;
  final String address;
  final double? lat;
  final double? lng;
  final bool isDefault;

  SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    this.lat,
    this.lng,
    this.isDefault = false,
  });

  factory SavedAddress.fromJson(Map<String, dynamic> j) => SavedAddress(
        id: j['id'] as String? ?? '',
        label: j['label'] as String? ?? '',
        address: j['address'] as String? ?? '',
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        isDefault: j['is_default'] as bool? ?? false,
      );
}

final savedAddressesProvider =
    FutureProvider.autoDispose<List<SavedAddress>>((ref) async {
  final uid = currentUserId;
  if (uid == null) return [];
  final res = await DeliverySupabase.client
      .from('saved_addresses')
      .select()
      .eq('customer_id', uid)
      .order('created_at');
  final list = (res as List)
      .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e)))
      .toList();
  // Default addresses first
  list.sort((a, b) {
    if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
    return 0;
  });
  return list;
});
