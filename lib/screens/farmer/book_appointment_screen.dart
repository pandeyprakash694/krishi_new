import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:nepali_date_picker/nepali_date_picker.dart' as nepali;

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/services/receipt_validator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'farmer_home_screen.dart';

class _DuplicateReceipt implements Exception {
  const _DuplicateReceipt();
}

class BookAppointmentScreen extends StatefulWidget {
  final String doctorId;
  final String doctorName;
  final String? fixedServiceType; // 'medical' | 'consulting' | null

  const BookAppointmentScreen({
    super.key,
    required this.doctorId,
    required this.doctorName,
    this.fixedServiceType,
  });

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  static const _serviceOptions = [
    (
      id: 'medical',
      label: 'Medical',
      fee: 250,
      validAmounts: [250, 260],
      icon: Icons.medical_services_outlined,
    ),
  ];

  final _formKey = GlobalKey<FormState>();
  final _problemController = TextEditingController();

  DateTime? _selectedDate;
  bool _isLoading = false;

  final _picker = ImagePicker();
  File? _selectedReceipt;
  Uint8List? _selectedReceiptBytes;

  // ── Voice recording ──────────────────────────────────────────────────────────
  final _recorder = FlutterSoundRecorder();
  final _player = AudioPlayer();

  bool _recorderReady = false;
  bool _isRecording = false;
  bool _isPlaying = false;
  String? _recordedPath;
  Duration _recordDuration = Duration.zero;
  Timer? _recordTimer;

  String _inputMode = 'voice'; // 'voice' or 'text'
  int _selectedServiceIndex = 0;
  bool _contentVisible = false;

  ({String id, String label, int fee, List<int> validAmounts, IconData icon})
  get _selectedService => _serviceOptions[_selectedServiceIndex];

  bool get _isConsulting => _selectedService.id == 'consulting';

  String get _topServiceDescription {
    if (_isConsulting) {
      return 'Consulting is for detailed discussion, treatment planning, and follow-up guidance from a vet expert.';
    }
    return 'Medical is best for routine animal health issues and new symptoms that need practical treatment support.';
  }

  String get _topServiceTag {
    return _isConsulting ? 'Remote Guidance' : 'On-ground Care';
  }

