import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';

/// Watches Firestore in real-time and shows beautiful in-app popup banners
/// when key events happen — appointment assigned, doctor approved, etc.
/// Call [InAppNotificationService.instance.start()] once after login.
class InAppNotificationService {
  InAppNotificationService._();
  static final InAppNotificationService instance = InAppNotificationService._();

  final List<StreamSubscription> _subscriptions = [];
  bool _isRunning = false;

  // Cache of last known values to detect actual changes
  final Map<String, dynamic> _lastKnownValues = {};

  // ── Start watching ────────────────────────────────────────────────────────────

  Future<void> start(BuildContext context) async {
    if (_isRunning) return;
    _isRunning = true;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Fetch user role to decide what to watch
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!userDoc.exists) return;
    final role = (userDoc.data()?['role'] ?? 'farmer').toString();

    switch (role) {
      case 'farmer':
        _watchFarmerEvents(context, user.uid);
        break;
      case 'doctor':
        _watchDoctorEvents(context, user.uid);
        break;
      case 'admin':
        _watchDoctorEvents(context, user.uid);
        break;
    }

    // Admin listeners are dormant while admin control moves to the API layer.
  }

  /// Stop all listeners (call on logout)
  void stop() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _lastKnownValues.clear();
    _isRunning = false;
  }

  // ── Farmer watchers ───────────────────────────────────────────────────────────

  void _watchFarmerEvents(BuildContext context, String uid) {
    // Watch farmer's own appointments for status changes
    final sub = FirebaseFirestore.instance
        .collection('appointments')
        .where('farmerId', isEqualTo: uid)
        .snapshots()
        .listen((snap) {
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.modified) {
              final data = change.doc.data()!;
              final apptId = change.doc.id;
              final status = data['status'] ?? '';
              final doctor = data['doctorName'] ?? 'a doctor';
              final lastKey = 'appt_status_$apptId';
              final last = _lastKnownValues[lastKey];

              // Doctor just assigned
              if (last != status) {
                if (status == 'approved' && last != null) {
                  _show(
                    context,
                    title: '✅ Doctor Assigned!',
                    message: 'Dr. $doctor has been assigned to your case.',
                    color: Colors.green,
                    icon: Icons.medical_services_outlined,
                  );
                } else if (status == 'in_progress' && last != null) {
                  _show(
                    context,
                    title: '🔄 Visit In Progress',
                    message: 'Dr. $doctor has started working on your case.',
                    color: Colors.blue,
                    icon: Icons.pending_actions_outlined,
                  );
                } else if (status == 'completed' && last != null) {
                  _show(
                    context,
                    title: '🎉 Case Completed!',
                    message:
                        'Dr. $doctor has completed your case. Check your prescription.',
                    color: AppTheme.primary,
                    icon: Icons.check_circle_outline,
                  );
                }
                _lastKnownValues[lastKey] = status;
              }

              // Payment just verified by doctor
              final payKey = 'appt_pay_$apptId';
              final isVerified = data['paymentStatus'] == 'verified';
              final wasVerified = _lastKnownValues[payKey] == true;

              if (isVerified &&
                  !wasVerified &&
                  _lastKnownValues.containsKey(payKey)) {
                _show(
                  context,
                  title: '💳 Payment Approved!',
                  message:
                      'Your payment has been verified. You can now call the doctor.',
                  color: Colors.teal,
                  icon: Icons.verified_outlined,
                );
              }
              _lastKnownValues[payKey] = isVerified;

              // Prescription just uploaded
              final prescKey = 'appt_presc_$apptId';
              final hasPresc =
                  data['prescriptionPdfBase64'] != null ||
                  data['prescriptionBase64'] != null;
              final hadPresc = _lastKnownValues[prescKey] == true;

              if (hasPresc &&
                  !hadPresc &&
                  _lastKnownValues.containsKey(prescKey)) {
                _show(
                  context,
                  title: '📄 Prescription Ready!',
                  message: 'Your prescription has been uploaded. Tap to view.',
                  color: Colors.teal,
                  icon: Icons.description_outlined,
                );
              }
              _lastKnownValues[prescKey] = hasPresc;
            }

            // Seed cache on first load
            if (change.type == DocumentChangeType.added) {
              final data = change.doc.data()!;
              final apptId = change.doc.id;
              _lastKnownValues['appt_status_$apptId'] = data['status'];
              _lastKnownValues['appt_presc_$apptId'] =
                  data['prescriptionPdfBase64'] != null ||
                  data['prescriptionBase64'] != null;
              _lastKnownValues['appt_pay_$apptId'] =
                  data['paymentStatus'] == 'verified';
            }
          }
        });

    _subscriptions.add(sub);
  }

  // ── Doctor watchers ───────────────────────────────────────────────────────────

  void _watchDoctorEvents(BuildContext context, String uid) {
    // Watch own user doc for approval status change
    final userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snap) {
          if (!snap.exists) return;
          final data = snap.data()!;
          final isApproved = data['isApproved'] == true;
          const key = 'doctor_approved';

          if (_lastKnownValues.containsKey(key)) {
            final wasApproved = _lastKnownValues[key] == true;
            if (isApproved && !wasApproved) {
              _show(
                context,
                title: '🎉 Account Approved!',
                message:
                    'Your doctor account has been approved. You can now receive cases.',
                color: Colors.green,
                icon: Icons.verified_outlined,
                duration: const Duration(seconds: 6),
              );
            } else if (!isApproved && wasApproved) {
              _show(
                context,
                title: '⚠️ Account Status Changed',
                message:
                    'Your doctor account approval was revoked. Contact admin.',
                color: Colors.orange,
                icon: Icons.warning_amber_outlined,
              );
            }
          }
          _lastKnownValues[key] = isApproved;
        });

    _subscriptions.add(userSub);

    // Watch appointments assigned to this doctor
    final apptSub = FirebaseFirestore.instance
        .collection('appointments')
        .where('doctorId', isEqualTo: uid)
        .where('status', whereIn: ['pending', 'approved', 'in_progress'])
        .limit(20)
        .snapshots()
        .listen((snap) {
          for (final change in snap.docChanges) {
            // New appointment assigned
            if (change.type == DocumentChangeType.added &&
                _lastKnownValues.containsKey('doctor_init_done')) {
              final data = change.doc.data()!;
              final farmer = data['farmerName'] ?? 'A farmer';
              _show(
                context,
                title: '📋 New Case Assigned',
                message: '$farmer has been assigned to you. Tap to view.',
                color: Colors.blue,
                icon: Icons.assignment_outlined,
              );
            }

            // Receipt uploaded on an existing case
            if (change.type == DocumentChangeType.modified) {
              final data = change.doc.data()!;
              final apptId = change.doc.id;
              final hasReceipt = data['receiptBase64'] != null;
              final key = 'receipt_$apptId';

              if (hasReceipt &&
                  _lastKnownValues[key] != true &&
                  _lastKnownValues.containsKey(key)) {
                final farmer = data['farmerName'] ?? 'A farmer';
                _show(
                  context,
                  title: '💳 Payment Receipt Uploaded',
                  message: '$farmer has submitted their payment receipt.',
                  color: Colors.orange,
                  icon: Icons.receipt_outlined,
                );
              }

              _lastKnownValues[key] = hasReceipt;
            }

            // Seed cache
            if (change.type == DocumentChangeType.added) {
              final data = change.doc.data()!;
              final apptId = change.doc.id;
              _lastKnownValues['receipt_$apptId'] =
                  data['receiptBase64'] != null;
            }
          }

          // Mark initial load done so future adds trigger notifications
          _lastKnownValues['doctor_init_done'] = true;
        });

    _subscriptions.add(apptSub);
  }

  // ── Admin watchers ────────────────────────────────────────────────────────────

  void _watchAdminEvents(BuildContext context) {
    // Watch for new appointments (unassigned) — capped to protect quota
    final apptSub = FirebaseFirestore.instance
        .collection('appointments')
        .where('doctorId', isNull: true)
        .limit(20)
        .snapshots()
        .listen((snap) {
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added &&
                _lastKnownValues.containsKey('admin_init_done')) {
              final data = change.doc.data()!;
              final farmer = data['farmerName'] ?? 'A farmer';
              _show(
                context,
                title: '🌾 New Appointment Request',
                message: '$farmer needs a vet. Go to Assign tab.',
                color: AppTheme.primary,
                icon: Icons.agriculture_outlined,
              );
            }
          }
          _lastKnownValues['admin_init_done'] = true;
        });

    _subscriptions.add(apptSub);

    // Watch for new doctor registration requests — capped
    final doctorSub = FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor')
        .where('isApproved', isEqualTo: false)
        .limit(20)
        .snapshots()
        .listen((snap) {
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added &&
                _lastKnownValues.containsKey('admin_doctor_init_done')) {
              final data = change.doc.data()!;
              final name = data['name'] ?? 'A doctor';
              _show(
                context,
                title: '👨‍⚕️ New Doctor Registration',
                message: '$name registered as a doctor and needs approval.',
                color: Colors.amber.shade800,
                icon: Icons.person_add_outlined,
              );
            }
          }
          _lastKnownValues['admin_doctor_init_done'] = true;
        });

    _subscriptions.add(doctorSub);

    // Watch for payment receipts submitted — capped
    final receiptSub = FirebaseFirestore.instance
        .collection('appointments')
        .where('paymentStatus', isEqualTo: 'submitted')
        .limit(20)
        .snapshots()
        .listen((snap) {
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added &&
                _lastKnownValues.containsKey('admin_receipt_init_done')) {
              final data = change.doc.data()!;
              final farmer = data['farmerName'] ?? 'A farmer';
              _show(
                context,
                title: '💳 Payment Receipt Received',
                message: '$farmer submitted a receipt for verification.',
                color: Colors.green,
                icon: Icons.receipt_long_outlined,
              );
            }
          }
          _lastKnownValues['admin_receipt_init_done'] = true;
        });

    _subscriptions.add(receiptSub);
  }

  // ── Global watcher: new appointment ticker for all in-app users ────────────

  void _watchLiveBookingTicker(BuildContext context) {
    final sub = FirebaseFirestore.instance
        .collection('appointments')
        .orderBy('createdAt', descending: true)
        .limit(5)
        .snapshots()
        .listen((snap) {
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added &&
                _lastKnownValues.containsKey('live_booking_init_done')) {
              final data = change.doc.data() ?? <String, dynamic>{};
              final farmer = (data['farmerName'] ?? 'A farmer').toString();
              _showBottomTicker(
                context,
                message: 'New appointment booked by $farmer',
              );
            }
          }

          _lastKnownValues['live_booking_init_done'] = true;
        });

    _subscriptions.add(sub);
  }

  // ── Show banner ───────────────────────────────────────────────────────────────

  void _show(
    BuildContext context, {
    required String title,
    required String message,
    required Color color,
    required IconData icon,
    Duration duration = const Duration(seconds: 4),
  }) {
    // Use overlayEntry so it shows on top of everything
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => _InAppBanner(
        title: title,
        message: message,
        color: color,
        icon: icon,
        duration: duration,
        onDismiss: () => entry.remove(),
      ),
    );

    overlay.insert(entry);
  }

  void _showBottomTicker(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => _BottomTickerBanner(
        message: message,
        duration: duration,
        onDismiss: () => entry.remove(),
      ),
    );

    overlay.insert(entry);
  }
}

