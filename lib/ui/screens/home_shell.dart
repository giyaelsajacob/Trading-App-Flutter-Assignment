import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/services.dart';
import 'holdings_screen.dart';
import 'markets_screen.dart';
import 'watchlist_screen.dart';

/// Bottom navigation with three tabs. An [IndexedStack] keeps each tab's
/// state (scroll position, selected watchlist) while switching.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final tab = context.read<AppServices>().tab;
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(
          index: index,
          children: const [
            WatchlistScreen(),
            MarketsScreen(),
            HoldingsScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => tab.value = i,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.bookmark_border),
              selectedIcon: Icon(Icons.bookmark),
              label: 'Watchlist',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart),
              label: 'Markets',
            ),
            NavigationDestination(
              icon: Icon(Icons.work_outline),
              selectedIcon: Icon(Icons.work),
              label: 'Holdings',
            ),
          ],
        ),
      ),
    );
  }
}
