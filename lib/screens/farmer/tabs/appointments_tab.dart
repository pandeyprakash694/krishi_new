import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/models/appointment_model.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/screens/common/pdf_preview_screen.dart';
import 'package:krishi_kranti/screens/chat/chat_screen.dart';
import 'package:krishi_kranti/widgets/prescription_letterhead_card.dart';
import 'package:krishi_kranti/widgets/voice_player_widget.dart';
import '../farmer_home_screen.dart';

class FarmerAppointmentsTab extends StatefulWidget {
  final String? fixedServiceType; // 'medical' | 'consulting' | null

  const FarmerAppointmentsTab({super.key, this.fixedServiceType});

  @override
  State<FarmerAppointmentsTab> createState() => _FarmerAppointmentsTabState();
}

class _FarmerAppointmentsTabState extends State<FarmerAppointmentsTab> {
  final _uid = FirebaseAuth.instance.currentUser!.uid;

  // Cache for fetched doctor phones (doctorId → phone)
  final Map<String, String> _doctorPhoneCache = {};

  final Set<String> _expandedReceipts = {};
  final Set<String> _expandedPrescriptions = {};
  final Set<String> _expandedCases = {};
  final Set<String> _autoClosingAppointmentIds = {};
  bool _isRescheduling = false;
  String? _closingCaseId;
  String? _cancellingCaseId;
  int _farmerServiceTabIndex = 0;
  int _farmerAppointmentsTabIndex = 0;

  List<AppointmentModel> _liveAppointments = [];
  List<AppointmentModel> _completedAppointments = [];
  bool _isLoadingAppointments = true;
  String? _appointmentsError;

  StreamSubscription<QuerySnapshot>? _appointmentsSub;

  @override
  void initState() {
    super.initState();
    _loadAppointments();
    // Keep the list in sync when a doctor accepts, completes, etc.
    _appointmentsSub = FirebaseFirestore.instance
        .collection('appointments')
        .where('farmerId', isEqualTo: _uid)
        .snapshots()
        .skip(1)
        .listen((_) {
          if (mounted && !_isLoadingAppointments) {
            _loadAppointments(silent: true);
          }
        });
  }

  @override
  void dispose() {
    _appointmentsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadAppointments({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoadingAppointments = true;
        _appointmentsError = null;
      });
    }

