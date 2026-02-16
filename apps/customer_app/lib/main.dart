import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final url = const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  final anonKey = const String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  validateSupabaseConfig(url, anonKey);
  await DeliverySupabase.init(url: url, anonKey: anonKey);
  const app = ProviderScope(child: CustomerApp());
  final dsn = const String.fromEnvironment('SENTRY_DSN', defaultValue: '');
  if (dsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = dsn;
      options.tracesSampleRate = 0.2;
      options.environment = const String.fromEnvironment(
        'FLUTTER_ENV',
        defaultValue: 'development',
      );
    }, appRunner: () => runApp(app));
  } else {
    runApp(app);
  }
}

class CustomerApp extends ConsumerWidget {
  const CustomerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Delivery',
      locale: const Locale('he', 'IL'),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      theme: AppTheme.getAppTheme(
        isDark: false,
        seedColor: const Color(0xFF00A878),
      ),
      darkTheme: AppTheme.getAppTheme(
        isDark: true,
        seedColor: const Color(0xFF00A878),
      ),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
