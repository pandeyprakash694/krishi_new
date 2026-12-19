import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminHomeScreen extends StatefulWidget {
  AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _tabs = [
    AdminDashboardTab(),
    AdminDoctorsTab(),
    AdminAppointmentsTab(),
  ];

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Admin Panel"),
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: logout),
        ],
      ),
      body: _tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF9B111E),
        onTap: (index) => setState(() => _selectedIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: "Dashboard",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.medical_services),
            label: "Doctors",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: "Appointments",
          ),
        ],
      ),
    );
  }
}

/* ================= DASHBOARD TAB ================= */

class AdminDashboardTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, AsyncSnapshot<QuerySnapshot> userSnapshot) {
        if (!userSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final users = userSnapshot.data!.docs;

        int totalUsers = users.length;
        int doctors = users.where((u) => u['role'] == 'doctor').length;
        int pendingDoctors = users
            .where((u) => u['role'] == 'doctor' && u['isVerified'] == false)
            .length;

        return StreamBuilder(
          stream: FirebaseFirestore.instance
              .collection('appointments')
              .snapshots(),
          builder: (context, AsyncSnapshot<QuerySnapshot> apptSnapshot) {
            if (!apptSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final appts = apptSnapshot.data!.docs;

            int totalAppt = appts.length;
            int pending = appts.where((a) => a['status'] == 'pending').length;
            int assigned = appts.where((a) => a['status'] == 'assigned').length;
            int inProgress = appts
                .where((a) => a['status'] == 'in_progress')
                .length;
            int completed = appts
                .where((a) => a['status'] == 'completed')
                .length;

            return Padding(
              padding: const EdgeInsets.all(16),
              child: ListView(
                children: [
                  _statCard("Total Users", totalUsers),
                  _statCard("Total Doctors", doctors),
                  _statCard("Pending Doctor Approvals", pendingDoctors),
                  const Divider(),
                  _statCard("Total Appointments", totalAppt),
                  _statCard("Pending", pending),
                  _statCard("Assigned", assigned),
                  _statCard("In Progress", inProgress),
                  _statCard("Completed", completed),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _statCard(String title, int value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(title),
        trailing: Text(
          value.toString(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

/* ================= DOCTORS TAB ================= */

class AdminDoctorsTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .snapshots(),
      builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final doctors = snapshot.data!.docs;

        if (doctors.isEmpty) {
          return const Center(child: Text("No Doctors Found"));
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: doctors.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            bool isVerified = data.containsKey('isVerified')
                ? data['isVerified'] == true
                : false;

            return Card(
              child: ListTile(
                title: Text(data['email'] ?? "No Email"),
                subtitle: Text(isVerified ? "Approved" : "Pending Approval"),
                trailing: isVerified
                    ? const Icon(Icons.check, color: Colors.green)
                    : ElevatedButton(
                        child: const Text("Approve"),
                        onPressed: () {
                          FirebaseFirestore.instance
                              .collection('users')
                              .doc(doc.id)
                              .update({"isVerified": true});
                        },
                      ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

/* ================= APPOINTMENTS TAB ================= */

class AdminAppointmentsTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance.collection('appointments').snapshots(),
      builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final appointments = snapshot.data!.docs;

        if (appointments.isEmpty) {
          return const Center(child: Text("No Appointments"));
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: appointments.map((doc) {
            final data = doc.data() as Map<String, dynamic>;

            return Card(
              child: ListTile(
                title: Text(data['problem']),
                subtitle: Text("Status: ${data['status']}"),
                trailing: ElevatedButton(
                  child: const Text("Assign"),
                  onPressed: () async {
                    final doctors = await FirebaseFirestore.instance
                        .collection('users')
                        .where('role', isEqualTo: 'doctor')
                        .where('isVerified', isEqualTo: true)
                        .get();

                    if (doctors.docs.isEmpty) return;

                    final doctor = doctors.docs.first;

                    await FirebaseFirestore.instance
                        .collection('appointments')
                        .doc(doc.id)
                        .update({"doctorId": doctor.id, "status": "assigned"});
                  },
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
