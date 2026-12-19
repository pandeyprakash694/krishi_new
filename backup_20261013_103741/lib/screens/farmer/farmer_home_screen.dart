import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'tabs/appointments_tab.dart';

class FarmerHomeScreen extends StatefulWidget {
  FarmerHomeScreen({super.key});

  @override
  State<FarmerHomeScreen> createState() => _FarmerHomeScreenState();
}

class _FarmerHomeScreenState extends State<FarmerHomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = [
    FarmerDashboardTab(),
    FarmerAppointments(),
    FarmerProfileTab(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Farmer Panel"),
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: logout),
        ],
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: const Color(0xFF9B111E),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: "Dashboard",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: "Appointments",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

/* ================= DASHBOARD ================= */

class FarmerDashboardTab extends StatelessWidget {
  FarmerDashboardTab({super.key});

  final uid = FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('farmerId', isEqualTo: uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;

        int total = docs.length;
        int pending = docs.where((d) => d['status'] == "pending").length;
        int inProgress = docs.where((d) => d['status'] == "in_progress").length;
        int completed = docs.where((d) => d['status'] == "completed").length;

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _statCard("Total Appointments", total, Colors.blue),
              _statCard("Pending", pending, Colors.orange),
              _statCard("In Progress", inProgress, Colors.green),
              _statCard("Completed", completed, Colors.grey),
            ],
          ),
        );
      },
    );
  }

  Widget _statCard(String title, int value, Color color) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color),
        title: Text(title),
        trailing: Text(
          value.toString(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

/* ================= PROFILE ================= */

class FarmerProfileTab extends StatelessWidget {
  FarmerProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.person, size: 60),
          const SizedBox(height: 10),
          Text(user?.email ?? ""),
        ],
      ),
    );
  }
}
