import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../lib_old/core/theme/app_theme.dart';
import '../../../../../lib_old/models/appointment_model.dart';
import '../book_appointment_screen.dart';

class FarmerAppointmentsTab extends StatefulWidget {
  const FarmerAppointmentsTab({super.key});

  @override
  State<FarmerAppointmentsTab> createState() => _FarmerAppointmentsTabState();
}

class _FarmerAppointmentsTabState extends State<FarmerAppointmentsTab> {
  final _uid = FirebaseAuth.instance.currentUser!.uid;
  final _picker = ImagePicker();

  File? _selectedReceipt;
  String? _selectedApptId;
  bool _isUploading = false;

  // ── Image picking & uploading ────────────────────────────────────────────────

  Future<void> _pickReceipt(String apptId) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked == null) return;
    setState(() {
      _selectedReceipt = File(picked.path);
      _selectedApptId = apptId;
    });
  }

  Future<void> _uploadReceipt(String apptId) async {
    if (_selectedReceipt == null) return;
    setState(() => _isUploading = true);
    try {
      final bytes = await _selectedReceipt!.readAsBytes();
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .update({
            'receiptBase64': base64Encode(bytes),
            'paymentStatus': 'submitted',
            'receiptUploadedAt': FieldValue.serverTimestamp(),
          });
      setState(() {
        _selectedReceipt = null;
        _selectedApptId = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment receipt submitted!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showImageDialog(String base64Image, String title) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: InteractiveViewer(
                  child: Image.memory(base64Decode(base64Image)),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Build helpers ────────────────────────────────────────────────────────────

  Widget _paymentSection(AppointmentModel appt) {
    if (appt.receiptBase64 != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 16),
              SizedBox(width: 6),
              Text(
                'Payment submitted',
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () =>
                _showImageDialog(appt.receiptBase64!, 'Payment Receipt'),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                base64Decode(appt.receiptBase64!),
                height: 80,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ],
      );
    }

    final isThis = _selectedApptId == appt.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: _isUploading ? null : () => _pickReceipt(appt.id),
          icon: const Icon(Icons.upload_outlined, size: 18),
          label: const Text('Upload Payment Receipt'),
        ),
        if (isThis && _selectedReceipt != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              _selectedReceipt!,
              height: 110,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isUploading ? null : () => _uploadReceipt(appt.id),
              child: _isUploading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit Receipt'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _prescriptionSection(AppointmentModel appt) {
    if (appt.prescriptionBase64 == null) {
      return const Row(
        children: [
          Icon(Icons.pending_outlined, size: 16, color: AppTheme.textMuted),
          SizedBox(width: 6),
          Text(
            'Prescription not yet uploaded',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.medical_services_outlined,
              size: 16,
              color: Colors.green,
            ),
            SizedBox(width: 6),
            Text(
              'Prescription available',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () =>
              _showImageDialog(appt.prescriptionBase64!, 'Prescription'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              base64Decode(appt.prescriptionBase64!),
              height: 80,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ],
    );
  }

  Widget _appointmentCard(AppointmentModel appt) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Expanded(
                  child: Text(
                    appt.problem,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(appt.status),
              ],
            ),

            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),

            // Info rows
            _infoRow(
              Icons.calendar_today_outlined,
              'Preferred Date: ${appt.formattedDate}',
            ),
            if (appt.doctorName != null)
              _infoRow(Icons.person_outline, 'Doctor: ${appt.doctorName}'),
            _infoRow(Icons.payment_outlined, 'Payment: ${appt.paymentStatus}'),

            const SizedBox(height: 12),

            // Receipt section — only if approved
            if (appt.status == 'approved') ...[
              const Text(
                'Payment',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),
              _paymentSection(appt),
              const SizedBox(height: 12),
            ],

            // Prescription section
            const Text(
              'Prescription',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 8),
            _prescriptionSection(appt),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppTheme.textMuted),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }

  // ── Main build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('farmerId', isEqualTo: _uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];
        final appts = docs.map((d) => AppointmentModel.fromDoc(d)).toList();

        if (appts.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 64,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(height: 16),
                const Text(
                  'No appointments yet',
                  style: TextStyle(fontSize: 16, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BookAppointmentScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Book an Appointment'),
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${appts.length} Appointment(s)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BookAppointmentScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...appts.map((a) => _appointmentCard(a)),
          ],
        );
      },
    );
  }
}
