import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/restaurant_menu_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/order_track_screen.dart';
import 'screens/loyalty_screen.dart';
import 'screens/accessibility_statement_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final uid = currentUserId;
      final path = state.uri.path;
      if (uid == null && path != '/auth') return '/auth';
      if (uid != null && path == '/auth') return '/';
      // Guard against empty path params (e.g. /order/ or /restaurant/)
      final orderId = state.pathParameters['id'];
      final restId = state.pathParameters['restaurantId'];
      if ((path.startsWith('/order') || path.startsWith('/restaurant')) && (orderId == null || orderId.isEmpty)) return '/';
      if (path.startsWith('/cart') && (restId == null || restId.isEmpty)) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/auth', builder: (context, _) => const AuthScreen()),
      GoRoute(path: '/', builder: (context, _) => const HomeScreen()),
      GoRoute(path: '/restaurant/:id', builder: (context, state) => RestaurantMenuScreen(restaurantId: state.pathParameters['id']!)),
      GoRoute(path: '/cart/:restaurantId', builder: (context, state) => CartScreen(restaurantId: state.pathParameters['restaurantId']!)),
      GoRoute(path: '/orders', builder: (context, _) => const OrdersScreen()),
      GoRoute(path: '/rewards', builder: (context, _) => const LoyaltyScreen()),
      GoRoute(path: '/accessibility', builder: (context, _) => const AccessibilityStatementScreen()),
      GoRoute(path: '/order/:id', builder: (context, state) => OrderTrackScreen(orderId: state.pathParameters['id']!)),
    ],
  );
});
