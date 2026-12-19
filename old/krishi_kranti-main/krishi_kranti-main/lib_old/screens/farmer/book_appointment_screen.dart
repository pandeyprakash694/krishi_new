import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_theme.dart';
import '../../services/onesignal_service.dart';
import 'package:krishi_kranti/screens/farmer/farmer_home_screen.dart';

class BookAppointmentScreen extends StatefulWidget {
  const BookAppointmentScreen({super.key});

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _problemController = TextEditingController();

  DateTime? _selectedDate;
  bool _isLoading = false;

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

  @override
  void initState() {
    super.initState();
    _initRecorder();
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selectedDate = picked);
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
        .where('status', whereIn: ['pending', 'approved', 'in_progress'])
        .get();
    return snap.docs.isNotEmpty;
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
      final farmerName = userData['name'] ?? user.displayName ?? 'Farmer';

      String? voiceBase64;
      if (_inputMode == 'voice' && _recordedPath != null) {
        final bytes = await File(_recordedPath!).readAsBytes();
        voiceBase64 = base64Encode(bytes);
      }

      final problemText = _inputMode == 'text'
          ? _problemController.text.trim()
          : '[Voice message — tap to listen]';

      await FirebaseFirestore.instance.collection('appointments').add({
        'farmerId': user.uid,
        'farmerName': farmerName,
        'farmerPhone': userData['phone'] ?? '',
        'address': userData['address'] ?? '',
        'doctorId': null,
        'doctorName': null,
        'problem': problemText,
        'problemVoiceBase64': voiceBase64,
        'images': [],
        'preferredDate': Timestamp.fromDate(_selectedDate!),
        'status': 'pending',
        'paymentStatus': 'unpaid',
        'receiptBase64': null,
        'prescriptionBase64': null,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await OneSignalService.instance.sendToAdmins(
        title: '🌾 New Appointment Request',
        body: '$farmerName needs a vet visit. Tap to assign a doctor.',
        data: {'type': 'new_appointment'},
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appointment submitted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      // Redirect to Appointment Tab (Index 2)
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const FarmerHomeScreen(initialIndex: 2),
        ),
        (route) => false,
      );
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.primary, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Describe your crop or livestock problem clearly. '
                        'A doctor will be assigned within 24 hours.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'Describe the Problem *',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 10),

              // Toggle pill
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    _modeTab('voice', Icons.mic_outlined, 'Voice Message'),
                    _modeTab('text', Icons.edit_outlined, 'Type Text'),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              if (_inputMode == 'voice') _voiceRecorderSection(),

              if (_inputMode == 'text')
                TextFormField(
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

              const SizedBox(height: 24),

              const Text(
                'Preferred Visit Date *',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),

              GestureDetector(
                onTap: _pickDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(
                      color: _selectedDate != null
                          ? AppTheme.primary
                          : const Color(0xFFBDBDBD),
                      width: _selectedDate != null ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(10),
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
                            ? 'Tap to select a date'
                            : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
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

              const SizedBox(height: 36),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed: _submit,
                        icon: const Icon(Icons.send_outlined),
                        label: const Text(
                          'Submit Request',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
              ),
            ],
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
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    if (_recordedPath != null) {
      return _recorderBox(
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

  Widget _recorderBox({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [child]),
    );
  }
}