// ── In-App Banner Widget ──────────────────────────────────────────────────────

class _InAppBanner extends StatefulWidget {
  final String title;
  final String message;
  final Color color;
  final IconData icon;
  final Duration duration;
  final VoidCallback onDismiss;

  const _InAppBanner({
    required this.title,
    required this.message,
    required this.color,
    required this.icon,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_InAppBanner> createState() => _InAppBannerState();
}

class _InAppBannerState extends State<_InAppBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    // Slide in
    _controller.forward();

    // Auto dismiss after duration
    Future.delayed(widget.duration, _dismiss);
  }

  void _dismiss() async {
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(14),
            child: GestureDetector(
              onTap: _dismiss,
              onVerticalDragEnd: (_) => _dismiss(),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: widget.color.withOpacity(0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Icon circle
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: widget.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(widget.icon, color: widget.color, size: 22),
                    ),
                    const SizedBox(width: 12),
                    // Text
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: widget.color,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.message,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Close button
                    GestureDetector(
                      onTap: _dismiss,
                      child: Icon(
                        Icons.close,
                        size: 18,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomTickerBanner extends StatefulWidget {
  final String message;
  final Duration duration;
  final VoidCallback onDismiss;

  const _BottomTickerBanner({
    required this.message,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_BottomTickerBanner> createState() => _BottomTickerBannerState();
}

class _BottomTickerBannerState extends State<_BottomTickerBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _fade = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();
    Future.delayed(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 12,
      right: 12,
      bottom: MediaQuery.of(context).padding.bottom + 12,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.campaign_outlined,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
