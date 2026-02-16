import 'package:supabase_flutter/supabase_flutter.dart';

/// Validates Supabase config. Throws [StateError] if [url] or [anonKey] is empty.
/// Call before [DeliverySupabase.init] in app main().
void validateSupabaseConfig(String url, String anonKey) {
  if (url.isEmpty || anonKey.isEmpty) {
    throw StateError(
      'SUPABASE_URL and SUPABASE_ANON_KEY must be set via --dart-define',
    );
  }
}

/// Supabase client singleton. Call [init] from main() of each app.
/// Requires non-empty [url] and [anonKey]; use String.fromEnvironment in main().
class DeliverySupabase {
  static Future<void> init(
      {required String url, required String anonKey}) async {
    validateSupabaseConfig(url, anonKey);
    await Supabase.initialize(url: url, anonKey: anonKey);
  }

  static GoTrueClient get auth => Supabase.instance.client.auth;
  static SupabaseClient get client => Supabase.instance.client;
}