    try {
      final farmerSnap = await FirebaseFirestore.instance
          .collection('appointments')
          .where('farmerId', isEqualTo: _uid)
          .get(const GetOptions(source: Source.serverAndCache));
      final allAppts =
          farmerSnap.docs.map((d) => AppointmentModel.fromDoc(d)).toList()
            ..sort((a, b) {
              final aDate = a.createdAt ?? DateTime(2000);
              final bDate = b.createdAt ?? DateTime(2000);
              return bDate.compareTo(aDate);
            });

      final autoClosedAny = await _autoCloseOverdueAppointments(allAppts);
      if (autoClosedAny) {
        await _loadAppointments(silent: silent);
        return;
      }

      if (!mounted) return;

      setState(() {
        _liveAppointments = allAppts
            .where((a) => a.status != 'completed' && a.status != 'cancelled')
            .toList();
        _completedAppointments = allAppts
            .where((a) => a.status == 'completed' || a.status == 'cancelled')
            .toList();
        _isLoadingAppointments = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _appointmentsError = e.toString();
        _isLoadingAppointments = false;
      });
    }
  }

  bool _isConsultingService(AppointmentModel appt) {
    if (appt.serviceType.toLowerCase() == 'consulting') return true;
    if ((appt.serviceFee ?? 0) >= 1000) return true;
    if (appt.serviceLabel.toLowerCase().contains('consult')) return true;
    return false;
  }

  bool _shouldAutoClose(AppointmentModel appt) {
    if (appt.status == 'completed') return false;
    if (!appt.hasPrescriptionContent) return false;
    if (appt.prescribedAt == null) return false;
    return DateTime.now().isAfter(
      appt.prescribedAt!.add(const Duration(days: 7)),
    );
  }

  Future<bool> _autoCloseOverdueAppointments(
    List<AppointmentModel> appts,
  ) async {
    var updated = false;
    for (final appt in appts) {
      if (!_shouldAutoClose(appt)) continue;
      if (_autoClosingAppointmentIds.contains(appt.id)) continue;

      _autoClosingAppointmentIds.add(appt.id);
      try {
        await FirebaseFirestore.instance
            .collection('appointments')
            .doc(appt.id)
            .update({
              'status': 'completed',
              'caseClosedBy': 'auto',
              'caseClosedAt': FieldValue.serverTimestamp(),
            });

        if (appt.doctorId != null) {
          await OneSignalService.instance.sendToUser(
            uid: appt.doctorId!,
            title: '✅ Case Auto-Completed',
            body:
                '${appt.farmerName}\'s case was auto-completed after the prescription follow-up period.',
            data: {'type': 'status_update', 'apptId': appt.id},
          );
        }
        updated = true;
      } catch (_) {
      } finally {
        _autoClosingAppointmentIds.remove(appt.id);
      }
    }
    return updated;
  }

  Future<void> _markCaseCompleted(AppointmentModel appt) async {
    setState(() => _closingCaseId = appt.id);
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({
            'status': 'completed',
            'caseClosedBy': 'farmer',
            'caseClosedAt': FieldValue.serverTimestamp(),
          });

      if (appt.doctorId != null) {
        await OneSignalService.instance.sendToUser(
          uid: appt.doctorId!,
          title: '✅ Case Completed by Farmer',
          body: '${appt.farmerName} marked the case as completed.',
          data: {'type': 'case_closed_by_farmer', 'apptId': appt.id},
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Case marked as completed.'),
            backgroundColor: Colors.green,
          ),
        );
      }

      await _loadAppointments();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not close case: $e')));
      }
    } finally {
      if (mounted) setState(() => _closingCaseId = null);
    }
  }

  Future<void> _cancelCase(AppointmentModel appt) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this case?'),
        content: const Text(
          'The doctor will be notified and this case will be closed. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep case'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Cancel case'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _cancellingCaseId = appt.id);
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({
            'status': 'cancelled',
            'cancelledBy': 'farmer',
            'cancelledAt': FieldValue.serverTimestamp(),
          });

      if (appt.doctorId != null && appt.doctorId!.isNotEmpty) {
        await OneSignalService.instance.sendToUser(
          uid: appt.doctorId!,
          title: '❌ Case Cancelled',
          body: '${appt.farmerName} cancelled their case.',
          data: {'type': 'case_cancelled', 'apptId': appt.id},
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Case cancelled.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      await _loadAppointments(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not cancel case: $e')));
      }
    } finally {
      if (mounted) setState(() => _cancellingCaseId = null);
    }
  }

  void _openPrescriptionPdf(AppointmentModel appt) {
    final pdfBase64 = appt.prescriptionPdfBase64;
    if (pdfBase64 == null || pdfBase64.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          pdfBytes: base64Decode(pdfBase64),
          title: 'Prescription PDF',
          fileName: 'Krishi_Kranti_Prescription_${appt.id}.pdf',
        ),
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
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      } else {
        throw Exception('Cannot launch dialer');
      }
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
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Cannot launch WhatsApp');
      }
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

  // ── Reschedule appointment ──────────────────────────────────────────────────

  Future<void> _rescheduleAppointment(AppointmentModel appt) async {
    // Pick a new date
    final pickedDate = await showDatePicker(
      context: context,
      initialDate:
          appt.preferredDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      helpText: 'Select new preferred date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (pickedDate == null || !mounted) return;

    // Pick a new time
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: appt.preferredDate != null
          ? TimeOfDay.fromDateTime(appt.preferredDate!)
          : TimeOfDay.now(),
      helpText: 'Select new preferred time',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (pickedTime == null || !mounted) return;

    final newDate = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    // Confirm with the farmer
    final formattedNew =
        '${newDate.day}/${newDate.month}/${newDate.year} at ${TimeOfDay.fromDateTime(newDate).format(context)}';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.schedule, color: AppTheme.primary),
            SizedBox(width: 8),
            Text('Confirm Reschedule'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (appt.preferredDate != null) ...[
              Text(
                'Current: ${appt.formattedDate}',
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              'New: $formattedNew',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'The doctor will be notified about the schedule change.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isRescheduling = true);
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({
            'preferredDate': Timestamp.fromDate(newDate),
            'rescheduledAt': FieldValue.serverTimestamp(),
            'rescheduledByFarmer': true,
          });

      // Notify the assigned doctor
      if (appt.doctorId != null) {
        await OneSignalService.instance.sendToUser(
          uid: appt.doctorId!,
          title: '📅 Appointment Rescheduled',
          body:
              '${appt.farmerName} has rescheduled to $formattedNew. Please review.',
          data: {'type': 'appointment_rescheduled', 'apptId': appt.id},
        );
      }

      // Also notify admins
      await OneSignalService.instance.sendToAdmins(
        title: '📅 Appointment Rescheduled',
        body: '${appt.farmerName} rescheduled to $formattedNew.',
        data: {'type': 'appointment_rescheduled', 'apptId': appt.id},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Appointment rescheduled successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Reschedule failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isRescheduling = false);
      await _loadAppointments();
    }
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
              color: Colors.orange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.28)),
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
                          foregroundColor: AppTheme.onPrimary,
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
                          foregroundColor: AppTheme.onPrimary,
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

    return const Text(
      'Payment receipt not provided.',
      style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
    );
  }

  // ── Prescription section ─────────────────────────────────────────────────────

  Widget _prescriptionSection(AppointmentModel appt) {
    final hasText = appt.resolvedPrescriptionSolution.isNotEmpty;
    final hasPdf = appt.prescriptionPdfBase64 != null;
    final hasImage = appt.prescriptionBase64 != null;
    final isWaitingForFarmer =
        appt.status != 'completed' &&
        appt.prescribedAt != null &&
        appt.hasPrescriptionContent;

    if (!hasText && !hasImage && !hasPdf) {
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
        if (hasPdf) ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openPrescriptionPdf(appt),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('View Prescription PDF'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                side: BorderSide(color: Colors.red.shade300),
              ),
            ),
          ),
          if (hasText || hasImage) const SizedBox(height: 10),
        ],
        if (!hasPdf && hasText) ...[
          PrescriptionLetterheadCard(
            doctorName: appt.doctorName ?? 'Doctor',
            qualification: appt.doctorQualification ?? '',
            experience: appt.doctorExperience ?? '',
            problem: appt.resolvedPrescriptionProblem,
            solution: appt.resolvedPrescriptionSolution,
            prescribedAt: appt.prescribedAt,
          ),
          if (hasImage) const SizedBox(height: 10),
        ],

        if (appt.prescriptionBase64 != null) ...[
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
        if (appt.status == 'completed' && appt.caseClosedBy != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.green.withValues(alpha: 0.28)),
            ),
            child: Text(
              appt.caseClosedBy == 'auto'
                  ? 'Case closed automatically after 7 days.'
                  : 'Case closed by farmer.',
              style: const TextStyle(
                color: Colors.green,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        if (isWaitingForFarmer) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.28)),
            ),
            child: const Text(
              'Review the prescription and mark the case completed. If no action is taken, the case will close automatically after 7 days.',
              style: TextStyle(
                color: Colors.orange,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _closingCaseId == appt.id
                  ? null
                  : () => _markCaseCompleted(appt),
              icon: _closingCaseId == appt.id
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: Text(
                _closingCaseId == appt.id ? 'Completing…' : 'Case Completed',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: AppTheme.onPrimary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── Appointment card ─────────────────────────────────────────────────────────

  Widget _appointmentCard(AppointmentModel appt) {
    final isExpanded = _expandedCases.contains(appt.id);

    // ── Minimised row for all appointments ────────────────────────────────────
    if (!isExpanded) {
      return RepaintBoundary(
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expandedCases.add(appt.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.medical_services_outlined, color: AppTheme.primary, size: 18),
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
                  StatusBadge(appt.status),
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
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () =>
                        setState(() => _expandedCases.remove(appt.id)),
                    child: const Icon(
                      Icons.expand_less,
                      size: 20,
                      color: AppTheme.textMuted,
                    ),
                  ),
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

              if (appt.isActive) ...[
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

              // ── Reschedule button (only for active appointments) ──────────
              if (appt.isActive) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isRescheduling
                        ? null
                        : () => _rescheduleAppointment(appt),
                    icon: _isRescheduling
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.schedule_outlined, size: 18),
                    label: Text(
                      _isRescheduling
                          ? 'Rescheduling…'
                          : 'Reschedule Appointment',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.orange.shade800,
                      side: BorderSide(color: Colors.orange.shade400),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _cancellingCaseId == appt.id
                        ? null
                        : () => _cancelCase(appt),
                    icon: _cancellingCaseId == appt.id
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Cancel Case'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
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
    if (_isLoadingAppointments) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_appointmentsError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 48),
              const SizedBox(height: 12),
              Text(
                'Error: $_appointmentsError',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _loadAppointments,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final noData = _liveAppointments.isEmpty && _completedAppointments.isEmpty;
    if (noData) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.calendar_month_outlined,
              size: 64,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            const Text(
              'No appointments yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const SizedBox(
              width: 260,
              child: Text(
                'Use Home cards to pick a specialist and book your first consultation.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                final parent = context
                    .findAncestorStateOfType<FarmerHomeScreenState>();
                parent?.changeTab(0);
              },
              icon: const Icon(Icons.home_outlined),
              label: const Text('Go to Home'),
            ),
          ],
        ),
      );
    }

    final medicalLive = _liveAppointments
        .where((a) => !_isConsultingService(a))
        .toList();
    final consultingLive = _liveAppointments
        .where((a) => _isConsultingService(a))
        .toList();
    final medicalCompleted = _completedAppointments
        .where((a) => !_isConsultingService(a))
        .toList();
    final consultingCompleted = _completedAppointments
        .where((a) => _isConsultingService(a))
        .toList();

    final effectiveServiceTabIndex = widget.fixedServiceType == 'consulting'
        ? 1
        : widget.fixedServiceType == 'medical'
        ? 0
        : _farmerServiceTabIndex;

    final selectedLive = effectiveServiceTabIndex == 0
        ? medicalLive
        : consultingLive;
    final selectedCompleted = effectiveServiceTabIndex == 0
        ? medicalCompleted
        : consultingCompleted;
    final selectedServiceLabel = effectiveServiceTabIndex == 0
        ? 'Medical'
        : 'Consulting';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'My Appointments',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              TextButton.icon(
                onPressed: _loadAppointments,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
        if (widget.fixedServiceType == null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(child: _serviceTabButton('Medical', 0)),
                  Expanded(child: _serviceTabButton('Consulting', 1)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(child: _appointmentsTabButton('Live', 0)),
                Expanded(child: _appointmentsTabButton('Completed', 1)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: IndexedStack(
            index: _farmerAppointmentsTabIndex,
            children: [
              _appointmentListView(
                items: selectedLive,
                emptyText:
                    'No active $selectedServiceLabel appointment right now.',
              ),
              _appointmentListView(
                items: selectedCompleted,
                emptyText:
                    'No completed $selectedServiceLabel appointment yet.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _serviceTabButton(String label, int index) {
    final selected = _farmerServiceTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _farmerServiceTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _appointmentsTabButton(String label, int index) {
    final selected = _farmerAppointmentsTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _farmerAppointmentsTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _appointmentListView({
    required List<AppointmentModel> items,
    required String emptyText,
  }) {
    return RefreshIndicator(
      onRefresh: _loadAppointments,
      child: items.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  emptyText,
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) => _appointmentCard(items[index]),
            ),
    );
  }
}
