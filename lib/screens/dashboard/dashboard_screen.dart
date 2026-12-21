import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '/profile/profile_screen.dart';
import 'home_tab.dart';
import 'build_slip_tab.dart';
import 'my_slips_tab.dart';
import 'drawer_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;

  // Holds the generated slips to share between Build and My Slips tabs
  List<Map<String, dynamic>> _generatedSlips = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      // --- CONNECTED SIDE DRAWER ---
      drawer: AppDrawer(
        currentIndex: _currentIndex,
        onTabSelected: (index) {
          setState(() => _currentIndex = index);
        },
      ),

      // --- APP BAR (Using Builder for correct context) ---
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        // We wrap the IconButton in a Builder to get the exact Scaffold context
        leading: Builder(
          builder: (BuildContext innerContext) {
            return IconButton(
              icon: const Icon(Icons.menu, color: AppColors.primary),
              onPressed: () {
                // This will 100% open the drawer
                Scaffold.of(innerContext).openDrawer();
              },
            );
          },
        ),
        title: const SizedBox.shrink(),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline, color: AppColors.primary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: AppColors.border, height: 1.0),
        ),
      ),

      // --- BODY (Loads the 3 tabs) ---
      body: IndexedStack(
        index: _currentIndex,
        children: [
          const HomeTab(),
          BuildSlipTab(
            onSlipGenerated: (newSlips) {
              setState(() => _generatedSlips = newSlips);
            },
          ),
          MySlipsTab(slips: _generatedSlips),
        ],
      ),

      // --- BOTTOM NAVIGATION ---
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        showUnselectedLabels: true,
        elevation: 10,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.sports_soccer),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.auto_awesome),
            label: 'Build Slip',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'My Slips',
          ),
        ],
      ),
    );
  }
}
