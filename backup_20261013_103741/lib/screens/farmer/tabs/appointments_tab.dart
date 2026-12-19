import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class FarmerAppointments extends StatelessWidget {
  final userId = FirebaseAuth.instance.currentUser!.uid;

  Future<void> uploadReceipt(BuildContext context, String id) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked == null) return;

    final file = File(picked.path);

    final ref = FirebaseStorage.instance.ref().child("receipts/$id.jpg");

    await ref.putFile(file);
    final url = await ref.getDownloadURL();

    await FirebaseFirestore.instance.collection('appointments').doc(id).update({
      "receiptUrl": url,
    });

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Success"),
        content: const Text("Receipt submitted successfully."),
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
          .where('farmerId', isEqualTo: userId)
          .snapshots(),
      builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final list = snapshot.data!.docs;

        if (list.isEmpty) {
          return const Center(child: Text("No Appointments"));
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
                    Text("Status: ${data['status']}"),

                    const SizedBox(height: 10),

                    if (data['receiptUrl'] == null)
                      ElevatedButton(
                        onPressed: () => uploadReceipt(context, doc.id),
                        child: const Text("Upload Payment Receipt"),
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
