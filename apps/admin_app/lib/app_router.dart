import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'screens/accessibility_statement_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/users_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/restaurants_screen.dart';
import 'screens/promo_screen.dart';
import 'screens/disputes_screen.dart';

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
      GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
      GoRoute(path: '/users', builder: (context, state) => const UsersScreen()),
      GoRoute(
        path: '/orders',
        builder: (context, state) => const AdminOrdersScreen(),
      ),
      GoRoute(
        path: '/restaurants',
        builder: (context, state) => const RestaurantsScreen(),
      ),
      GoRoute(path: '/promo', builder: (context, state) => const PromoScreen()),
      GoRoute(
        path: '/disputes',
        builder: (context, state) => const DisputesScreen(),
      ),
      GoRoute(
        path: '/accessibility',
        builder: (context, state) => const AccessibilityStatementScreen(),
      ),
    ],
  );
});
