import 'dart:async';
import 'dart:convert';
import 'package:krishi_kranti/widgets/logout_button.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/config/smtp_config.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/core/services/image_cache_service.dart';
import 'package:krishi_kranti/models/appointment_model.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/services/prescription_email_service.dart';
import 'package:krishi_kranti/services/prescription_pdf_service.dart';
import 'package:krishi_kranti/services/resilient_query_stream.dart';
import 'package:krishi_kranti/screens/chat/chat_screen.dart';
import 'package:krishi_kranti/screens/common/pdf_preview_screen.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';
import 'package:krishi_kranti/widgets/empty_state.dart';
import 'package:krishi_kranti/widgets/marketplace_bridge_panel.dart';
import 'package:krishi_kranti/widgets/prescription_letterhead_card.dart';
import 'package:krishi_kranti/widgets/premium_glass_widgets.dart';
import 'package:krishi_kranti/widgets/news_videos_tab.dart';

class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  final _doctorId = FirebaseAuth.instance.currentUser!.uid;
  bool _isDrBhat = false;
  String? _currentDoctorName;
  final _picker = ImagePicker();

  // Voice message player
  final _voicePlayer = FlutterSoundPlayer();
  bool _voicePlayerReady = false;
  String? _playingApptId; // which appointment is currently playing

  int _currentIndex = 0;

  final Map<String, TextEditingController> _prescriptionProblemControllers = {};
  final Map<String, TextEditingController> _prescriptionSolutionControllers =
      {};
  String? _selectedApptId; // appt currently staging a prescription
  File? _selectedPrescription; // optional image attachment
  bool _isUploading = false;

  bool _isUploadingPhoto = false;

  final Set<String> _expandedReceipts = {};
  final Set<String> _expandedPrescriptions = {};
  final Set<String> _expandedCases = {}; // collapsed by default
  final Set<String> _autoClosingCaseIds = {};
  int _doctorServiceTabIndex = 0;
  int _doctorCasesTabIndex = 0;
  int _liveSubTabIndex = 0; // 0 = Pending, 1 = In Progress
  // Appointment docs are large (voice/receipt/PDF base64, ~140 KB each), so
  // each list is a live, newest-first page that grows with "Load more".
  static const int _pageSize = 20;
  final List<AppointmentModel> _completedCasesCache = [];
  final List<AppointmentModel> _inProgressCasesCache = [];
  final List<AppointmentModel> _pendingCasesCache = [];
  int _pendingLimit = _pageSize;
  int _inProgressLimit = _pageSize;
  int _completedLimit = _pageSize;
  bool _pendingHasMore = false;
  bool _inProgressHasMore = false;
  bool _completedHasMore = false;
  int? _pendingTotal;
  bool _completedCasesLoadedCache = false;
  bool _inProgressCasesLoadedCache = false;
  bool _feedLoaded = false;
  Object? _feedError;
  bool _isLoadingCompletedCases = false;
  String? _completedCasesError;
  bool _isLoadingInProgressCases = false;
  String? _inProgressCasesError;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _pendingSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _inProgressSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _completedSub;

  CollectionReference<Map<String, dynamic>> get _appointmentsCol =>
      FirebaseFirestore.instance.collection('appointments');

  Query<Map<String, dynamic>> _newestFirst(Query<Map<String, dynamic>> q, int n) =>
      q.orderBy('createdAt', descending: true).limit(n);

  // Pending: everything for the head doctor, otherwise only own cases.
  Query<Map<String, dynamic>> get _pendingQuery {
    var q = _appointmentsCol.where('status', isEqualTo: 'pending');
    if (!_isDrBhat) q = q.where('doctorId', isEqualTo: _doctorId);
    return q;
  }

  void _startFeeds() => _startPending();

  void _startPending() {
    _pendingSub?.cancel();
    setState(() {
      _feedLoaded = false;
      _feedError = null;
    });
    _pendingSub = resilientQueryStream(
      _newestFirst(_pendingQuery, _pendingLimit),
    ).listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _pendingCasesCache
            ..clear()
            ..addAll(snap.docs.map(AppointmentModel.fromDoc));
          _pendingHasMore = snap.docs.length >= _pendingLimit;
          _feedLoaded = true;
          _feedError = null;
        });
        _refreshPendingTotal();
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          if (!_feedLoaded) _feedError = e;
        });
      },
    );
  }

  Future<void> _refreshPendingTotal() async {
    try {
      final c = await _pendingQuery.count().get();
      if (mounted) setState(() => _pendingTotal = c.count);
    } catch (_) {}
  }

  Future<void> _loadInProgressCases({bool refresh = false}) async {
    if (!refresh && (_inProgressSub != null && _inProgressCasesError == null)) {
      return;
    }
    _inProgressSub?.cancel();
    setState(() {
      _isLoadingInProgressCases = !_inProgressCasesLoadedCache;
      _inProgressCasesError = null;
    });
    _inProgressSub = resilientQueryStream(
      _newestFirst(
        _appointmentsCol
            .where('doctorId', isEqualTo: _doctorId)
            .where('status', whereIn: ['approved', 'in_progress']),
        _inProgressLimit,
      ),
    ).listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _inProgressCasesCache
            ..clear()
            ..addAll(snap.docs.map(AppointmentModel.fromDoc));
          _inProgressHasMore = snap.docs.length >= _inProgressLimit;
          _inProgressCasesLoadedCache = true;
          _isLoadingInProgressCases = false;
          _inProgressCasesError = null;
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _isLoadingInProgressCases = false;
          if (!_inProgressCasesLoadedCache) _inProgressCasesError = e.toString();
        });
      },
    );
  }

  Future<void> _loadCompletedCases({bool refresh = false}) async {
    if (!refresh && (_completedSub != null && _completedCasesError == null)) {
      return;
    }
    _completedSub?.cancel();
    setState(() {
      _isLoadingCompletedCases = !_completedCasesLoadedCache;
      _completedCasesError = null;
    });
    _completedSub = resilientQueryStream(
      _newestFirst(
        _appointmentsCol
            .where('doctorId', isEqualTo: _doctorId)
            .where('status', isEqualTo: 'completed'),
        _completedLimit,
      ),
    ).listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _completedCasesCache
            ..clear()
            ..addAll(snap.docs.map(AppointmentModel.fromDoc));
          _completedHasMore = snap.docs.length >= _completedLimit;
          _completedCasesLoadedCache = true;
          _isLoadingCompletedCases = false;
          _completedCasesError = null;
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _isLoadingCompletedCases = false;
          if (!_completedCasesLoadedCache) _completedCasesError = e.toString();
        });
      },
    );
  }

  void _loadMore(String list) {
    switch (list) {
      case 'pending':
        _pendingLimit += _pageSize;
        _startPending();
      case 'inProgress':
        _inProgressLimit += _pageSize;
        _loadInProgressCases(refresh: true);
      default:
        _completedLimit += _pageSize;
        _loadCompletedCases(refresh: true);
    }
  }

  bool _isConsultingService(AppointmentModel appt) {
    if (appt.serviceType.toLowerCase() == 'consulting') return true;
    if ((appt.serviceFee ?? 0) >= 1000) return true;
    if (appt.serviceLabel.toLowerCase().contains('consult')) return true;
    return false;
  }

  TextEditingController _problemControllerFor(AppointmentModel appt) {
    final controller = _prescriptionProblemControllers.putIfAbsent(
      appt.id,
      () => TextEditingController(),
    );
    if (controller.text.trim().isEmpty) {
      controller.text = appt.resolvedPrescriptionProblem;
    }
    return controller;
  }

  TextEditingController _solutionControllerFor(AppointmentModel appt) {
    final controller = _prescriptionSolutionControllers.putIfAbsent(
      appt.id,
      () => TextEditingController(),
    );
    if (controller.text.trim().isEmpty &&
        appt.resolvedPrescriptionSolution.isNotEmpty) {
      controller.text = appt.resolvedPrescriptionSolution;
    }
    return controller;
  }

  @override
  void initState() {
    super.initState();
    _initVoicePlayer();
    _checkIfDrBhat();
    _startFeeds();
  }

  int get _pendingCount => _pendingTotal ?? _pendingCasesCache.length;

  Future<void> _checkIfDrBhat() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = doc.data() ?? {};
      _currentDoctorName = data['name']?.toString();
      final phone = (data['phone'] ?? '').toString();
      
      if (phone.contains('9849895711') || (user.phoneNumber != null && user.phoneNumber!.contains('9849895711'))) {
        if (!mounted) return;
        setState(() => _isDrBhat = true);
        _startPending();
      }
    }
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
    _pendingSub?.cancel();
    _inProgressSub?.cancel();
    _completedSub?.cancel();
    for (final c in _prescriptionProblemControllers.values) {
      c.dispose();
    }
    for (final c in _prescriptionSolutionControllers.values) {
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
              foregroundColor: AppTheme.onPrimary,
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
      final updates = <String, dynamic>{'status': 'in_progress'};
      if (appt.doctorId != _doctorId) {
        updates['doctorId'] = _doctorId;
        if (_currentDoctorName != null) updates['doctorName'] = _currentDoctorName;
      }
      
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update(updates);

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

  Future<void> _reassignCase(AppointmentModel appt) async {
    final docs = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor')
        .get();
        
    final doctors = docs.docs.map((d) {
      final data = d.data();
      return {
        'id': d.id,
        'name': (data['name'] ?? 'Unknown Doctor').toString(),
      };
    }).toList();

    if (!mounted) return;

    final selectedDoctor = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Reassign Case'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: doctors.length,
              itemBuilder: (context, index) {
                final doc = doctors[index];
                return ListTile(
                  title: Text(doc['name']!),
                  onTap: () => Navigator.pop(context, doc),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );

    if (selectedDoctor != null && selectedDoctor['id'] != appt.doctorId) {
      try {
        await FirebaseFirestore.instance
            .collection('appointments')
            .doc(appt.id)
            .update({
          'doctorId': selectedDoctor['id'],
          'doctorName': selectedDoctor['name'],
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Reassigned to ${selectedDoctor['name']}'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  // ignore: unused_element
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

  bool _shouldAutoClose(AppointmentModel appt) {
    if (appt.status == 'completed' || appt.status == 'cancelled') return false;
    if (!appt.hasPrescriptionContent) return false;
    if (appt.prescribedAt == null) return false;
    return DateTime.now().isAfter(
      appt.prescribedAt!.add(const Duration(days: 7)),
    );
  }

  Future<void> _autoCloseCaseIfNeeded(AppointmentModel appt) async {
    if (!_shouldAutoClose(appt)) return;
    if (_autoClosingCaseIds.contains(appt.id)) return;

    _autoClosingCaseIds.add(appt.id);
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update({
            'status': 'completed',
            'caseClosedBy': 'auto',
            'caseClosedAt': FieldValue.serverTimestamp(),
          });

      await OneSignalService.instance.sendToUser(
        uid: appt.farmerId,
        title: '✅ Case Auto-Completed',
        body:
            'Your appointment with Dr. ${appt.doctorName ?? 'your vet'} was auto-completed after the prescription follow-up period.',
        data: {'type': 'status_update', 'apptId': appt.id},
      );
    } catch (_) {
    } finally {
      _autoClosingCaseIds.remove(appt.id);
    }
  }

  // ── Prescription: optional image attachment ───────────────────────────────────

  Future<void> _pickPrescriptionImage(String apptId, ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 55,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (picked == null) return;
    setState(() {
      _selectedPrescription = File(picked.path);
      _selectedApptId = apptId;
    });
  }

  Future<void> _choosePrescriptionImageSource(String apptId) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Attach Prescription Image',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x14219653),
                    child: Icon(
                      Icons.camera_alt_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                  title: const Text('Use camera'),
                  subtitle: const Text('Capture and send immediately'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickPrescriptionImage(apptId, ImageSource.camera);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x14219653),
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                  title: const Text('Choose from gallery'),
                  subtitle: const Text('Select an existing image'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickPrescriptionImage(apptId, ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _removePrescriptionImage() {
    setState(() => _selectedPrescription = null);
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

  Future<void> _submitPrescription(AppointmentModel appt) async {
    final problemText = _problemControllerFor(appt).text.trim();
    final solutionText = _solutionControllerFor(appt).text.trim();
    final hasImage =
        _selectedApptId == appt.id && _selectedPrescription != null;

    if (problemText.isEmpty || solutionText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please complete both problem and prescription fields.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isUploading = true);
    try {
      final doctorDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_doctorId)
          .get();
      final doctorData = doctorDoc.data() ?? <String, dynamic>{};
      final Uint8List? prescriptionImageBytes = hasImage
          ? await _selectedPrescription!.readAsBytes()
          : null;
      final pdfBytes = await PrescriptionPdfService.instance
          .buildPrescriptionPdf(
            doctorName: (doctorData['name'] ?? appt.doctorName ?? 'Doctor')
                .toString(),
            qualification: (doctorData['expertise'] ?? '').toString(),
            experience: (doctorData['experience'] ?? '').toString(),
            nvcNumber:
                (doctorData['nvcNumber'] ?? doctorData['nmcNumber'] ?? '')
                    .toString(),
            problem: problemText,
            solution: solutionText,
            prescribedAt: DateTime.now(),
            prescriptionImageBytes: prescriptionImageBytes,
          );
      final pdfBase64 = base64Encode(pdfBytes);
      if (pdfBase64.length > 700000) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Generated prescription PDF is too large. Use a smaller attached image.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        setState(() => _isUploading = false);
        return;
      }

      final Map<String, dynamic> updates = {
        'status': 'in_progress',
        'prescribedAt': FieldValue.serverTimestamp(),
        'prescriptionProblem': problemText,
        'prescriptionSolution': solutionText,
        'prescriptionText': solutionText,
        'prescriptionPdfBase64': pdfBase64,
        'doctorQualification': (doctorData['expertise'] ?? '').toString(),
        'doctorExperience': (doctorData['experience'] ?? '').toString(),
        'doctorNvcNumber':
            (doctorData['nvcNumber'] ?? doctorData['nmcNumber'] ?? '')
                .toString(),
        'doctorNmcNumber':
            (doctorData['nvcNumber'] ?? doctorData['nmcNumber'] ?? '')
                .toString(),
        'caseClosedBy': FieldValue.delete(),
        'caseClosedAt': FieldValue.delete(),
      };

      if (hasImage) {
        final bytes = await _selectedPrescription!.readAsBytes();
        final b64 = base64Encode(bytes);
        if (b64.length > 700000) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Image too large. Please use a smaller image.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          setState(() => _isUploading = false);
          return;
        }
        updates['prescriptionBase64'] = b64;
      }

      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(appt.id)
          .update(updates);

      setState(() {
        _selectedPrescription = null;
        _selectedApptId = null;
      });

      await OneSignalService.instance.sendToUser(
        uid: appt.farmerId,
        title: '📄 Prescription Ready',
        body:
            'Dr. ${appt.doctorName ?? 'Your vet'} has submitted your prescription. Review it and close the case when done.',
        data: {'type': 'prescription_uploaded', 'apptId': appt.id},
      );

      final emailResult = await PrescriptionEmailService.instance
          .sendPrescription(
            appointment: appt,
            doctorName: (doctorData['name'] ?? appt.doctorName ?? 'Doctor')
                .toString(),
            qualification: (doctorData['expertise'] ?? '').toString(),
            experience: (doctorData['experience'] ?? '').toString(),
            problem: problemText,
            solution: solutionText,
            pdfBytes: pdfBytes,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              emailResult.sent
                  ? 'Prescription submitted and emailed successfully.'
                  : 'Prescription submitted. ${emailResult.message}',
            ),
            backgroundColor: emailResult.sent ? Colors.green : Colors.orange,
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
        appt.paymentStatus == 'submitted' ||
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
                  foregroundColor: AppTheme.onPrimary,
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
                  foregroundColor: AppTheme.onPrimary,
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
    final problemController = _problemControllerFor(appt);
    final solutionController = _solutionControllerFor(appt);
    final isFollowUpEdit = appt.hasPrescriptionContent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (appt.status == 'approved' || appt.status == 'pending') ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _markInProgress(appt),
              icon: const Icon(Icons.play_arrow_outlined, size: 18),
              label: const Text('Start Case (Mark In Progress)'),
            ),
          ),
          if (_isDrBhat) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _reassignCase(appt),
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('Reassign Case'),
              ),
            ),
          ],
          const SizedBox(height: 6),
          const Text(
            'No payment verification required. You can directly start the case and upload prescription when needed.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),
        ],

        TextField(
          controller: problemController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Problem',
            hintText:
                'Summarize the farmer\'s problem for the prescription letterhead.',
            hintStyle: const TextStyle(fontSize: 13),
            alignLabelWithHint: true,
            filled: true,
            fillColor: AppTheme.card,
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

        TextField(
          controller: solutionController,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Prescription',
            hintText:
                'Write the prescription or treatment plan.\ne.g. Give Oxytetracycline 10ml twice daily for 5 days.',
            hintStyle: const TextStyle(fontSize: 13),
            alignLabelWithHint: true,
            filled: true,
            fillColor: AppTheme.card,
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

        Text(
          isFollowUpEdit
              ? 'This follow-up session can update the existing prescription and regenerate the PDF.'
              : 'You can edit the problem before generating the PDF.',
          style: TextStyle(color: AppTheme.textDark, fontSize: 12),
        ),

        const SizedBox(height: 10),

        if (isThisSelected && _selectedPrescription != null) ...[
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
          TextButton.icon(
            onPressed: () {
              setState(() => _selectedApptId = appt.id);
              _choosePrescriptionImageSource(appt.id);
            },
            icon: const Icon(Icons.add_a_photo_outlined, size: 16),
            label: const Text('Add image from camera or gallery'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.textMuted,
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 6),
        ],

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
                : Text(
                    isFollowUpEdit
                        ? 'Update Prescription'
                        : 'Submit Prescription',
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          SmtpConfig.isConfigured
              ? 'Prescription PDF will be saved and emailed to the farmer if a registered email is available.'
              : 'Prescription PDF will be saved in the app. Email delivery is currently unavailable.',
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.bannerStart, AppTheme.bannerEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome to Vet Panel',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Manage your appointments, chat with farmers, and provide prescriptions directly from this dashboard.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.medical_services, color: Colors.white, size: 32),
          ),
        ],
      ),
    );
  }

  Widget _dashboardPage() {
    return AnimatedAmbientBackground(
      child: SingleChildScrollView(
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
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppTheme.getGreeting(),
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Dr. $name',
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                    const Text(
                      'Krishi Kranti — Vet Panel',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            _buildWelcomeCard(),

            Builder(
              builder: (context) {
                final pending = _pendingCount;
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Card(
                    color: pending > 0 ? Colors.orange.shade50 : null,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: pending > 0
                            ? Colors.orange
                            : AppTheme.textMuted,
                        child: Text(
                          '$pending',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        pending == 1
                            ? '1 new case waiting'
                            : '$pending new cases waiting',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        pending > 0
                            ? 'Tap to review and accept'
                            : 'No pending cases right now',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => setState(() => _currentIndex = 1),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('ads')
                      .where('active', isEqualTo: true)
                      .snapshots(),
                  builder: (context, adSnap) {
                    final allAds = adSnap.data?.docs ?? [];
                    final doctorAds = allAds.where((d) {
                      final data = d.data() as Map<String, dynamic>;
                      final audience = data['targetAudience'] ?? 'all';
                      return audience == 'doctor' || audience == 'all';
                    }).toList();
                    if (doctorAds.isEmpty) return const SizedBox.shrink();
                    return _DoctorAdBanner(ads: doctorAds);
                  },
                ),
                const SizedBox(height: 16),
                MarketplaceBridgePanel(
                  onOpenMarketplace: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const CustomerHomeScreen(initialIndex: 1),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
  }

  // ── Appointments page ─────────────────────────────────────────────────────────

  Widget _appointmentsPage({String? fixedServiceType}) {
    return Builder(
      builder: (context) {
        if (!_feedLoaded && _feedError == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!_feedLoaded && _feedError != null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Could not load cases.\n$_feedError',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _startFeeds,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final appts = List<AppointmentModel>.of(_pendingCasesCache);

        for (final appt in List<AppointmentModel>.of(_inProgressCasesCache)) {
          _autoCloseCaseIfNeeded(appt);
        }

        final medicalAppts = appts
            .where((a) => !_isConsultingService(a))
            .toList();
        final consultingAppts = appts
            .where((a) => _isConsultingService(a))
            .toList();
        final completedMedicalAppts = _completedCasesCache
            .where((a) => !_isConsultingService(a))
            .toList();
        final completedConsultingAppts = _completedCasesCache
            .where((a) => _isConsultingService(a))
            .toList();
        final inProgressMedicalAppts = _inProgressCasesCache
            .where((a) => !_isConsultingService(a))
            .toList();
        final inProgressConsultingAppts = _inProgressCasesCache
            .where((a) => _isConsultingService(a))
            .toList();

        final selectedPendingAppts = fixedServiceType == 'consulting'
            ? consultingAppts
            : fixedServiceType == 'medical'
            ? medicalAppts
            : (_doctorServiceTabIndex == 0 ? medicalAppts : consultingAppts);
        final selectedInProgressAppts = fixedServiceType == 'consulting'
            ? inProgressConsultingAppts
            : fixedServiceType == 'medical'
            ? inProgressMedicalAppts
            : (_doctorServiceTabIndex == 0
                  ? inProgressMedicalAppts
                  : inProgressConsultingAppts);
        final selectedCompletedAppts = fixedServiceType == 'consulting'
            ? completedConsultingAppts
            : fixedServiceType == 'medical'
            ? completedMedicalAppts
            : (_doctorServiceTabIndex == 0
                  ? completedMedicalAppts
                  : completedConsultingAppts);
        
        final selectedLiveAppts = _liveSubTabIndex == 0 ? selectedPendingAppts : selectedInProgressAppts;
        final serviceLabel = fixedServiceType == 'consulting'
            ? 'Consulting'
            : fixedServiceType == 'medical'
            ? 'Medical'
            : (_doctorServiceTabIndex == 0 ? 'Medical' : 'Consulting');
        final isConsultingView = serviceLabel == 'Consulting';
        final visibleTotal =
            selectedLiveAppts.length +
            (_completedCasesLoadedCache ? selectedCompletedAppts.length : 0);

        return Column(
          children: [
            // ── Service header banner ────────────────────────────────────────
            Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isConsultingView
                      ? const [AppTheme.terracottaStart, AppTheme.terracottaEnd]
                      : const [AppTheme.bannerStart, AppTheme.bannerEnd],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    isConsultingView
                        ? Icons.support_agent_outlined
                        : Icons.medical_services_outlined,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$serviceLabel Cases',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${selectedLiveAppts.length} total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // ── Live / Completed Main Tabs ───────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.card,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _casesTabButton(
                        'Live Cases',
                        0,
                        count: 0, // we'll show counts in the sub-tabs instead
                      ),
                    ),
                    Expanded(
                      child: _casesTabButton(
                        'Completed',
                        1,
                        count: _completedCasesLoadedCache
                            ? selectedCompletedAppts.length
                            : 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // ── Live Sub-tabs (Pending vs In Progress) ───────────────────────
            if (_doctorCasesTabIndex == 0) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _liveSubTabButton(
                        'Pending',
                        0,
                        count: selectedPendingAppts.length,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _liveSubTabButton(
                        'In Progress',
                        1,
                        count: _inProgressCasesLoadedCache
                            ? selectedInProgressAppts.length
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            const SizedBox(height: 8),
            Expanded(
              child: IndexedStack(
                index: _doctorCasesTabIndex,
                children: [
                  _liveSubTabIndex == 0
                      ? _casesListView(
                          items: selectedPendingAppts,
                          loadMoreKey: 'pending',
                          emptyText: 'No pending $serviceLabel cases right now.',
                        )
                      : _inProgressCasesView(
                          items: selectedInProgressAppts,
                          serviceLabel: serviceLabel,
                        ),
                  _completedCasesView(
                    items: selectedCompletedAppts,
                    serviceLabel: serviceLabel,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _serviceTabButton(String label, int index) {
    final selected = _doctorServiceTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _doctorServiceTabIndex = index),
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
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _casesTabButton(String label, int index, {int count = 0}) {
    final selected = _doctorCasesTabIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() => _doctorCasesTabIndex = index);
        if (index == 1 && !_completedCasesLoadedCache) {
          _loadCompletedCases();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppTheme.textMuted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withOpacity(0.25)
                      : AppTheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppTheme.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _liveSubTabButton(String label, int index, {int? count}) {
    final selected = _liveSubTabIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() => _liveSubTabIndex = index);
        if (index == 1 && !_inProgressCasesLoadedCache) {
          _loadInProgressCases();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppTheme.primary.withOpacity(0.5) : Colors.grey.shade300,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? AppTheme.primary : AppTheme.textMuted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primary
                      : Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _completedCasesView({
    required List<AppointmentModel> items,
    required String serviceLabel,
  }) {
    if (_isLoadingCompletedCases) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_completedCasesError != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Could not load completed cases:\n$_completedCasesError',
            style: const TextStyle(color: Colors.red),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _loadCompletedCases,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ],
      );
    }

    if (!_completedCasesLoadedCache) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Completed cases are loaded only when requested to save reads.',
            style: TextStyle(color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _loadCompletedCases,
            icon: const Icon(Icons.history),
            label: const Text('Load Completed Cases'),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadCompletedCases(refresh: true),
      child: _casesListView(
        items: items,
        loadMoreKey: 'completed',
        emptyText: 'No completed $serviceLabel cases yet.\nPull down to refresh.',
      ),
    );
  }

  Widget _inProgressCasesView({
    required List<AppointmentModel> items,
    required String serviceLabel,
  }) {
    if (_isLoadingInProgressCases) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_inProgressCasesError != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Could not load in-progress cases:\n$_inProgressCasesError',
            style: const TextStyle(color: Colors.red),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _loadInProgressCases,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ],
      );
    }

    if (!_inProgressCasesLoadedCache) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'In-Progress cases are loaded only when requested to save reads.',
            style: TextStyle(color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _loadInProgressCases,
            icon: const Icon(Icons.downloading),
            label: const Text('Load In-Progress Cases'),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadInProgressCases(refresh: true),
      child: _casesListView(
        items: items,
        loadMoreKey: 'inProgress',
        emptyText:
            'No in-progress $serviceLabel cases right now.\nPull down to refresh.',
      ),
    );
  }

  Widget _casesListView({
    required List<AppointmentModel> items,
    required String emptyText,
    String? loadMoreKey,
  }) {
    final hasMore = switch (loadMoreKey) {
      'pending' => _pendingHasMore,
      'inProgress' => _inProgressHasMore,
      'completed' => _completedHasMore,
      _ => false,
    };
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(emptyText, style: const TextStyle(color: AppTheme.textMuted)),
          if (hasMore)
            TextButton(
              onPressed: () => _loadMore(loadMoreKey!),
              child: const Text('Load more'),
            ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: items.length + (hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == items.length) {
          return Center(
            child: TextButton(
              onPressed: () => _loadMore(loadMoreKey!),
              child: const Text('Load more'),
            ),
          );
        }
        return RepaintBoundary(child: _appointmentCard(items[index]));
      },
    );
  }

  Widget _appointmentCard(AppointmentModel appt) {
    final isCompleted = appt.status == 'completed';
    final isExpanded = _expandedCases.contains(appt.id);

    // ── Minimised row for appointments ─────────────────────────────
    if (!isExpanded) {
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _expandedCases.add(appt.id)),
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
                    color: isCompleted ? Colors.green.withValues(alpha: 0.16) : AppTheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isCompleted ? Colors.green.withValues(alpha: 0.28) : AppTheme.primary.withOpacity(0.2),
                    ),
                  ),
                  child: Text(
                    isCompleted ? 'Completed' : (appt.status.toUpperCase()),
                    style: TextStyle(
                      fontSize: 11,
                      color: isCompleted ? Colors.green : AppTheme.primary,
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

            // Receipt
            if (appt.receiptBase64 != null) ...[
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
            if (appt.hasPrescriptionContent) ...[
              _submittedPrescriptionSection(appt),
            ],

            if (appt.status != 'completed') ...[
              if (appt.hasPrescriptionContent) const SizedBox(height: 12),
              const Text(
                'Prescription Editor',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),
              _prescriptionWriteSection(appt),
            ] else if (!appt.hasPrescriptionContent) ...[
              const Text(
                'Prescription',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'This case is completed. No prescription content is available.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _submittedPrescriptionSection(AppointmentModel appt) {
    final closedByFarmer = appt.caseClosedBy == 'farmer';
    final autoClosed = appt.caseClosedBy == 'auto';
    final isCompleted = appt.status == 'completed';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isCompleted ? Icons.check_circle : Icons.description_outlined,
              color: isCompleted ? Colors.green : AppTheme.primary,
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(
              isCompleted
                  ? autoClosed
                        ? 'Case auto-closed after 7 days'
                        : closedByFarmer
                        ? 'Case closed by farmer'
                        : 'Completed case'
                  : 'Prescription submitted',
              style: TextStyle(
                color: isCompleted ? Colors.green : AppTheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),

        if (!isCompleted) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.28)),
            ),
            child: const Text(
              'The farmer can mark this case completed after reviewing the prescription. If they do not act, it closes automatically after 7 days.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        if (appt.prescriptionPdfBase64 != null) ...[
          const SizedBox(height: 10),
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
        ] else if (appt.resolvedPrescriptionSolution.isNotEmpty) ...[
          const SizedBox(height: 10),
          PrescriptionLetterheadCard(
            doctorName: appt.doctorName ?? 'Doctor',
            qualification: appt.doctorQualification ?? '',
            experience: appt.doctorExperience ?? '',
            problem: appt.resolvedPrescriptionProblem,
            solution: appt.resolvedPrescriptionSolution,
            prescribedAt: appt.prescribedAt,
          ),
        ],

        if (appt.prescriptionBase64 != null) ...[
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
    final emailController = TextEditingController();
    final addressController = TextEditingController();
    final nmcController = TextEditingController();
    bool isEditing = false;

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
              emailController.text = data['email'] ?? '';
              addressController.text = data['address'] ?? '';
              nmcController.text =
                  (data['nvcNumber'] ?? data['nmcNumber'] ?? '').toString();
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
                            color: Colors.blue.withValues(alpha: 0.28),
                            width: 3,
                          ),
                        ),
                        child: ClipOval(
                          child: (data['photoBase64'] as String?) != null
                              ? Image.memory(
                                  ImageCacheService.instance.getSync(
                                    data['photoBase64'] as String,
                                  ),
                                  fit: BoxFit.cover,
                                  width: 96,
                                  height: 96,
                                )
                              : Container(
                                  color: Colors.blue.withValues(alpha: 0.16),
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
                    '${data['name'] ?? ''}',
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
                      color: Colors.blue.withValues(alpha: 0.16),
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
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      (data['nvcNumber'] ?? data['nmcNumber'] ?? '')
                              .toString()
                              .trim()
                              .isEmpty
                          ? 'NVC: Not added'
                          : 'NVC: ${data['nvcNumber'] ?? data['nmcNumber']}',
                      style: TextStyle(
                        color: AppTheme.primary,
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
                                            'nvcNumber': nmcController.text
                                                .trim(),
                                            'nmcNumber': nmcController.text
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
                                    } finally {}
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
                            'Email Address',
                            emailController,
                            Icons.email_outlined,
                            false,
                          ),
                          _editField(
                            'Village / District',
                            addressController,
                            Icons.location_on_outlined,
                            isEditing,
                          ),
                          _editField(
                            'NVC Number',
                            nmcController,
                            Icons.badge_outlined,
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
                        if (confirm == true) await AuthService().logout();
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
    final pages = [
      _dashboardPage(),
      _appointmentsPage(fixedServiceType: 'medical'),
      const NewsVideosTab(),
      _profilePage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor Panel'),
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
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(_doctorId)
                .snapshots(),
            builder: (context, snap) {
              if (!snap.hasData || !snap.data!.exists)
                return const SizedBox.shrink();
              final data = snap.data!.data() as Map<String, dynamic>;
              final isOnline = data['isOnline'] == true;

              return Row(
                children: [
                  Text(
                    isOnline ? 'Online' : 'Offline',
                    style: TextStyle(
                      color: isOnline ? AppTheme.primary : AppTheme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Switch(
                    value: isOnline,
                    activeColor: AppTheme.primary,
                    onChanged: (val) async {
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(_doctorId)
                          .update({'isOnline': val});
                    },
                  ),
                ],
              );
            },
          ),
          const LogoutButton(),
        ],
      ),
      body:
          pages[_currentIndex >= pages.length
              ? pages.length - 1
              : _currentIndex],
      bottomNavigationBar: Builder(
        builder: (context) {
          final pending = _pendingCount;
          return BottomNavigationBar(
            currentIndex: _currentIndex >= 4 ? 3 : _currentIndex,
            selectedItemColor: AppTheme.primary,
            unselectedItemColor: AppTheme.textMuted,
            type: BottomNavigationBarType.fixed,
            onTap: (i) => setState(() => _currentIndex = i),
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.dashboard_outlined),
                activeIcon: Icon(Icons.dashboard),
                label: 'Dashboard',
              ),
              BottomNavigationBarItem(
                icon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.medical_services_outlined),
                ),
                activeIcon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.medical_services),
                ),
                label: 'Medical',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.newspaper_outlined),
                activeIcon: Icon(Icons.newspaper),
                label: 'Agri Pulse',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.person_outline),
                activeIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Extension for prescriptionText field ──────────────────────────────────────
// Add this to your AppointmentModel if not already present:
//
// String? get prescriptionText => _data['prescriptionText'] as String?;

// ── Doctor Ad Banner ──────────────────────────────────────────────────────────

class _DoctorAdBanner extends StatefulWidget {
  final List<QueryDocumentSnapshot> ads;
  const _DoctorAdBanner({required this.ads});

  @override
  State<_DoctorAdBanner> createState() => _DoctorAdBannerState();
}

class _DoctorAdBannerState extends State<_DoctorAdBanner> {
  final PageController _controller = PageController();
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    Future.delayed(const Duration(seconds: 5), () {
      if (!mounted || widget.ads.isEmpty) return;
      final next = (_current + 1) % widget.ads.length;
      if (_controller.hasClients) {
        _controller.animateToPage(
          next,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
      _startAutoPlay();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ads = widget.ads;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Special Offers',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 140,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _current = i),
            itemCount: ads.length,
            itemBuilder: (context, i) {
              final data = ads[i].data() as Map<String, dynamic>;
              return _DoctorAdCard(data: data);
            },
          ),
        ),
        if (ads.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              ads.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _current == i ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _current == i
                      ? const Color(0xFF00F0FF)
                      : Colors.white24,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DoctorAdCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _DoctorAdCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final title = data['title'] ?? 'Special Offer';
    final description = data['description'] ?? '';
    final hasImage = (data['imageBase64'] ?? '').toString().isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [AppTheme.bannerStart, AppTheme.bannerEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withOpacity(0.15)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showDetails(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                if (hasImage) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      ImageCacheService.instance.getSync(data['imageBase64']),
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '🩺 For Doctors',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Flexible(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Flexible(
                          child: Text(
                            description,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 12,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.white.withOpacity(0.4),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final title = data['title'] ?? '';
    final description = data['description'] ?? '';
    final link = data['link'] ?? '';
    final hasImage = (data['imageBase64'] ?? '').toString().isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (hasImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  ImageCacheService.instance.getSync(data['imageBase64']),
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(fontSize: 14, color: AppTheme.textDark),
              ),
            ],
            if (link.isNotEmpty) ...[
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final uri = Uri.tryParse(link);
                  if (uri != null && await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: Text(
                  link,
                  style: const TextStyle(
                    color: Colors.blue,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
