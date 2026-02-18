import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'app_router.dart';
import 'providers/theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Show visible error instead of white screen when a widget throws
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.error_outline, size: 48, color: Colors.red[700]),
                const SizedBox(height: 12),
                Text(
                  globalTranslationService.tr('customer.main.displayError'),
                  style: TextStyle(fontSize: 18, color: Colors.grey[800]),
                ),
                const SizedBox(height: 8),
                Text(details.exceptionAsString(), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => WidgetsBinding.instance.reassembleApplication(),
                  child: Text(globalTranslationService.tr('common.retry')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  };
  final url = const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  final anonKey = const String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  if (url.isEmpty || anonKey.isEmpty) {
    runApp(const _ConfigErrorApp());
    return;
  }
  try {
    validateSupabaseConfig(url, anonKey);
    await DeliverySupabase.init(url: url, anonKey: anonKey);
    await initTranslations();
  } catch (e, st) {
    runApp(_InitErrorApp(message: e.toString(), stackTrace: st.toString()));
    return;
  }
  const app = ProviderScope(child: CustomerApp());
  final dsn = const String.fromEnvironment('SENTRY_DSN', defaultValue: '');
  if (dsn.isNotEmpty) {
    try {
      await SentryFlutter.init((options) {
        options.dsn = dsn;
        options.tracesSampleRate = 0.2;
        options.environment = const String.fromEnvironment(
          'FLUTTER_ENV',
          defaultValue: 'development',
        );
      }, appRunner: () => runApp(app));
    } catch (e) {
      debugPrint('customer_app Sentry init error: $e');
      runApp(app);
    }
  } else {
    runApp(app);
  }
}

/// Shown when Supabase init or config fails (avoids white screen).
class _InitErrorApp extends StatelessWidget {
  const _InitErrorApp({required this.message, required this.stackTrace});
  final String message;
  final String stackTrace;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Delivery',
      locale: const Locale('he', 'IL'),
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.red[700]),
                const SizedBox(height: 16),
                Text(
                  globalTranslationService.tr('customer.main.initError'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(message, style: Theme.of(context).textTheme.bodyMedium),
                if (stackTrace.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(stackTrace,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when SUPABASE_URL / SUPABASE_ANON_KEY are not set (e.g. running without --dart-define).
class _ConfigErrorApp extends StatelessWidget {
  const _ConfigErrorApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Delivery',
      locale: const Locale('he', 'IL'),
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.settings_suggest, size: 64, color: Colors.grey[600]),
                const SizedBox(height: 24),
                Text(
                  globalTranslationService.tr('customer.main.missingConfig'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  globalTranslationService.tr('customer.main.configInstructions'),
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CustomerApp extends ConsumerWidget {
  const CustomerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isRtl = rtlLanguages.contains(locale.languageCode);
    return MaterialApp.router(
      title: 'Delivery',
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: child!,
      ),
      theme: AppTheme.getAppTheme(
        isDark: false,
        seedColor: const Color(0xFF00A878),
      ),
      darkTheme: AppTheme.getAppTheme(
        isDark: true,
        seedColor: const Color(0xFF00A878),
      ),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
