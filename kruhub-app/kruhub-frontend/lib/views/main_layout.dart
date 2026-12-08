import 'package:flutter/material.dart';

import '../services/app_language.dart';
import 'tabs/home_screen.dart';
import 'tabs/tasks_screen.dart';
import 'tabs/assets_screen.dart';
import 'tabs/team_screen.dart'; // Import layar tim
import 'tabs/profile_screen.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    TasksScreen(),
    AssetsScreen(),
    TeamScreen(), // Posisi sebelum Profile
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F10),
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(
          canvasColor: const Color(0xFF0F0F10),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: const Color(0xFF0F0F10),
            indicatorColor: const Color(0xFF2C2C2E),
            height: 76,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                color: states.contains(WidgetState.selected)
                    ? Colors.white
                    : Colors.grey,
                fontSize: 11,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
            ),
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                color: states.contains(WidgetState.selected)
                    ? Colors.white
                    : Colors.grey,
              ),
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) =>
              setState(() => _currentIndex = index),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: AppLanguage.text(context, 'Home', 'Beranda'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.playlist_add_check),
              selectedIcon: const Icon(Icons.playlist_add_check_circle),
              label: AppLanguage.text(context, 'Tasks', 'Tugas'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.view_in_ar_outlined),
              selectedIcon: const Icon(Icons.view_in_ar),
              label: AppLanguage.text(context, 'Assets', 'Aset'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.group_outlined),
              selectedIcon: const Icon(Icons.group),
              label: AppLanguage.text(context, 'Team', 'Tim'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline),
              selectedIcon: const Icon(Icons.person),
              label: AppLanguage.text(context, 'Profile', 'Profil'),
            ),
          ],
        ),
      ),
    );
  }
}
