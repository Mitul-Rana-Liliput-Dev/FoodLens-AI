import 'package:flutter/material.dart';

import '../app.dart';
import 'food_search_screen.dart';
import 'home.dart';
import 'profile_screen.dart';
import 'scan_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _index = widget.initialIndex;

  void _selectTab(int next) => setState(() => _index = next);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onNavigateTab: _selectTab),
      ScanScreen(onMealLogged: () => _selectTab(0)),
      FoodSearchScreen(onMealLogged: () => _selectTab(0)),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: IndexedStack(index: _index, children: pages),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE1E8E4))),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home_rounded),
                  label: context.text('Home', 'হোম'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.camera_alt_outlined),
                  selectedIcon: const Icon(Icons.camera_alt_rounded),
                  label: context.text('Scan', 'স্ক্যান'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.search_rounded),
                  selectedIcon: const Icon(Icons.manage_search_rounded),
                  label: context.text('Foods', 'খাবার'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.person_outline_rounded),
                  selectedIcon: const Icon(Icons.person_rounded),
                  label: context.text('Profile', 'প্রোফাইল'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
