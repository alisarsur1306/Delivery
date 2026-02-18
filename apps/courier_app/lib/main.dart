import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'app_router.dart';
import 'courier_location_service.dart';

final _t = globalTranslationService;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final url = const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  final anonKey =
      const String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
  validateSupabaseConfig(url, anonKey);
  await DeliverySupabase.init(url: url, anonKey: anonKey);
  await initTranslations();
  if (!kIsWeb) {
    await initCourierLocationService();
    final notifPermission =
        await FlutterForegroundTask.checkNotificationPermission();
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
        options.environment = const String.fromEnvironment('FLUTTER_ENV',
            defaultValue: 'development');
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
    final locale = ref.watch(localeProvider);
    final isRtl = rtlLanguages.contains(locale.languageCode);
    return MaterialApp.router(
      title: 'Delivery Courier',
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: _ConnectivityWrapper(child: child!),
      ),
      theme: AppTheme.getAppTheme(isDark: false, seedColor: Colors.orange),
      darkTheme: AppTheme.getAppTheme(isDark: true, seedColor: Colors.orange),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

/// Wraps the entire app and shows a thin red "אין חיבור" banner at the top
/// whenever Supabase is unreachable. Connectivity is checked by attempting a
/// lightweight Supabase REST call every 10 seconds.
class _ConnectivityWrapper extends StatefulWidget {
  const _ConnectivityWrapper({required this.child});

  final Widget child;

  @override
  State<_ConnectivityWrapper> createState() => _ConnectivityWrapperState();
}

class _ConnectivityWrapperState extends State<_ConnectivityWrapper> {
  bool _isOnline = true;
  Timer? _pingTimer;

  @override
  void initState() {
    super.initState();
    _ping();
    _pingTimer = Timer.periodic(const Duration(seconds: 10), (_) => _ping());
  }

  @override
  void dispose() {
    _pingTimer?.cancel();
    super.dispose();
  }

  Future<void> _ping() async {
    try {
      // Lightweight read: select a single row from a public table.
      await DeliverySupabase.client
          .from('restaurants')
          .select('id')
          .limit(1)
          .timeout(const Duration(seconds: 5));
      if (mounted && !_isOnline) {
        setState(() => _isOnline = true);
      }
    } catch (_) {
      if (mounted && _isOnline) {
        setState(() => _isOnline = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Connectivity banner — shown only when offline.
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isOnline
              ? const SizedBox.shrink()
              : Material(
                  color: Colors.red.shade700,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 16, vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.wifi_off,
                              color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            _t.tr('courier.noConnection'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
