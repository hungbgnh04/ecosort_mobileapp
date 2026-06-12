import 'package:flutter/material.dart';

import '../widgets/module_tab_bar.dart';
import 'community_screen.dart';
import 'guides_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'rewards_screen.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;
  int _rewardsRefreshToken = 0;

  final List<Widget?> _pages = [
    const HomeScreen(),
    null,
    null,
    null,
    null,
    null,
  ];

  int get _bottomIndex => switch (_index) {
    4 => 1,
    5 => 2,
    _ => 0,
  };

  void _selectBottom(int index) {
    _selectModule(switch (index) {
      1 => 4,
      2 => 5,
      _ => 0,
    });
  }

  void _selectModule(int index) {
    setState(() {
      _index = index;
      if (index == 4) {
        _rewardsRefreshToken++;
        _pages[index] = RewardsScreen(refreshToken: _rewardsRefreshToken);
        return;
      }
      _pages[index] ??= switch (index) {
        1 => const GuidesScreen(),
        2 => const MapScreen(),
        3 => const CommunityScreen(),
        4 => RewardsScreen(refreshToken: _rewardsRefreshToken),
        5 => const ProfileScreen(),
        _ => const HomeScreen(),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            EcoModuleTabBar(selectedIndex: _index, onSelected: _selectModule),
            Expanded(
              child: IndexedStack(
                index: _index,
                children: [
                  for (final page in _pages) page ?? const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _bottomIndex,
        onDestinationSelected: _selectBottom,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(Icons.workspace_premium_outlined),
            selectedIcon: Icon(Icons.workspace_premium_rounded),
            label: 'Phần thưởng',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}