  @override
  void initState() {
    super.initState();
    if (widget.fixedServiceType == 'consulting') {
      _selectedServiceIndex = 1;
    } else {
      _selectedServiceIndex = 0;
    }
    _initRecorder();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _contentVisible = true);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isPlaying = false);
    });
  }

  Future<void> _initRecorder() async {
    final status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) return;
    await _recorder.openRecorder();
    setState(() => _recorderReady = true);
  }

  @override
  void dispose() {
    _problemController.dispose();
    _recorder.closeRecorder();
    _player.dispose();
    _recordTimer?.cancel();
    super.dispose();
  }

  // ── Date picker ──────────────────────────────────────────────────────────────

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final pickedDate = await nepali.showMaterialDatePicker(
      context: context,
      initialDate: nepali.NepaliDateTime.fromDateTime(
        now.add(const Duration(days: 1)),
      ),
      firstDate: nepali.NepaliDateTime.fromDateTime(now),
      lastDate: nepali.NepaliDateTime.fromDateTime(
        now.add(const Duration(days: 30)),
      ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (pickedDate != null) {
      if (!mounted) return;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        builder: (context, child) => Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: AppTheme.primary),
          ),
          child: child!,
        ),
      );

      if (pickedTime != null) {
        final pickedDateAd = pickedDate.toDateTime();
        setState(() {
          _selectedDate = DateTime(
            pickedDateAd.year,
            pickedDateAd.month,
            pickedDateAd.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  // ── Recording ────────────────────────────────────────────────────────────────

  Future<void> _startRecording() async {
    if (!_recorderReady) {
      final status = await Permission.microphone.request();
      if (status != PermissionStatus.granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission is required.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
      await _recorder.openRecorder();
      setState(() => _recorderReady = true);
    }

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/problem_voice_${DateTime.now().millisecondsSinceEpoch}.aac';

    await _recorder.startRecorder(toFile: path, codec: Codec.aacADTS);

    _recordDuration = Duration.zero;
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted)
        setState(() => _recordDuration += const Duration(seconds: 1));
    });

    setState(() {
      _isRecording = true;
      _recordedPath = null;
    });
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    final path = await _recorder.stopRecorder();
    setState(() {
      _isRecording = false;
      _recordedPath = path;
    });
  }

  Future<void> _togglePlayback() async {
    if (_recordedPath == null) return;
    if (_isPlaying) {
      await _player.pause();
      setState(() => _isPlaying = false);
    } else {
      await _player.play(DeviceFileSource(_recordedPath!));
      setState(() => _isPlaying = true);
    }
  }

  void _deleteRecording() {
    _recordTimer?.cancel();
    _player.stop();
    setState(() {
      _recordedPath = null;
      _isRecording = false;
      _isPlaying = false;
      _recordDuration = Duration.zero;
    });
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Active appointment check ─────────────────────────────────────────────────

  Future<bool> _hasActiveAppointment(String farmerId) async {
    final snap = await FirebaseFirestore.instance
        .collection('appointments')
        .where('farmerId', isEqualTo: farmerId)
        .get();
    const activeStatuses = {'pending', 'approved', 'in_progress'};
    return snap.docs.any((doc) {
      final data = doc.data();
      final status = (data['status'] ?? '').toString();
      return activeStatuses.contains(status);
    });
  }

  // ── Submit ───────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick a preferred date')),
      );
      return;
    }

    if (_inputMode == 'text') {
      if (!_formKey.currentState!.validate()) return;
    } else {
      if (_recordedPath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please record a voice message describing the problem.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      // Reject very short recordings (< 3 seconds)
      if (_recordDuration.inSeconds < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Voice message too short. Please describe the problem in at least 3 seconds.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    if (_selectedReceiptBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload the payment receipt to proceed.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;

      if (await _hasActiveAppointment(user.uid)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You already have an active appointment.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final userData = userDoc.data() ?? {};

      // Strict role check
      if (userData['role'] != 'farmer') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Only farmers are authorized to submit appointment requests.',
              ),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      bool hasAmount = false;
      bool hasSuccessWord = false;
      String receiptText = '';
      try {
        // OCR Receipt Validation from a stable app temp file.
        final receiptTempDir = await getTemporaryDirectory();
        final receiptTempFile = File(
          '${receiptTempDir.path}/receipt_ocr_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        await receiptTempFile.writeAsBytes(_selectedReceiptBytes!, flush: true);

        final inputImage = InputImage.fromFilePath(receiptTempFile.path);
        final textRecognizer = TextRecognizer(
          script: TextRecognitionScript.latin,
        );

        try {
          final RecognizedText recognizedText = await textRecognizer
              .processImage(inputImage);
          final extractedText = recognizedText.text.toLowerCase().trim();
          receiptText = extractedText;
          if (extractedText.isEmpty) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Could not read receipt text. Please upload a clearer image.',
                  ),
                  backgroundColor: Colors.red,
                ),
              );
              setState(() => _isLoading = false);
            }
            return;
          }
          hasAmount = ReceiptValidator.hasValidAmount(
            extractedText,
            _selectedService.validAmounts,
          );
          hasSuccessWord = RegExp(
            r'success|verified',
          ).hasMatch(extractedText);
        } finally {
          await textRecognizer.close();
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Receipt validation failed. Please upload a valid receipt image.',
              ),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      if (!hasAmount) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Invalid receipt amount. Required amount is Rs ${_selectedService.validAmounts.join(' or Rs ')}.',
              ),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      if (!hasSuccessWord) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Receipt must show a successful/verified payment. Please upload the payment success screenshot.',
              ),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      final txnId =
          ReceiptValidator.findTransactionId(receiptText) ??
          'noid_${user.uid}_${DateTime.now().millisecondsSinceEpoch}';

      final txnRef = FirebaseFirestore.instance
          .collection('used_receipts')
          .doc(txnId);

      final farmerName = userData['name'] ?? user.displayName ?? 'Farmer';

      String? voiceBase64;
      if (_inputMode == 'voice' && _recordedPath != null) {
        final bytes = await File(_recordedPath!).readAsBytes();
        voiceBase64 = base64Encode(bytes);
      }

      final problemText = _inputMode == 'text'
          ? _problemController.text.trim()
          : '[Voice message — tap to listen]';

      final base64Receipt = base64Encode(_selectedReceiptBytes!);
      if (base64Receipt.length > 700000) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image is too large. Please pick a smaller image.'),
              backgroundColor: Colors.orange,
            ),
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      var claimed = false;
      try {
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final snap = await tx.get(txnRef);
          if (snap.exists) throw const _DuplicateReceipt();
          tx.set(txnRef, {
            'farmerId': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
        });
        claimed = true;
      } on _DuplicateReceipt {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'This receipt (transaction ID) was already used. Please upload a new payment receipt.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      try {
        await FirebaseFirestore.instance.collection('appointments').add({
        'farmerId': user.uid,
        'farmerName': farmerName,
        'farmerEmail': userData['email'] ?? user.email ?? '',
        'farmerPhone': userData['phone'] ?? '',
        'address': userData['address'] ?? '',
        'doctorId': widget.doctorId,
        'doctorName': widget.doctorName,
        'serviceType': _selectedService.id,
        'serviceLabel': _selectedService.label,
        'serviceFee': _selectedService.fee,
        'problem': problemText,
        'problemVoiceBase64': voiceBase64,
        'images': [],
        'preferredDate': Timestamp.fromDate(_selectedDate!),
        'status': 'pending',
        'paymentStatus': 'submitted',
        'receiptBase64': base64Receipt,
        'receiptTxnId': txnId,
        'prescriptionBase64': null,
        'prescriptionPdfBase64': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
      } catch (_) {
        if (claimed) await txnRef.delete().catchError((_) {});
        rethrow;
      }

      await OneSignalService.instance.sendToUser(
        uid: widget.doctorId,
        title: '🌾 New Appointment Request',
        body: '$farmerName booked an appointment with you. Tap to respond.',
        data: {'type': 'new_appointment', 'doctorId': widget.doctorId},
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appointment submitted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      // Pop all routes back to FarmerHomeScreen, then switch to service tab
      Navigator.of(context).popUntil((route) => route.isFirst);
      FarmerHomeScreenState.instance?.changeTab(1);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Book Appointment')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _entryReveal(
                  duration: const Duration(milliseconds: 320),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _isConsulting
                            ? const [AppTheme.terracottaStart, AppTheme.terracottaEnd]
                            : const [AppTheme.bannerStart, AppTheme.bannerEnd],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _topServiceTag,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _selectedService.icon,
                              color: Colors.white,
                              size: 20,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${_selectedService.label} Appointment · Rs ${_selectedService.fee}',
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _topServiceDescription,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (widget.fixedServiceType == null) ...[
                  const SizedBox(height: 18),
                  _entryReveal(
                    duration: const Duration(milliseconds: 360),
                    child: const Text(
                      'Select Service *',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _entryReveal(
                    duration: const Duration(milliseconds: 380),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.card),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: List.generate(_serviceOptions.length, (
                          index,
                        ) {
                          final option = _serviceOptions[index];
                          final selected = _selectedServiceIndex == index;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedServiceIndex = index;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.all(5),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppTheme.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      option.icon,
                                      size: 18,
                                      color: selected
                                          ? Colors.white
                                          : AppTheme.textMuted,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      option.label,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : AppTheme.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Rs ${option.fee}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? Colors.white.withOpacity(0.9)
                                            : AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                const SizedBox(height: 18),

                _entryReveal(
                  duration: const Duration(milliseconds: 410),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.primary.withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isConsulting
                              ? Icons.support_agent_outlined
                              : Icons.medical_information_outlined,
                          color: AppTheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _isConsulting
                                ? 'Consulting requests are reviewed for detailed guidance and follow-up planning.'
                                : 'Describe your livestock issue clearly for faster doctor assignment and treatment support.',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                _entryReveal(
                  duration: const Duration(milliseconds: 430),
                  child: const Text(
                    'Describe the Problem *',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Toggle pill
                _entryReveal(
                  duration: const Duration(milliseconds: 450),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.card,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        _modeTab('voice', Icons.mic_outlined, 'Voice Message'),
                        _modeTab('text', Icons.edit_outlined, 'Type Text'),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                _entryReveal(
                  duration: const Duration(milliseconds: 470),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SizeTransition(
                          sizeFactor: animation,
                          axisAlignment: -1,
                          child: child,
                        ),
                      );
                    },
                    child: _inputMode == 'voice'
                        ? _voiceRecorderSection()
                        : TextFormField(
                            key: const ValueKey('text-mode-input'),
                            controller: _problemController,
                            maxLines: 5,
                            decoration: const InputDecoration(
                              hintText:
                                  'e.g. My cattle has been showing fever for 2 days...',
                              alignLabelWithHint: true,
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Please describe the problem';
                              }
                              if (v.trim().length < 10) {
                                return 'Please provide more detail';
                              }
                              return null;
                            },
                          ),
                  ),
                ),

                const SizedBox(height: 24),

                _entryReveal(
                  duration: const Duration(milliseconds: 500),
                  child: const Text(
                    'Preferred Visit Date & Time *',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                _entryReveal(
                  duration: const Duration(milliseconds: 520),
                  child: GestureDetector(
                    onTap: _pickDateTime,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.card,
                        border: Border.all(
                          color: _selectedDate != null
                              ? AppTheme.primary
                              : const Color(0xFFBDBDBD),
                          width: _selectedDate != null ? 2 : 1,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _selectedDate == null
                                ? 'Tap to select a date and time'
                                : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year} at ${TimeOfDay.fromDateTime(_selectedDate!).format(context)}',
                            style: TextStyle(
                              fontSize: 15,
                              color: _selectedDate == null
                                  ? AppTheme.textMuted
                                  : AppTheme.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                _entryReveal(
                  duration: const Duration(milliseconds: 560),
                  child: Text(
                    'Scan QR & Pay (Rs ${_selectedService.fee})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _entryReveal(
                  duration: const Duration(milliseconds: 580),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.card, AppTheme.card],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.card),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 220,
                          height: 220,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.card),
                          ),
                          child: Image.asset(
                            'assets/images/qr.jpg',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'After payment, upload the receipt below. Receipt must show Rs ${_selectedService.validAmounts.join(' or Rs ')} and the word "success" or "verified".',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textMuted,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                _entryReveal(
                  duration: const Duration(milliseconds: 610),
                  child: Text(
                    'Payment Receipt (Rs ${_selectedService.fee}) *',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                _entryReveal(
                  duration: const Duration(milliseconds: 630),
                  child: GestureDetector(
                    onTap: () async {
                      final picked = await _picker.pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 65,
                        maxWidth: 1600,
                        maxHeight: 1800,
                      );
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        if (bytes.isEmpty) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Selected image could not be read.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        setState(() {
                          _selectedReceipt = File(picked.path);
                          _selectedReceiptBytes = bytes;
                        });
                      }
                    },
                    child: Container(
                      height: 136,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: _selectedReceipt != null
                            ? Colors.white
                            : AppTheme.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _selectedReceipt != null
                              ? AppTheme.primary
                              : const Color(0xFFCBD5E1),
                          width: _selectedReceipt != null ? 2 : 1,
                        ),
                      ),
                      child: _selectedReceiptBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                _selectedReceiptBytes!,
                                fit: BoxFit.cover,
                              ),
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 34,
                                  color: AppTheme.textMuted,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Tap to upload receipt',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'JPG or PNG, clear and full screenshot',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 36),

                _entryReveal(
                  duration: const Duration(milliseconds: 670),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppTheme.bannerStart, AppTheme.bannerEnd],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _submit,
                              icon: const Icon(Icons.send_outlined),
                              label: const Text(
                                'Submit Request',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: AppTheme.onPrimary,
                                elevation: 0,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeTab(String mode, IconData icon, String label) {
    final isActive = _inputMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_isRecording) _stopRecording();
          if (_isPlaying) _player.stop();
          setState(() {
            _inputMode = mode;
            _isPlaying = false;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? AppTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? Colors.white : AppTheme.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isActive ? Colors.white : AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _voiceRecorderSection() {
    if (_isRecording) {
      return _recorderBox(
        key: const ValueKey('voice-recording'),
        child: Column(
          children: [
            const Icon(Icons.mic, color: Colors.red, size: 36),
            const SizedBox(height: 8),
            Text(
              _formatDuration(_recordDuration),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.red,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Recording…',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _stopRecording,
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('Stop Recording'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: AppTheme.onPrimary,
              ),
            ),
          ],
        ),
      );
    }

    if (_recordedPath != null) {
      return _recorderBox(
        key: const ValueKey('voice-recorded'),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: Colors.green,
              size: 36,
            ),
            const SizedBox(height: 6),
            const Text(
              'Voice message recorded',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.green,
                fontSize: 14,
              ),
            ),
            Text(
              'Duration: ${_formatDuration(_recordDuration)}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _togglePlayback,
                  icon: Icon(
                    _isPlaying
                        ? Icons.pause_outlined
                        : Icons.play_arrow_outlined,
                    size: 18,
                  ),
                  label: Text(_isPlaying ? 'Pause' : 'Play'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: const BorderSide(color: AppTheme.primary),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _deleteRecording,
                  icon: const Icon(Icons.refresh_outlined, size: 18),
                  label: const Text('Re-record'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return _recorderBox(
      key: const ValueKey('voice-idle'),
      child: Column(
        children: [
          GestureDetector(
            onTap: _startRecording,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withOpacity(0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.mic, color: Colors.white, size: 32),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Tap the mic to start recording',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 4),
          const Text(
            'Describe your problem clearly in your own language',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _recorderBox({required Widget child, Key? key}) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.cardAlt),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [child]),
    );
  }

  Widget _entryReveal({
    required Widget child,
    required Duration duration,
    double offsetY = 0.05,
  }) {
    return AnimatedOpacity(
      opacity: _contentVisible ? 1 : 0,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _contentVisible ? Offset.zero : Offset(0, offsetY),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: child,
      ),
    );
  }
}
