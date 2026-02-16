import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'screens/accessibility_statement_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/available_screen.dart';
import 'screens/active_delivery_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final uid = currentUserId;
      final path = state.uri.path;
      if (uid == null && path != '/auth') return '/auth';
      if (uid != null && path == '/auth') return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/auth', builder: (context, state) => const AuthScreen()),
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/available',
        builder: (context, state) => const AvailableScreen(),
      ),
      GoRoute(
        path: '/active',
        builder: (context, state) => const ActiveDeliveryScreen(),
      ),
      GoRoute(
        path: '/accessibility',
        builder: (context, state) => const AccessibilityStatementScreen(),
      ),
    ],
  );
});
