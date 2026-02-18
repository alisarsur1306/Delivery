import 'package:flutter/material.dart';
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

final _t = globalTranslationService;

/// Tab definitions: path, icon, label key.
const _tabs = [
  (path: '/', icon: Icons.dashboard, labelKey: 'admin.dashboard'),
  (path: '/orders', icon: Icons.receipt_long, labelKey: 'admin.allDeliveries'),
  (path: '/disputes', icon: Icons.gavel, labelKey: 'admin.disputes'),
  (path: '/restaurants', icon: Icons.store, labelKey: 'admin.restaurants'),
  (path: '/users', icon: Icons.people, labelKey: 'admin.users'),
];

/// Returns the tab index matching the current [location], or -1 if none.
int _tabIndexForLocation(String location) {
  for (var i = 0; i < _tabs.length; i++) {
    if (location == _tabs[i].path ||
        (i > 0 && location.startsWith(_tabs[i].path))) {
      return i;
    }
  }
  return 0;
}

class _AdminShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _AdminShell({required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final selectedIndex = _tabIndexForLocation(location);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (i) {
          navigationShell.goBranch(
            i,
            initialLocation: i == navigationShell.currentIndex,
          );
        },
        destinations: _tabs
            .map(
              (t) => NavigationDestination(
                icon: Icon(t.icon),
                label: _t.tr(t.labelKey),
              ),
            )
            .toList(),
      ),
    );
  }
}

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
      GoRoute(
        path: '/accessibility',
        builder: (context, state) => const AccessibilityStatementScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _AdminShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'promo',
                    builder: (context, state) => const PromoScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                builder: (context, state) => const AdminOrdersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/disputes',
                builder: (context, state) => const DisputesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/restaurants',
                builder: (context, state) => const RestaurantsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/users',
                builder: (context, state) => const UsersScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
