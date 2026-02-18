import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/restaurant_menu_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/order_track_screen.dart';
import 'screens/loyalty_screen.dart';
import 'screens/accessibility_statement_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/rate_order_screen.dart';
import 'screens/onboarding_screen.dart';

final _t = globalTranslationService;

Page<void> _fadePage(Widget child, GoRouterState state) {
  return CustomTransitionPage(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
    transitionDuration: DesignTokens.normalDuration,
  );
}

/// Shell widget that wraps the 4 main tabs with a persistent BottomNavigationBar.
class _MainShell extends StatelessWidget {
  const _MainShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        items: [
          BottomNavBarItem(
            icon: Icons.home,
            label: _t.tr('customer.home.navHome'),
          ),
          BottomNavBarItem(
            icon: Icons.receipt_long,
            label: _t.tr('customer.home.navOrders'),
          ),
          BottomNavBarItem(
            icon: Icons.card_giftcard,
            label: _t.tr('customer.home.navRewards'),
          ),
          BottomNavBarItem(
            icon: Icons.person,
            label: _t.tr('customer.home.navProfile'),
          ),
        ],
      ),
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 48, color: Colors.grey[600]),
              const SizedBox(height: 16),
              Text(
                _t.tr('error.pageLoadError'),
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                state.error?.toString() ?? state.uri.path,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => context.go('/'),
                child: Text(_t.tr('common.backToHome')),
              ),
            ],
          ),
        ),
      ),
    ),
    redirect: (context, state) async {
      final uid = currentUserId;
      final path = state.uri.path;

      // Unauthenticated users go to /auth (except when already there).
      if (uid == null && path != '/auth') {
        return '/auth';
      }
      if (uid != null && path == '/auth') {
        return '/';
      }

      // Show onboarding on first launch (authenticated users only).
      if (uid != null && path != '/onboarding') {
        final prefs = await SharedPreferences.getInstance();
        final done = prefs.getBool('onboarding_complete') ?? false;
        if (!done) {
          return '/onboarding';
        }
      }

      // Guard against empty path params (e.g. /order/ or /restaurant/).
      final orderId = state.pathParameters['id'];
      final restId = state.pathParameters['restaurantId'];
      if ((path.startsWith('/order/') || path.startsWith('/restaurant/')) &&
          (orderId == null || orderId.isEmpty)) {
        return '/';
      }
      if (path.startsWith('/cart/') && (restId == null || restId.isEmpty)) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        pageBuilder: (context, state) => _fadePage(const AuthScreen(), state),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) =>
            _fadePage(const OnboardingScreen(), state),
      ),
      // Top-level routes (outside shell, no bottom nav)
      GoRoute(
        path: '/restaurant/:id',
        pageBuilder: (context, state) => _fadePage(
          RestaurantMenuScreen(restaurantId: state.pathParameters['id']!),
          state,
        ),
      ),
      GoRoute(
        path: '/cart/:restaurantId',
        pageBuilder: (context, state) => _fadePage(
          CartScreen(restaurantId: state.pathParameters['restaurantId']!),
          state,
        ),
      ),
      GoRoute(
        path: '/accessibility',
        pageBuilder: (context, state) =>
            _fadePage(const AccessibilityStatementScreen(), state),
      ),
      GoRoute(
        path: '/order/:id',
        pageBuilder: (context, state) => _fadePage(
          OrderTrackScreen(orderId: state.pathParameters['id']!),
          state,
        ),
      ),
      GoRoute(
        path: '/rate/:orderId',
        pageBuilder: (context, state) => _fadePage(
          RateOrderScreen(orderId: state.pathParameters['orderId']!),
          state,
        ),
      ),
      // Shell with persistent bottom nav for 4 main tabs
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                pageBuilder: (context, state) =>
                    _fadePage(const HomeScreen(), state),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                pageBuilder: (context, state) =>
                    _fadePage(const OrdersScreen(), state),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rewards',
                pageBuilder: (context, state) =>
                    _fadePage(const LoyaltyScreen(), state),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                pageBuilder: (context, state) =>
                    _fadePage(const ProfileScreen(), state),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
