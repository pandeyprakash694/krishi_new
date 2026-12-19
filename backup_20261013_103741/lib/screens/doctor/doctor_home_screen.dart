import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class DoctorHomeScreen extends StatefulWidget {
  DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _tabs = [
    DoctorDashboardTab(),
    DoctorAppointmentsTab(),
    DoctorProfileTab(),
  ];

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Doctor Panel"),
        backgroundColor: const Color(0xFF9B111E),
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
            icon: Icon(Icons.assignment),
            label: "Appointments",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

/* ================= DASHBOARD ================= */

class DoctorDashboardTab extends StatelessWidget {
  final doctorId = FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: doctorId)
          .snapshots(),
      builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;

        int total = docs.length;
        int inProgress = docs.where((d) => d['status'] == 'in_progress').length;
        int completed = docs.where((d) => d['status'] == 'completed').length;

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _card("Assigned", total),
              _card("In Progress", inProgress),
              _card("Completed", completed),
            ],
          ),
        );
      },
    );
  }

  Widget _card(String title, int value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 15),
      child: ListTile(
        title: Text(title),
        trailing: Text(
          value.toString(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

/* ================= APPOINTMENTS ================= */

class DoctorAppointmentsTab extends StatelessWidget {
  final doctorId = FirebaseAuth.instance.currentUser!.uid;

  Future<void> uploadPrescription(BuildContext context, String id) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked == null) return;

    final file = File(picked.path);

    final ref = FirebaseStorage.instance.ref().child("prescriptions/$id.jpg");

    await ref.putFile(file);
    final url = await ref.getDownloadURL();

    await FirebaseFirestore.instance.collection('appointments').doc(id).update({
      "prescriptionUrl": url,
      "status": "completed",
      "prescribedAt": Timestamp.now(),
    });

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Success"),
        content: const Text("Prescription uploaded successfully."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: doctorId)
          .snapshots(),
      builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final list = snapshot.data!.docs;

        if (list.isEmpty) {
          return const Center(child: Text("No Assigned Appointments"));
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: list.map((doc) {
            final data = doc.data() as Map<String, dynamic>;

            return Card(
              margin: const EdgeInsets.only(bottom: 15),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Problem: ${data['problem']}",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text("Farmer: ${data['farmerName']}"),
                    Text("Phone: ${data['farmerPhone']}"),
                    Text("Address: ${data['address']}"),
                    Text("Status: ${data['status']}"),

                    const SizedBox(height: 10),

                    if (data['receiptUrl'] != null)
                      GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) => Dialog(
                              child: Image.network(
                                data['receiptUrl'],
                                fit: BoxFit.contain,
                              ),
                            ),
                          );
                        },
                        child: const Text(
                          "View Payment Slip",
                          style: TextStyle(
                            color: Colors.blue,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),

                    const SizedBox(height: 10),

                    if (data['status'] != 'completed')
                      ElevatedButton(
                        onPressed: () => uploadPrescription(context, doc.id),
                        child: const Text("Upload Prescription"),
                      ),

                    if (data['prescriptionUrl'] != null)
                      GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) => Dialog(
                              child: Image.network(
                                data['prescriptionUrl'],
                                fit: BoxFit.contain,
                              ),
                            ),
                          );
                        },
                        child: const Text(
                          "View Prescription",
                          style: TextStyle(
                            color: Colors.green,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

/* ================= PROFILE ================= */

class DoctorProfileTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text("Doctor Profile Section"));
  }
}
