import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'app_router.dart';
import 'fcm_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final url = const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  final anonKey = const String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  validateSupabaseConfig(url, anonKey);
  await DeliverySupabase.init(url: url, anonKey: anonKey);
  await FcmService.init();
  await initTranslations();
  final dsn = const String.fromEnvironment('SENTRY_DSN', defaultValue: '');
  if (dsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = dsn;
      options.tracesSampleRate = 0.2;
      options.environment = const String.fromEnvironment(
        'FLUTTER_ENV',
        defaultValue: 'development',
      );
    }, appRunner: () => runApp(const ProviderScope(child: PartnerApp())));
  } else {
    runApp(const ProviderScope(child: PartnerApp()));
  }
}

class PartnerApp extends ConsumerWidget {
  const PartnerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isRtl = rtlLanguages.contains(locale.languageCode);
    return MaterialApp.router(
      title: 'Delivery Partner',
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
      theme: AppTheme.getAppTheme(isDark: false, seedColor: Colors.green),
      darkTheme: AppTheme.getAppTheme(isDark: true, seedColor: Colors.green),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
