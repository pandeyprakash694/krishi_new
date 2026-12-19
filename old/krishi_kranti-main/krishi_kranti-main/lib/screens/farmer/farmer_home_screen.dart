import 'package:flutter/material.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';

import 'tabs/home_tab.dart';
import 'tabs/appointments_tab.dart';
import 'tabs/profile_tab.dart';
import 'package:krishi_kranti/widgets/news_videos_tab.dart';

class FarmerHomeScreen extends StatefulWidget {
  const FarmerHomeScreen({super.key});

  @override
  State<FarmerHomeScreen> createState() => FarmerHomeScreenState();
}

class FarmerHomeScreenState extends State<FarmerHomeScreen> {
  static FarmerHomeScreenState? instance;

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    instance = this;
  }

  @override
  void dispose() {
    if (instance == this) instance = null;
    super.dispose();
  }

  void changeTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  static const List<Widget> _pages = [
    FarmerHomeTab(), // Tab 0 — Book Appointment + Ads
    FarmerAppointmentsTab(fixedServiceType: 'medical'), // Tab 1 — Medical
    FarmerAppointmentsTab(fixedServiceType: 'consulting'), // Tab 2 — Consulting
    NewsVideosTab(), // Tab 3 — Agri Pulse
    FarmerProfileTab(), // Tab 4 — Profile
  ];

  static const List<BottomNavigationBarItem> _navItems = [
    BottomNavigationBarItem(
      icon: Icon(Icons.home_outlined),
      activeIcon: Icon(Icons.home),
      label: 'Home',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.calendar_month_outlined),
      activeIcon: Icon(Icons.calendar_month),
      label: 'Medical',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.support_agent_outlined),
      activeIcon: Icon(Icons.support_agent),
      label: 'Consulting',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.newspaper_outlined),
      activeIcon: Icon(Icons.newspaper),
      label: 'Agri Pulse',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.person_outline),
      activeIcon: Icon(Icons.person),
      label: 'Profile',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Krishi Kranti'),
        actions: [
          IconButton(
            icon: const Icon(Icons.storefront_outlined),
            tooltip: 'Customer Marketplace',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CustomerHomeScreen(initialIndex: 1),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_outlined),
            tooltip: 'Logout',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Are you sure you want to logout?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await AuthService().logout();
              }
            },
          ),
        ],
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        type: BottomNavigationBarType.fixed,
        items: _navItems,
      ),
    );
  }
}
