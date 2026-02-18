import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';

final profileProvider = FutureProvider.autoDispose<Profile?>((ref) async {
  final uid = currentUserId;
  if (uid == null) return null;
  final res = await DeliverySupabase.client
      .from('profiles')
      .select()
      .eq('id', uid)
      .maybeSingle();
  if (res == null) return null;
  return Profile.fromJson(res);
});
