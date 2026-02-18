import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_client.dart';
import 'translation_service.dart';
import 'strings.dart';

/// Supported locales for the Delivery platform (bundled fallback).
const supportedLocales = [
  Locale('he', 'IL'),
  Locale('en', 'US'),
  Locale('ar', 'SA'),
];

/// Language codes that use right-to-left text direction.
const rtlLanguages = {'he', 'ar'};

/// Available locales fetched from the server (`translation_versions` table).
/// Falls back to [supportedLocales] on error or when offline.
final availableLocalesProvider = FutureProvider<List<Locale>>((ref) async {
  try {
    final res = await DeliverySupabase.client
        .from('translation_versions')
        .select('locale');
    final rows = res as List<dynamic>;
    if (rows.isEmpty) {
      return List<Locale>.from(supportedLocales);
    }
    final locales = <Locale>[];
    for (final row in rows) {
      final code = (row as Map<String, dynamic>)['locale'] as String;
      final match = supportedLocales.where((l) => l.languageCode == code);
      if (match.isNotEmpty) {
        locales.add(match.first);
      } else {
        locales.add(Locale(code));
      }
    }
    return locales;
  } catch (e) {
    debugPrint('availableLocalesProvider error: $e');
    return List<Locale>.from(supportedLocales);
  }
});

const _prefsLocaleKey = 'app_locale';

/// Display name for each supported locale.
String localeDisplayName(Locale locale) {
  switch (locale.languageCode) {
    case 'he':
      return 'עברית';
    case 'en':
      return 'English';
    case 'ar':
      return 'العربية';
    default:
      return locale.languageCode;
  }
}

/// Current locale — persisted to SharedPreferences, auto-detects device
/// language on first launch.
final localeProvider =
    NotifierProvider<LocaleNotifier, Locale>(LocaleNotifier.new);

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    _load();
    return const Locale('he', 'IL');
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsLocaleKey);
    if (saved != null) {
      // User has an explicit choice — use it
      final match = supportedLocales.where(
        (l) => l.languageCode == saved,
      );
      if (match.isNotEmpty) {
        state = match.first;
        return;
      }
    }

    // Auto-detect device locale on first launch
    final deviceLocale =
        WidgetsBinding.instance.platformDispatcher.locale;
    final match = supportedLocales.where(
      (l) => l.languageCode == deviceLocale.languageCode,
    );
    if (match.isNotEmpty) {
      state = match.first;
    }
    // Otherwise keep Hebrew as default
  }

  /// Change the app's locale. Persists to SharedPreferences and reloads
  /// translations.
  Future<void> setLocale(Locale locale) async {
    state = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsLocaleKey, locale.languageCode);

    // Reload the global translation service for the new locale
    final svc = TranslationService();
    await svc.init(locale: locale.languageCode);
    setGlobalTranslationService(svc);

    // Fire-and-forget remote update check
    svc.checkForUpdates();
  }
}

/// Initializes the translation system. Call from main() after
/// [DeliverySupabase.init].
///
/// 1. Pre-loads the bundled Hebrew fallback.
/// 2. Reads the saved locale from SharedPreferences (or detects device locale).
/// 3. Initializes [TranslationService] for that locale.
/// 4. Sets the global translation service used by [strings.dart].
/// 5. Fires a background check for remote updates.
///
/// Returns the [Locale] that was loaded.
Future<Locale> initTranslations() async {
  await TranslationService.preloadFallback();

  // Determine locale
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString(_prefsLocaleKey);
  Locale locale = const Locale('he', 'IL');

  if (saved != null) {
    final match = supportedLocales.where(
      (l) => l.languageCode == saved,
    );
    if (match.isNotEmpty) {
      locale = match.first;
    }
  } else {
    final deviceLocale =
        WidgetsBinding.instance.platformDispatcher.locale;
    final match = supportedLocales.where(
      (l) => l.languageCode == deviceLocale.languageCode,
    );
    if (match.isNotEmpty) {
      locale = match.first;
    }
  }

  // Init the service
  final svc = TranslationService();
  await svc.init(locale: locale.languageCode);
  setGlobalTranslationService(svc);

  // Check for remote updates in the background
  svc.checkForUpdates();

  return locale;
}
