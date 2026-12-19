import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../lib_old/core/theme/app_theme.dart';
import '../../../../lib_old/models/appointment_model.dart';

class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  final _doctorId = FirebaseAuth.instance.currentUser!.uid;
  final _picker = ImagePicker();

  int _currentIndex = 0;

  File? _selectedPrescription;
  String? _selectedApptId;
  bool _isUploading = false;

  // ── Prescription upload ──────────────────────────────────────────────────────

  Future<void> _pickPrescription(String apptId) async {
    final picked = await _picker.pickImage(
        source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;
    setState(() {
      _selectedPrescription = File(picked.path);
      _selectedApptId = apptId;
    });
  }

  Future<void> _uploadPrescription(String apptId) async {
    if (_selectedPrescription == null) return;
    setState(() => _isUploading = true);
    try {
      final bytes = await _selectedPrescription!.readAsBytes();
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .update({
        'prescriptionBase64': base64Encode(bytes),
        'status': 'completed',
        'prescribedAt': FieldValue.serverTimestamp(),
      });
      setState(() {
        _selectedPrescription = null;
        _selectedApptId = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prescription uploaded & appointment marked complete'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _markInProgress(String apptId) async {
    await FirebaseFirestore.instance
        .collection('appointments')
        .doc(apptId)
        .update({'status': 'in_progress'});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appointment marked as In Progress')),
      );
    }
  }

  void _showImageDialog(String base64Image, String title) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: InteractiveViewer(
                  child: Image.memory(base64Decode(base64Image))),
            ),
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close')),
          ]),
        ),
      ),
    );
  }

  // ── Pages ────────────────────────────────────────────────────────────────────

  Widget _dashboardPage() {
    return StreamBuilder<QuerySnapshot>(
      // FIX: only fetch appointments assigned to THIS doctor
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: _doctorId)
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        final total     = docs.length;
        final completed = docs.where((d) => d['status'] == 'completed').length;
        final pending   = docs.where((d) => d['status'] == 'pending').length;
        final approved  = docs.where((d) => d['status'] == 'approved').length;
        final inProg    = docs.where((d) => d['status'] == 'in_progress').length;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Greeting banner
              StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(_doctorId)
                    .snapshots(),
                builder: (context, userSnap) {
                  final name = userSnap.hasData && userSnap.data!.exists
                      ? (userSnap.data!.data() as Map)['name'] ?? 'Doctor'
                      : 'Doctor';
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Dr. $name',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            const Text('Krishi Kranti — Vet Panel',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 13)),
                          ],
                        ),
                      ),
                      const Icon(Icons.medical_services_outlined,
                          color: Colors.white38, size: 48),
                    ]),
                  );
                },
              ),

              const SizedBox(height: 20),
              const SectionHeader('My Appointment Stats'),

              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _statCard('Total Assigned', total,
                      Icons.assignment_outlined, Colors.blueGrey),
                  _statCard('In Progress', inProg,
                      Icons.pending_actions_outlined, AppTheme.statusInProgress),
                  _statCard('Completed', completed,
                      Icons.check_circle_outline, AppTheme.statusCompleted),
                  _statCard('Awaiting Action', pending + approved,
                      Icons.hourglass_top_outlined, AppTheme.statusPending),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statCard(String title, int value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: color.withOpacity(0.15),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(value.toString(),
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            Text(title,
                style: const TextStyle(
                    fontSize: 10, color: AppTheme.textMuted)),
          ],
        ),
      ]),
    );
  }

  Widget _appointmentsPage() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: _doctorId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snap.data?.docs ?? [];
        final appts = docs.map((d) => AppointmentModel.fromDoc(d)).toList();

        if (appts.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.assignment_outlined,
                    size: 64, color: AppTheme.textMuted),
                SizedBox(height: 16),
                Text('No appointments assigned yet',
                    style:
                        TextStyle(fontSize: 16, color: AppTheme.textMuted)),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('${appts.length} Assigned Appointment(s)',
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: AppTheme.textMuted)),
            const SizedBox(height: 12),
            ...appts.map((a) => _appointmentCard(a)),
          ],
        );
      },
    );
  }

  Widget _appointmentCard(AppointmentModel appt) {
    final isThisSelected = _selectedApptId == appt.id;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appt.farmerName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Row(children: [
                      const Icon(Icons.phone_outlined,
                          size: 13, color: AppTheme.textMuted),
                      const SizedBox(width: 4),
                      Text(appt.farmerPhone.isEmpty ? '—' : appt.farmerPhone,
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textMuted)),
                    ]),
                  ],
                ),
              ),
              StatusBadge(appt.status),
            ]),

            const Divider(height: 20),

            // Problem
            const Text('Problem',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: AppTheme.textMuted)),
            const SizedBox(height: 4),
            Text(appt.problem,
                style: const TextStyle(color: AppTheme.textDark)),

            const SizedBox(height: 10),

            // Address & date
            if (appt.address.isNotEmpty)
              _infoRow(Icons.location_on_outlined, appt.address),
            _infoRow(Icons.calendar_today_outlined,
                'Preferred: ${appt.formattedDate}'),

            // Payment receipt thumbnail
            if (appt.receiptBase64 != null) ...[
              const SizedBox(height: 10),
              const Text('Payment Receipt',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 12,
                      color: AppTheme.textMuted)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () =>
                    _showImageDialog(appt.receiptBase64!, 'Payment Receipt'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(base64Decode(appt.receiptBase64!),
                      height: 80, fit: BoxFit.cover),
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Actions
            if (appt.prescriptionBase64 != null) ...[
              const Row(children: [
                Icon(Icons.check_circle, color: Colors.green, size: 16),
                SizedBox(width: 6),
                Text('Prescription uploaded — Case closed',
                    style:
                        TextStyle(color: Colors.green, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _showImageDialog(
                    appt.prescriptionBase64!, 'Prescription'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(base64Decode(appt.prescriptionBase64!),
                      height: 80, fit: BoxFit.cover),
                ),
              ),
            ] else ...[
              // Mark in-progress
              if (appt.status == 'approved')
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _markInProgress(appt.id),
                    icon: const Icon(Icons.play_arrow_outlined, size: 18),
                    label: const Text('Mark as In Progress'),
                  ),
                ),

              const SizedBox(height: 8),

              // Upload prescription
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      _isUploading ? null : () => _pickPrescription(appt.id),
                  icon: const Icon(Icons.upload_outlined, size: 18),
                  label: const Text('Upload Prescription'),
                ),
              ),

              if (isThisSelected && _selectedPrescription != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(_selectedPrescription!,
                      height: 110,
                      width: double.infinity,
                      fit: BoxFit.cover),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green),
                    onPressed: _isUploading
                        ? null
                        : () => _uploadPrescription(appt.id),
                    child: _isUploading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('Submit & Close Case'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Icon(icon, size: 14, color: AppTheme.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 13, color: AppTheme.textMuted)),
        ),
      ]),
    );
  }

  Widget _profilePage() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(_doctorId)
          .snapshots(),
      builder: (context, snap) {
        final data =
            snap.hasData && snap.data!.exists
                ? snap.data!.data() as Map<String, dynamic>
                : <String, dynamic>{};

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 12),
              CircleAvatar(
                radius: 44,
                backgroundColor: Colors.blue.shade50,
                child: Text(
                  (data['name'] ?? 'D').substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text('Dr. ${data['name'] ?? ''}',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  data['isApproved'] == true
                      ? '✓ Approved Veterinarian'
                      : 'Pending Approval',
                  style: TextStyle(
                      color: data['isApproved'] == true
                          ? Colors.blue.shade700
                          : Colors.orange,
                      fontWeight: FontWeight.w600,
                      fontSize: 12),
                ),
              ),

              const SizedBox(height: 28),

              Card(
                child: Column(children: [
                  _profileTile(
                      'Email', data['email'] ?? '—', Icons.email_outlined),
                  const Divider(height: 1, indent: 16),
                  _profileTile(
                      'Phone', data['phone'] ?? '—', Icons.phone_outlined),
                  const Divider(height: 1, indent: 16),
                  _profileTile('Address', data['address'] ?? '—',
                      Icons.location_on_outlined),
                ]),
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Logout'),
                        content:
                            const Text('Are you sure you want to logout?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel')),
                          ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Logout')),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await FirebaseAuth.instance.signOut();
                    }
                  },
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text('Logout',
                      style: TextStyle(color: Colors.red)),
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _profileTile(String label, String value, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue.shade700),
      title: Text(label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      subtitle: Text(value,
          style: const TextStyle(
              fontSize: 14,
              color: AppTheme.textDark,
              fontWeight: FontWeight.w500)),
    );
  }

  // ── Scaffold ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final pages = [_dashboardPage(), _appointmentsPage(), _profilePage()];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        title: const Text('Doctor Panel'),
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF1565C0),
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Dashboard'),
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment_outlined),
              activeIcon: Icon(Icons.assignment),
              label: 'Appointments'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
    );
  }
}
