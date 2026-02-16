import 'supabase_client.dart';
import 'models.dart';

/// Get current user id or null
String? get currentUserId => DeliverySupabase.auth.currentUser?.id;

/// Get current profile from public.profiles
Future<Profile?> getCurrentProfile() async {
  final uid = currentUserId;
  if (uid == null) return null;
  final res = await DeliverySupabase.client
      .from('profiles')
      .select()
      .eq('id', uid)
      .maybeSingle();
  if (res == null) return null;
  try {
    return Profile.fromJson(Map<String, dynamic>.from(res as Map));
  } catch (_) {
    return null;
  }
}

/// Set profile role (e.g. after signup for partner/courier). Requires RLS or service role.
Future<void> setProfileRole(String userId, String role) async {
  await DeliverySupabase.client.from('profiles').update({
    'role': role,
    'updated_at': DateTime.now().toIso8601String()
  }).eq('id', userId);
}
