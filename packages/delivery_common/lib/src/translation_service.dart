import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Translation service that loads JSON translation bundles with a 3-tier fallback:
/// 1. SharedPreferences (cached from last successful remote fetch)
/// 2. Bundled assets (shipped with the app)
/// 3. Remote (Supabase Storage, checked on startup)
class TranslationService {
  static const _prefsKeyPrefix = 'translations_';
  static const _prefsVersionPrefix = 'translations_version_';
  static const _storageBucket = 'translations';

  Map<String, dynamic> _translations = {};
  String _currentLocale = 'he';
  int _currentVersion = 0;

  /// Creates a [TranslationService] with the bundled Hebrew fallback loaded
  /// synchronously from a pre-cached map. Use this when the async [init]
  /// hasn't completed yet.
  TranslationService.fallback() {
    _currentLocale = 'he';
    _translations = _bundledFallback;
  }

  TranslationService();

  /// In-memory Hebrew fallback populated on first [init] or asset load.
  static Map<String, dynamic> _bundledFallback = {};

  /// Whether the fallback has been loaded from assets at least once.
  static bool _fallbackLoaded = false;

  /// Pre-loads the bundled Hebrew JSON into memory. Call once at app start.
  static Future<void> preloadFallback() async {
    if (_fallbackLoaded) return;
    try {
      final jsonStr = await rootBundle
          .loadString('packages/delivery_common/assets/translations/he.json');
      _bundledFallback = json.decode(jsonStr) as Map<String, dynamic>;
      _fallbackLoaded = true;
    } catch (e) {
      debugPrint('TranslationService preloadFallback asset load error: $e');
    }
  }

  /// Initialize the translation service for [locale].
  ///
  /// 1. Loads cached translations from SharedPreferences (instant).
  /// 2. Falls back to bundled asset if no cache.
  /// 3. Fires a background check for remote updates.
  Future<void> init({required String locale}) async {
    _currentLocale = locale;

    // Ensure fallback is loaded
    await preloadFallback();

    // Try SharedPreferences cache first
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('$_prefsKeyPrefix$locale');
    if (cached != null) {
      try {
        _translations = json.decode(cached) as Map<String, dynamic>;
        _currentVersion =
            prefs.getInt('$_prefsVersionPrefix$locale') ?? 0;
      } catch (e) {
        debugPrint('TranslationService init cached decode error: $e');
        _translations = {};
      }
    }

    // If no cached data, load from bundled asset
    if (_translations.isEmpty) {
      try {
        final jsonStr = await rootBundle.loadString(
            'packages/delivery_common/assets/translations/$locale.json');
        _translations = json.decode(jsonStr) as Map<String, dynamic>;
      } catch (e) {
        debugPrint('TranslationService init bundled asset load error: $e');
        if (locale != 'he') {
          _translations = _bundledFallback;
        }
      }
    }

    // If still empty and we have the fallback, use it
    if (_translations.isEmpty && _bundledFallback.isNotEmpty) {
      _translations = _bundledFallback;
    }
  }

  /// Look up a translation by dot-separated key path (e.g. `'auth.signIn'`).
  ///
  /// Supports `{placeholder}` interpolation via [args]:
  /// ```dart
  /// tr('order.itemCount', args: {'count': '5'})
  /// // JSON: "order.itemCount": "{count} items"
  /// // Returns: "5 items"
  /// ```
  ///
  /// If the key is not found, falls back to Hebrew bundled translations.
  /// If still not found, returns the key itself.
  String tr(String key, {Map<String, String>? args}) {
    var value = _resolve(key, _translations);

    // Fallback to Hebrew if key not found in current locale
    if (value == null && _translations != _bundledFallback) {
      value = _resolve(key, _bundledFallback);
    }

    if (value == null) return key;

    // Apply argument interpolation
    if (args != null) {
      var result = value;
      for (final entry in args.entries) {
        result = result.replaceAll('{${entry.key}}', entry.value);
      }
      return result;
    }
    return value;
  }

  /// Resolve a dot-separated key in a nested map.
  String? _resolve(String key, Map<String, dynamic> map) {
    final parts = key.split('.');
    dynamic current = map;
    for (final part in parts) {
      if (current is Map<String, dynamic>) {
        current = current[part];
      } else {
        return null;
      }
    }
    return current is String ? current : null;
  }

  /// Check Supabase for a newer translation version and download if available.
  Future<void> checkForUpdates() async {
    try {
      final client = Supabase.instance.client;

      // Query the version table
      final response = await client
          .from('translation_versions')
          .select('version')
          .eq('locale', _currentLocale)
          .maybeSingle();

      if (response == null) return;

      final remoteVersion = response['version'] as int? ?? 0;
      if (remoteVersion <= _currentVersion) return;

      // Download new translation file from Storage
      final bytes = await client.storage
          .from(_storageBucket)
          .download('$_currentLocale.json');

      final jsonStr = utf8.decode(bytes);
      final newTranslations =
          json.decode(jsonStr) as Map<String, dynamic>;

      // Update in-memory and persist
      _translations = newTranslations;
      _currentVersion = remoteVersion;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          '$_prefsKeyPrefix$_currentLocale', jsonStr);
      await prefs.setInt(
          '$_prefsVersionPrefix$_currentLocale', remoteVersion);
    } catch (e) {
      debugPrint('TranslationService _checkRemoteUpdates error: $e');
    }
  }

  /// Force reload translations from Supabase Storage, ignoring version check.
  Future<void> forceRefresh() async {
    try {
      final client = Supabase.instance.client;
      final bytes = await client.storage
          .from(_storageBucket)
          .download('$_currentLocale.json');

      final jsonStr = utf8.decode(bytes);
      final newTranslations =
          json.decode(jsonStr) as Map<String, dynamic>;

      _translations = newTranslations;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          '$_prefsKeyPrefix$_currentLocale', jsonStr);
    } catch (e) {
      debugPrint('TranslationService forceRefresh error: $e');
    }
  }

  /// The currently loaded locale code.
  String get currentLocale => _currentLocale;
}
