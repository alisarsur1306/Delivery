import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// Consistent BottomNavigationBar: theme colors, RTL icons, optional badge.
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.badgeCounts,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<BottomNavBarItem> items;
  final List<int>? badgeCounts;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: [
        for (var i = 0; i < items.length; i++) ...[
          NavigationDestination(
            icon: _buildIcon(items[i], i, false),
            selectedIcon: _buildIcon(items[i], i, true),
            label: items[i].label,
          ),
        ],
      ],
    );
  }

  Widget _buildIcon(BottomNavBarItem item, int index, bool selected) {
    final count = badgeCounts != null && index < badgeCounts!.length
        ? badgeCounts![index]
        : 0;
    Widget icon = Icon(
      item.icon,
      size: DesignTokens.iconSizeMedium,
      semanticLabel: item.label,
    );
    if (count > 0) {
      icon = Badge(
        label: Text(count > 99 ? '99+' : count.toString()),
        child: icon,
      );
    }
    return icon;
  }
}

class BottomNavBarItem {
  const BottomNavBarItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}
