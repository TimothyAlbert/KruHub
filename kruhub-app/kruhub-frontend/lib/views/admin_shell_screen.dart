import 'package:flutter/material.dart';

import 'admin_dashboard_screen.dart';
import 'admin_projects_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_settings_screen.dart';
import '../widgets/admin_ui.dart';

class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({super.key});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int _currentIndex = 0;
  static const _titles = ['Pengguna', 'Project', 'Laporan', 'Pengaturan'];

  final List<Widget> _screens = const [
    AdminDashboardScreen(),
    AdminProjectsScreen(),
    AdminReportsScreen(),
    AdminSettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final darkTheme = ThemeData.dark().copyWith(
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: AdminPalette.warning,
            brightness: Brightness.dark,
          ).copyWith(
            primary: AdminPalette.accent,
            onPrimary: Colors.black,
            secondary: AdminPalette.warning,
            onSecondary: Colors.black,
            surface: AdminPalette.surface,
            onSurface: AdminPalette.accent,
          ),
      scaffoldBackgroundColor: AdminPalette.background,
      popupMenuTheme: const PopupMenuThemeData(
        color: AdminPalette.elevated,
        textStyle: TextStyle(color: AdminPalette.accent),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AdminPalette.accent),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AdminPalette.accent,
          foregroundColor: Colors.black,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AdminPalette.elevated,
        labelStyle: const TextStyle(color: AdminPalette.muted),
        hintStyle: const TextStyle(color: AdminPalette.muted),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AdminPalette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AdminPalette.warning),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AdminPalette.elevated,
        contentTextStyle: TextStyle(color: AdminPalette.accent),
      ),
    );

    return Theme(
      data: darkTheme,
      child: Scaffold(
        backgroundColor: AdminPalette.background,
        appBar: AppBar(
          backgroundColor: AdminPalette.background,
          foregroundColor: AdminPalette.accent,
          elevation: 0,
          title: Text(
            _titles[_currentIndex],
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Keluar dari admin',
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ColoredBox(
            color: AdminPalette.background,
            child: IndexedStack(index: _currentIndex, children: _screens),
          ),
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final isSelected = states.contains(WidgetState.selected);
              return IconThemeData(
                color: isSelected ? AdminPalette.accent : AdminPalette.muted,
              );
            }),
          ),
          child: NavigationBar(
            height: 68,
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) =>
                setState(() => _currentIndex = index),
            backgroundColor: AdminPalette.surface,
            indicatorColor: AdminPalette.elevated,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final isSelected = states.contains(WidgetState.selected);
              return TextStyle(
                color: isSelected ? AdminPalette.accent : AdminPalette.muted,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              );
            }),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.people_outline_rounded),
                selectedIcon: Icon(Icons.people_rounded),
                label: 'Pengguna',
              ),
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder_rounded),
                label: 'Project',
              ),
              NavigationDestination(
                icon: Icon(Icons.analytics_outlined),
                selectedIcon: Icon(Icons.analytics_rounded),
                label: 'Laporan',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_rounded),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'Pengaturan',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
