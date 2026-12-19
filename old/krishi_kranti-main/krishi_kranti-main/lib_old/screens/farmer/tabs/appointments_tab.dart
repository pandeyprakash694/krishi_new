import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/appointment_model.dart';
import '../../../services/onesignal_service.dart';
import '../../chat/chat_screen.dart';
import '../../../widgets/voice_player_widget.dart';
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

  // Cache for fetched doctor phones (doctorId → phone)
  final Map<String, String> _doctorPhoneCache = {};

  final Set<String> _expandedReceipts = {};
  final Set<String> _expandedPrescriptions = {};
  final Set<String> _expandedCompleted =
      {}; // collapsed by default for completed

  // ── Communication helpers ────────────────────────────────────────────────────

  void _openChat(AppointmentModel appt) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          appointmentId: appt.id,
          otherPersonName: appt.doctorName ?? 'Doctor',
          otherPersonPhone: '',
          otherPersonRole: 'doctor',
        ),
      ),
    );
  }

  Future<void> _callDoctor(String phone) async {
    var p = phone.replaceAll(' ', '').replaceAll('-', '');
    if (!p.startsWith('+')) p = '+977$p';
    final url = Uri.parse('tel:$p');
    try {
      await launchUrl(url);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open the dialer.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    var p = phone.replaceAll(' ', '').replaceAll('-', '');
    if (!p.startsWith('+')) p = '+977$p';
    final digits = p.replaceAll('+', '');
    final url = Uri.parse('https://wa.me/$digits');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open WhatsApp. Make sure it is installed.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  // ── Fetch doctor phone with cache + backfill ──────────────────────────────────
  Future<String> _getDoctorPhone(AppointmentModel appt) async {
    if (appt.doctorPhone.isNotEmpty) return appt.doctorPhone;

    if (appt.doctorId != null && _doctorPhoneCache.containsKey(appt.doctorId)) {
      return _doctorPhoneCache[appt.doctorId!]!;
    }

    if (appt.doctorId == null) return '';
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(appt.doctorId!)
          .get();

      final phone = (doc.data()?['phone'] ?? '').toString();

      _doctorPhoneCache[appt.doctorId!] = phone;

      if (phone.isNotEmpty) {
        FirebaseFirestore.instance
            .collection('appointments')
            .doc(appt.id)
            .update({'doctorPhone': phone});
      }

      return phone;
    } catch (e) {
      debugPrint('Could not fetch doctor phone: $e');
      return '';
    }
  }

  // ── Receipt upload ───────────────────────────────────────────────────────────

  Future<void> _pickReceipt(String apptId) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked == null) return;
    setState(() {
      _selectedReceipt = File(picked.path);
      _selectedApptId = apptId;
    });
  }

  Future<void> _uploadReceipt(AppointmentModel appt) async {
    if (_selectedReceipt == null) return;

    // Guard: reject files over 5 MB
    final fileSize = await _selectedReceipt!.length();
    if (fileSize > 5 * 1024 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Image is too large (max 5 MB). Please choose a smaller file.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isUploading = true);
    try {
      final bytes = await _selectedReceipt!.readAsBytes();
      final ext = _selectedReceipt!.path.split('.').last;
      final ref = FirebaseStorage.instance.ref(
        'receipts/\${appt.id}_\${DateTime.now().millisecondsSinceEpoch}.\$ext',
      );
      final uploadTask = await ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/\$ext'),
      );
      final url = await uploadTask.ref.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({
            'receiptUrl': url,
            'paymentStatus': 'submitted',
            'receiptUploadedAt': FieldValue.serverTimestamp(),
          });

      setState(() {
        _selectedReceipt = null;
        _selectedApptId = null;
      });

      if (appt.doctorId != null) {
        await OneSignalService.instance.sendToUser(
          uid: appt.doctorId!,
          title: '💳 Payment Receipt Submitted',
          body:
              '${appt.farmerName} has uploaded their receipt. Please review and approve.',
          data: {'type': 'receipt_uploaded', 'apptId': appt.id},
        );
      }

      await OneSignalService.instance.sendToAdmins(
        title: '💳 Payment Receipt Received',
        body: '${appt.farmerName} submitted a payment receipt.',
        data: {'type': 'receipt_uploaded', 'apptId': appt.id},
      );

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
                borderRadius: BorderRadius.circular(8),
                child: InteractiveViewer(
                  child: Image.memory(base64Decode(base64Image)),
                ),
              ),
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

  // ── Lazy image ────────────────────────────────────────────────────────────────

  Widget _lazyImage({
    required String base64,
    required String apptId,
    required String label,
    required Color labelColor,
    required IconData labelIcon,
    required Set<String> expandedSet,
    required String dialogTitle,
  }) {
    final isExpanded = expandedSet.contains(apptId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(labelIcon, color: labelColor, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: labelColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() {
                if (isExpanded) {
                  expandedSet.remove(apptId);
                } else {
                  expandedSet.add(apptId);
                }
              }),
              icon: Icon(
                isExpanded
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 16,
              ),
              label: Text(
                isExpanded ? 'Hide' : 'View',
                style: const TextStyle(fontSize: 13),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ],
        ),
        if (isExpanded) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _showImageDialog(base64, dialogTitle),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                base64Decode(base64),
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap image to zoom',
            style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
          ),
        ],
      ],
    );
  }

  // ── Contact doctor section ────────────────────────────────────────────────────

  Widget _contactDoctorSection(AppointmentModel appt) {
    // Only show once a doctor is assigned
    if (appt.doctorId == null) return const SizedBox.shrink();

    // Call & WhatsApp only unlock after payment is submitted/verified
    final paymentDone =
        appt.receiptBase64 != null ||
        appt.receiptUrl != null ||
        appt.paymentStatus == 'submitted' ||
        appt.paymentStatus == 'verified' ||
        appt.status == 'in_progress' ||
        appt.status == 'completed';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text(
          'Contact Dr. ${appt.doctorName ?? 'Doctor'}',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),

        // Payment lock notice
        if (!paymentDone) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_outline, color: Colors.orange, size: 15),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Upload payment receipt to unlock Call & WhatsApp.',
                    style: TextStyle(fontSize: 12, color: Colors.orange),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 8),

        FutureBuilder<String>(
          future: _getDoctorPhone(appt),
          builder: (context, snap) {
            final phone = snap.data ?? '';
            final isLoading =
                snap.connectionState == ConnectionState.waiting &&
                phone.isEmpty;

            if (isLoading) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }

            return Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        // null = disabled when payment not done or no phone
                        onPressed: paymentDone && phone.isNotEmpty
                            ? () => _callDoctor(phone)
                            : null,
                        icon: const Icon(Icons.call_outlined, size: 16),
                        label: const Text('Call'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey.shade300,
                          disabledForegroundColor: Colors.grey.shade500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: paymentDone && phone.isNotEmpty
                            ? () => _openWhatsApp(phone)
                            : null,
                        icon: const Icon(Icons.chat, size: 16),
                        label: const Text('WhatsApp'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey.shade300,
                          disabledForegroundColor: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openChat(appt),
                    icon: const Icon(Icons.chat_bubble_outline, size: 16),
                    label: const Text('In-App Chat'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ── Payment section ──────────────────────────────────────────────────────────

  Widget _paymentSection(AppointmentModel appt) {
    // Show receipt URL (new uploads)
    if (appt.receiptUrl != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.green, size: 16),
              SizedBox(width: 6),
              Text(
                'Payment submitted',
                style: TextStyle(color: Colors.green, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                child: InteractiveViewer(
                  child: Image.network(appt.receiptUrl!),
                ),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                appt.receiptUrl!,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const SizedBox(
                        height: 60,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                errorBuilder: (_, __, ___) =>
                    const Text('Could not load receipt image.'),
              ),
            ),
          ),
        ],
      );
    }
    // Legacy base64 receipt
    if (appt.receiptBase64 != null) {
      return _lazyImage(
        base64: appt.receiptBase64!,
        apptId: '${appt.id}_receipt',
        label: 'Payment submitted',
        labelColor: Colors.green,
        labelIcon: Icons.check_circle_outline,
        expandedSet: _expandedReceipts,
        dialogTitle: 'Payment Receipt',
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
              onPressed: _isUploading ? null : () => _uploadReceipt(appt),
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

  // ── Prescription section ─────────────────────────────────────────────────────

  Widget _prescriptionSection(AppointmentModel appt) {
    final hasText =
        appt.prescriptionText != null && appt.prescriptionText!.isNotEmpty;
    final hasImage =
        appt.prescriptionImageUrl != null || appt.prescriptionBase64 != null;

    if (!hasText && !hasImage) {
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
        // Text prescription
        if (hasText) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Text(
              appt.prescriptionText!,
              style: const TextStyle(fontSize: 13, color: AppTheme.textDark),
            ),
          ),
          if (hasImage) const SizedBox(height: 10),
        ],

        // Image — URL (new uploads) or base64 (legacy)
        if (appt.prescriptionImageUrl != null) ...[
          GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                child: InteractiveViewer(
                  child: Image.network(
                    appt.prescriptionImageUrl!,
                    errorBuilder: (_, __, ___) => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Could not load image.'),
                    ),
                  ),
                ),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                appt.prescriptionImageUrl!,
                width: double.infinity,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const SizedBox(
                        height: 80,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                errorBuilder: (_, __, ___) => Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Center(
                    child: Text(
                      'Image failed to load',
                      style: TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap image to zoom',
            style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
          ),
        ] else if (appt.prescriptionBase64 != null) ...[
          _lazyImage(
            base64: appt.prescriptionBase64!,
            apptId: '${appt.id}_prescription',
            label: 'Prescription available',
            labelColor: Colors.green,
            labelIcon: Icons.medical_services_outlined,
            expandedSet: _expandedPrescriptions,
            dialogTitle: 'Prescription',
          ),
        ],
      ],
    );
  }

  // ── Appointment card ─────────────────────────────────────────────────────────

  Widget _appointmentCard(AppointmentModel appt) {
    final isCompleted = appt.status == 'completed';
    final isExpanded = _expandedCompleted.contains(appt.id);

    // ── Minimised row for completed appointments ──────────────────────────────
    if (isCompleted && !isExpanded) {
      return RepaintBoundary(
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expandedCompleted.add(appt.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.green, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appt.problem,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Dr. ${appt.doctorName ?? 'Unknown'} · ${appt.formattedDate}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: const Text(
                      'Completed',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.expand_more,
                    size: 20,
                    color: AppTheme.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // ── Full card ─────────────────────────────────────────────────────────────
    return RepaintBoundary(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: appt.problemVoiceBase64 != null
                        ? VoicePlayerWidget(
                            base64Audio: appt.problemVoiceBase64!,
                          )
                        : Text(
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
                  if (isCompleted) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _expandedCompleted.remove(appt.id)),
                      child: const Icon(
                        Icons.expand_less,
                        size: 20,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 8),

              _infoRow(
                Icons.calendar_today_outlined,
                'Preferred: ${appt.formattedDate}',
              ),
              if (appt.doctorName != null)
                _infoRow(
                  Icons.person_outline,
                  'Doctor: Dr. ${appt.doctorName}',
                ),
              _infoRow(
                Icons.payment_outlined,
                'Payment: ${appt.paymentStatus}',
              ),

              _contactDoctorSection(appt),

              if (appt.status == 'approved') ...[
                const SizedBox(height: 14),
                const Text(
                  'Payment',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                _paymentSection(appt),
              ],

              const SizedBox(height: 14),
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
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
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
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Error: ${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
              ),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];

        // Sort all appointments newest first
        final allAppts = docs.map((d) => AppointmentModel.fromDoc(d)).toList()
          ..sort((a, b) {
            final aDate = a.createdAt ?? DateTime(2000);
            final bDate = b.createdAt ?? DateTime(2000);
            return bDate.compareTo(aDate);
          });

        // Live appointments: everything except completed — no limit
        final liveAppts = allAppts
            .where((a) => a.status != 'completed')
            .toList();

        // Completed appointments: only the latest 3
        final completedAppts = allAppts
            .where((a) => a.status == 'completed')
            .take(3)
            .toList();

        final appts = [...liveAppts, ...completedAppts];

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

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: appts.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${liveAppts.length} Live · ${completedAppts.length} Completed',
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
              );
            }
            return _appointmentCard(appts[index - 1]);
          },
        );
      },
    );
  }
}
\
class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      'pending' => (Colors.orange, 'Pending'),
      'approved' => (Colors.blue, 'Approved'),
      'in_progress' => (Colors.purple, 'In Progress'),
      'completed' => (Colors.green, 'Completed'),
      _ => (Colors.grey, status),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}