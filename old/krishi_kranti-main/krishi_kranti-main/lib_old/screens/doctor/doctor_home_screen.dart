import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/appointment_model.dart';
import '../../services/onesignal_service.dart';
import '../chat/chat_screen.dart';

class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  final _doctorId = FirebaseAuth.instance.currentUser!.uid;
  final _picker = ImagePicker();

  // Voice message player
  final _voicePlayer = FlutterSoundPlayer();
  bool _voicePlayerReady = false;
  String? _playingApptId; // which appointment is currently playing

  int _currentIndex = 0;

  // Prescription state — text is default, image is optional add-on
  final Map<String, TextEditingController> _prescriptionControllers = {};
  String? _selectedApptId; // appt currently staging a prescription
  File? _selectedPrescription; // optional image attachment
  bool _isUploading = false;

  bool _isUploadingPhoto = false;

  final Set<String> _expandedReceipts = {};
  final Set<String> _expandedPrescriptions = {};
  final Set<String> _expandedCompleted =
      {}; // collapsed by default for completed

  // Returns (or creates) a TextEditingController for the given apptId
  TextEditingController _prescriptionController(String apptId) {
    return _prescriptionControllers.putIfAbsent(
      apptId,
      () => TextEditingController(),
    );
  }

  @override
  void initState() {
    super.initState();
    _initVoicePlayer();
  }

  Future<void> _initVoicePlayer() async {
    await _voicePlayer.openPlayer();
    await _voicePlayer.setSubscriptionDuration(
      const Duration(milliseconds: 100),
    );
    if (mounted) setState(() => _voicePlayerReady = true);
  }

  @override
  void dispose() {
    for (final c in _prescriptionControllers.values) {
      c.dispose();
    }
    _voicePlayer.closePlayer();
    super.dispose();
  }

  // ── Voice message playback ────────────────────────────────────────────────────

  Future<void> _toggleVoicePlayback(
    AppointmentModel appt,
    String base64Audio,
  ) async {
    if (!_voicePlayerReady) return;

    // Tapping the same one again — stop it
    if (_playingApptId == appt.id) {
      await _voicePlayer.stopPlayer();
      setState(() => _playingApptId = null);
      return;
    }

    // Stop any currently playing
    if (_playingApptId != null) {
      await _voicePlayer.stopPlayer();
    }

    // Decode base64 → temp file → play
    try {
      final bytes = base64Decode(base64Audio);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/voice_${appt.id}.aac');
      await file.writeAsBytes(bytes);

      setState(() => _playingApptId = appt.id);

      await _voicePlayer.startPlayer(
        fromURI: file.path,
        codec: Codec.aacADTS,
        whenFinished: () {
          if (mounted) setState(() => _playingApptId = null);
        },
      );
    } catch (e) {
      setState(() => _playingApptId = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not play voice message: $e')),
        );
      }
    }
  }

  Widget _voiceMessageWidget(AppointmentModel appt) {
    final base64Audio = appt.problemVoiceBase64;
    if (base64Audio == null) return const SizedBox.shrink();

    final isPlaying = _playingApptId == appt.id;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.mic, color: AppTheme.primary, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Voice message from farmer',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: _voicePlayerReady
                ? () => _toggleVoicePlayback(appt, base64Audio)
                : null,
            icon: Icon(
              isPlaying ? Icons.stop_circle_outlined : Icons.play_arrow,
              size: 16,
            ),
            label: Text(isPlaying ? 'Stop' : 'Play'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isPlaying ? Colors.red : AppTheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  // ── Communication helpers ────────────────────────────────────────────────────

  void _openChat(AppointmentModel appt) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          appointmentId: appt.id,
          otherPersonName: appt.farmerName,
          otherPersonPhone: appt.farmerPhone,
          otherPersonRole: 'farmer',
        ),
      ),
    );
  }

  Future<void> _callPhone(String phone) async {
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

  // ── Profile photo ────────────────────────────────────────────────────────────

  Future<void> _pickAndUploadDoctorPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 400,
      maxHeight: 400,
    );
    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await File(picked.path).readAsBytes();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_doctorId)
          .update({'photoBase64': base64Encode(bytes)});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile photo updated!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Photo upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _removeDoctorPhoto() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Photo'),
        content: const Text('Remove your profile photo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_doctorId)
          .update({'photoBase64': FieldValue.delete()});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ── Actions ──────────────────────────────────────────────────────────────────

  Future<void> _markInProgress(AppointmentModel appt) async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({'status': 'in_progress'});

      await OneSignalService.instance.sendToUser(
        uid: appt.farmerId,
        title: '🔄 Vet Visit In Progress',
        body:
            'Dr. ${appt.doctorName ?? 'Your vet'} has started. You can now call or chat.',
        data: {'type': 'status_in_progress', 'apptId': appt.id},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Marked as In Progress'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _approvePayment(AppointmentModel appt) async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({'paymentStatus': 'verified', 'status': 'in_progress'});

      await OneSignalService.instance.sendToUser(
        uid: appt.farmerId,
        title: '💳 Payment Approved!',
        body:
            'Dr. ${appt.doctorName ?? 'Your vet'} has verified your payment. You can now call the doctor.',
        data: {'type': 'payment_verified', 'apptId': appt.id},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment approved — farmer can now call you.'),
            backgroundColor: Colors.teal,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ── Prescription: optional image attachment ───────────────────────────────────

  Future<void> _pickPrescriptionImage(String apptId) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked == null) return;
    setState(() {
      _selectedPrescription = File(picked.path);
      _selectedApptId = apptId;
    });
  }

  void _removePrescriptionImage() {
    setState(() => _selectedPrescription = null);
  }

  /// Submits prescription — requires at least text OR image.
  Future<void> _submitPrescription(AppointmentModel appt) async {
    final text = _prescriptionController(appt.id).text.trim();
    final hasText = text.isNotEmpty;
    final hasImage =
        _selectedApptId == appt.id && _selectedPrescription != null;

    if (!hasText && !hasImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please type a prescription or attach an image.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isUploading = true);
    try {
      final Map<String, dynamic> updates = {
        'status': 'completed',
        'prescribedAt': FieldValue.serverTimestamp(),
      };

      if (hasText) updates['prescriptionText'] = text;

      if (hasImage) {
        final bytes = await _selectedPrescription!.readAsBytes();
        final ext = _selectedPrescription!.path.split('.').last;
        final ref = FirebaseStorage.instance.ref(
          'prescriptions/${appt.id}_${DateTime.now().millisecondsSinceEpoch}.$ext',
        );
        final uploadTask = await ref.putData(
          bytes,
          SettableMetadata(contentType: 'image/$ext'),
        );
        final url = await uploadTask.ref.getDownloadURL();
        updates['prescriptionImageUrl'] = url;
      }

      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update(updates);

      // Clear staging state
      _prescriptionController(appt.id).clear();
      setState(() {
        _selectedPrescription = null;
        _selectedApptId = null;
      });

      await OneSignalService.instance.sendToUser(
        uid: appt.farmerId,
        title: '📄 Prescription Ready',
        body:
            'Dr. ${appt.doctorName ?? 'Your vet'} has sent your prescription. Case complete!',
        data: {'type': 'prescription_uploaded', 'apptId': appt.id},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prescription sent & case marked complete'),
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

  // ── Contact buttons ───────────────────────────────────────────────────────────

  Widget _contactButtons(AppointmentModel appt) {
    final canContact =
        appt.receiptBase64 != null ||
        appt.receiptUrl != null ||
        appt.paymentStatus == 'verified' ||
        appt.status == 'in_progress' ||
        appt.status == 'completed';

    if (!canContact) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        const Text(
          'Contact Farmer',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: appt.farmerPhone.isNotEmpty
                    ? () => _callPhone(appt.farmerPhone)
                    : null,
                icon: const Icon(Icons.call_outlined, size: 16),
                label: const Text('Call'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: appt.farmerPhone.isNotEmpty
                    ? () => _openWhatsApp(appt.farmerPhone)
                    : null,
                icon: const Icon(Icons.chat, size: 16),
                label: const Text('WhatsApp'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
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

  // ── Prescription section (write section for doctor) ───────────────────────────
  // Text field is always shown. Image is an optional add-on.

  Widget _prescriptionWriteSection(AppointmentModel appt) {
    final isThisSelected = _selectedApptId == appt.id;
    final controller = _prescriptionController(appt.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── "Mark In Progress" if still approved ────────────────────────────
        if (appt.status == 'approved') ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _markInProgress(appt),
              icon: const Icon(Icons.play_arrow_outlined, size: 18),
              label: const Text('Mark as In Progress'),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // ── Text prescription (default) ──────────────────────────────────────
        TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(
            hintText:
                'Write prescription notes here…\ne.g. Give Oxytetracycline 10ml twice daily for 5 days.',
            hintStyle: const TextStyle(fontSize: 13),
            alignLabelWithHint: true,
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // ── Optional image attachment ────────────────────────────────────────
        if (isThisSelected && _selectedPrescription != null) ...[
          // Preview of selected image
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  _selectedPrescription!,
                  height: 110,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: GestureDetector(
                  onTap: _removePrescriptionImage,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(4),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ] else ...[
          // "Attach image (optional)" link button
          TextButton.icon(
            onPressed: () {
              setState(() => _selectedApptId = appt.id);
              _pickPrescriptionImage(appt.id);
            },
            icon: const Icon(Icons.attach_file_outlined, size: 16),
            label: const Text('Attach image (optional)'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.textMuted,
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 6),
        ],

        // ── Submit button ─────────────────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              disabledBackgroundColor: Colors.grey.shade300,
              disabledForegroundColor: Colors.grey.shade500,
            ),
            onPressed: _isUploading ? null : () => _submitPrescription(appt),
            child: _isUploading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Submit & Close Case'),
          ),
        ),
      ],
    );
  }

  // ── Dashboard ─────────────────────────────────────────────────────────────────

  Widget _dashboardPage() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: _doctorId)
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        final total = docs.length;
        final completed = docs.where((d) => d['status'] == 'completed').length;
        final inProg = docs.where((d) => d['status'] == 'in_progress').length;
        final awaiting = docs
            .where((d) => d['status'] == 'pending' || d['status'] == 'approved')
            .length;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        colors: [Color(0xFF5B2C8D), Color(0xFF3E1A6B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dr. $name',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Krishi Kranti — Vet Panel',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.medical_services_outlined,
                          color: Colors.white38,
                          size: 48,
                        ),
                      ],
                    ),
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
                  _statCard(
                    'Total Assigned',
                    total,
                    Icons.assignment_outlined,
                    Colors.blueGrey,
                  ),
                  _statCard(
                    'In Progress',
                    inProg,
                    Icons.pending_actions_outlined,
                    AppTheme.statusInProgress,
                  ),
                  _statCard(
                    'Completed',
                    completed,
                    Icons.check_circle_outline,
                    AppTheme.statusCompleted,
                  ),
                  _statCard(
                    'Awaiting Action',
                    awaiting,
                    Icons.hourglass_top_outlined,
                    AppTheme.statusPending,
                  ),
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
      child: Row(
        children: [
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
              Text(
                value.toString(),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                title,
                style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Appointments page ─────────────────────────────────────────────────────────

  Widget _appointmentsPage() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: _doctorId)
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error: ${snap.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final docs = snap.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.assignment_outlined,
                  size: 72,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                const Text(
                  'No active appointments',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You have no cases assigned yet.\nThe admin will assign cases to you.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                ),
              ],
            ),
          );
        }

        final appts = docs.map((d) => AppointmentModel.fromDoc(d)).toList()
          ..sort((a, b) {
            final aDate = a.createdAt ?? DateTime(2000);
            final bDate = b.createdAt ?? DateTime(2000);
            return bDate.compareTo(aDate);
          });

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: appts.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${appts.length} Assigned Appointment(s)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted,
                  ),
                ),
              );
            }
            return RepaintBoundary(child: _appointmentCard(appts[index - 1]));
          },
        );
      },
    );
  }

  Widget _appointmentCard(AppointmentModel appt) {
    final isCompleted = appt.status == 'completed';
    final isExpanded = _expandedCompleted.contains(appt.id);

    // ── Minimised row for completed appointments ─────────────────────────────
    if (isCompleted && !isExpanded) {
      return Card(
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
                        appt.farmerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        appt.problem,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
      );
    }

    // ── Full card ─────────────────────────────────────────────────────────────
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appt.farmerName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (appt.farmerPhone.isNotEmpty)
                        Row(
                          children: [
                            const Icon(
                              Icons.phone_outlined,
                              size: 13,
                              color: AppTheme.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              appt.farmerPhone,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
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

            const Divider(height: 20),

            const Text(
              'Problem',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              appt.problem,
              style: const TextStyle(color: AppTheme.textDark),
            ),
            if (appt.problemVoiceBase64 != null) ...[
              const SizedBox(height: 8),
              _voiceMessageWidget(appt),
            ],
            const SizedBox(height: 8),

            if (appt.address.isNotEmpty)
              _infoRow(Icons.location_on_outlined, appt.address),
            _infoRow(
              Icons.calendar_today_outlined,
              'Preferred: ${appt.formattedDate}',
            ),

            _contactButtons(appt),

            // Receipt — URL (new) or base64 (legacy)
            if (appt.receiptUrl != null) ...[
              const SizedBox(height: 14),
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
                        const Text('Could not load receipt.'),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Payment receipt submitted',
                style: TextStyle(fontSize: 12, color: Colors.green),
              ),
            ] else if (appt.receiptBase64 != null) ...[
              const SizedBox(height: 14),
              _lazyImage(
                base64: appt.receiptBase64!,
                apptId: '${appt.id}_receipt',
                label: 'Payment receipt submitted',
                labelColor: Colors.green,
                labelIcon: Icons.check_circle_outline,
                expandedSet: _expandedReceipts,
                dialogTitle: 'Payment Receipt',
              ),
            ],

            const SizedBox(height: 12),

            // ── Prescription ────────────────────────────────────────────────
            if (appt.prescriptionBase64 != null ||
                appt.prescriptionImageUrl != null ||
                appt.prescriptionText != null) ...[
              // Case already closed — show what was submitted
              _closedPrescriptionSection(appt),
            ] else ...[
              // Doctor needs to write/upload prescription
              const Text(
                'Prescription',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),
              _prescriptionWriteSection(appt),
            ],
          ],
        ),
      ),
    );
  }

  /// Shows already-submitted prescription (text and/or image)
  Widget _closedPrescriptionSection(AppointmentModel appt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 16),
            const SizedBox(width: 6),
            const Text(
              'Case closed — prescription submitted',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),

        // Text prescription
        if (appt.prescriptionText != null &&
            appt.prescriptionText!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.shade100),
            ),
            child: Text(
              appt.prescriptionText!,
              style: const TextStyle(fontSize: 13, color: AppTheme.textDark),
            ),
          ),
        ],

        // Image prescription — URL (new uploads) or base64 (legacy)
        if (appt.prescriptionImageUrl != null) ...[
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                child: InteractiveViewer(
                  child: Image.network(appt.prescriptionImageUrl!),
                ),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                appt.prescriptionImageUrl!,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const SizedBox(
                        height: 80,
                        child: Center(child: CircularProgressIndicator()),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Prescription image attached',
            style: TextStyle(fontSize: 12, color: Colors.green),
          ),
        ] else if (appt.prescriptionBase64 != null) ...[
          const SizedBox(height: 10),
          _lazyImage(
            base64: appt.prescriptionBase64!,
            apptId: '${appt.id}_prescription',
            label: 'Prescription image attached',
            labelColor: Colors.green,
            labelIcon: Icons.image_outlined,
            expandedSet: _expandedPrescriptions,
            dialogTitle: 'Prescription Image',
          ),
        ],
      ],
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

  // ── Profile page ──────────────────────────────────────────────────────────────

  Widget _profilePage() {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final addressController = TextEditingController();
    bool isEditing = false;
    bool isSaving = false;

    return StatefulBuilder(
      builder: (context, setLocal) {
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(_doctorId)
              .snapshots(),
          builder: (context, snap) {
            final data = snap.hasData && snap.data!.exists
                ? snap.data!.data() as Map<String, dynamic>
                : <String, dynamic>{};

            if (!isEditing) {
              nameController.text = data['name'] ?? '';
              phoneController.text = data['phone'] ?? '';
              addressController.text = data['address'] ?? '';
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.blue.shade200,
                            width: 3,
                          ),
                        ),
                        child: ClipOval(
                          child: (data['photoBase64'] as String?) != null
                              ? Image.memory(
                                  base64Decode(data['photoBase64'] as String),
                                  fit: BoxFit.cover,
                                  width: 96,
                                  height: 96,
                                )
                              : Container(
                                  color: Colors.blue.shade50,
                                  alignment: Alignment.center,
                                  child: Text(
                                    (data['name'] ?? 'D')
                                        .substring(0, 1)
                                        .toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 38,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue.shade700,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _isUploadingPhoto
                            ? null
                            : _pickAndUploadDoctorPhoto,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.blue.shade700,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: _isUploadingPhoto
                              ? const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt_outlined,
                                  color: Colors.white,
                                  size: 16,
                                ),
                        ),
                      ),
                    ],
                  ),
                  if ((data['photoBase64'] as String?) != null) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: _removeDoctorPhoto,
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 14,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Remove photo',
                        style: TextStyle(fontSize: 12, color: Colors.red),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'Dr. ${data['name'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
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
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Profile Details',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  if (isEditing) {
                                    setLocal(() => isSaving = true);
                                    try {
                                      await FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(_doctorId)
                                          .update({
                                            'name': nameController.text.trim(),
                                            'phone': phoneController.text
                                                .trim(),
                                            'address': addressController.text
                                                .trim(),
                                          });
                                      setLocal(() => isEditing = false);
                                      if (mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('Profile updated!'),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text('Error: $e')),
                                        );
                                      }
                                    } finally {
                                      setLocal(() => isSaving = false);
                                    }
                                  } else {
                                    setLocal(() => isEditing = true);
                                  }
                                },
                                icon: Icon(
                                  isEditing
                                      ? Icons.save_outlined
                                      : Icons.edit_outlined,
                                  size: 16,
                                ),
                                label: Text(isEditing ? 'Save' : 'Edit'),
                              ),
                            ],
                          ),
                          const Divider(),
                          const SizedBox(height: 8),
                          _editField(
                            'Full Name',
                            nameController,
                            Icons.person_outline,
                            isEditing,
                          ),
                          _editField(
                            'Phone',
                            phoneController,
                            Icons.phone_outlined,
                            isEditing,
                          ),
                          _editField(
                            'Village / District',
                            addressController,
                            Icons.location_on_outlined,
                            isEditing,
                          ),
                        ],
                      ),
                    ),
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
                            content: const Text(
                              'Are you sure you want to logout?',
                            ),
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
                        if (confirm == true)
                          await FirebaseAuth.instance.signOut();
                      },
                      icon: const Icon(Icons.logout, color: Colors.red),
                      label: const Text(
                        'Logout',
                        style: TextStyle(color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _editField(
    String label,
    TextEditingController controller,
    IconData icon,
    bool editable,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        readOnly: !editable,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(
            icon,
            color: editable ? AppTheme.primary : AppTheme.textMuted,
          ),
          filled: editable,
          fillColor: editable ? Colors.white : Colors.transparent,
          border: editable ? const OutlineInputBorder() : InputBorder.none,
          enabledBorder: editable
              ? const OutlineInputBorder()
              : InputBorder.none,
        ),
        style: TextStyle(
          color: editable ? AppTheme.textDark : AppTheme.textMuted,
        ),
      ),
    );
  }

  // ── Scaffold ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final pages = [_dashboardPage(), _appointmentsPage(), _profilePage()];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF5B2C8D),
        title: const Text('Doctor Panel'),
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF5B2C8D),
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            activeIcon: Icon(Icons.assignment),
            label: 'Appointments',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// ── Extension for prescriptionText field ──────────────────────────────────────
// Add this to your AppointmentModel if not already present:
//
// String? get prescriptionText => _data['prescriptionText'] as String?;
