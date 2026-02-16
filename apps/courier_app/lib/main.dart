import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'app_router.dart';
import 'courier_location_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final url = const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  final anonKey = const String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
  validateSupabaseConfig(url, anonKey);
  await DeliverySupabase.init(url: url, anonKey: anonKey);
  if (!kIsWeb) {
    await initCourierLocationService();
    final notifPermission = await FlutterForegroundTask.checkNotificationPermission();
    if (notifPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
  }
  final dsn = const String.fromEnvironment('SENTRY_DSN', defaultValue: '');
  if (dsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = dsn;
        options.tracesSampleRate = 0.2;
        options.environment = const String.fromEnvironment('FLUTTER_ENV', defaultValue: 'development');
      },
      appRunner: () => runApp(const ProviderScope(child: CourierApp())),
    );
  } else {
    runApp(const ProviderScope(child: CourierApp()));
  }
}

class CourierApp extends ConsumerWidget {
  const CourierApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Delivery Courier',
      locale: const Locale('he', 'IL'),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      theme: AppTheme.getAppTheme(isDark: false, seedColor: Colors.orange),
      darkTheme: AppTheme.getAppTheme(isDark: true, seedColor: Colors.orange),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
