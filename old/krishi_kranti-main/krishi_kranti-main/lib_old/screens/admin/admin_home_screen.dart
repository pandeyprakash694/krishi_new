import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_theme.dart';
import 'admin_products_tab.dart';
import 'admin_ads_tab.dart';
import '../../services/onesignal_service.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── Manual assign — admin picks a specific doctor ────────────────────────────

  Future<void> _showManualAssignDialog(String apptId, String farmerName) async {
    // Fetch approved doctors
    final doctorsSnap = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor')
        .where('isApproved', isEqualTo: true)
        .get();

    if (doctorsSnap.docs.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No approved doctors available.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    // Fetch active appointment count per doctor for display
    final Map<String, int> loadMap = {};
    for (final doc in doctorsSnap.docs) {
      final appts = await FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: doc.id)
          .where('status', whereIn: ['pending', 'approved', 'in_progress'])
          .get();
      loadMap[doc.id] = appts.docs.length;
    }

    if (!mounted) return;

    // Show bottom sheet to pick a doctor
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select a Doctor',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Assigning case for: $farmerName',
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ...doctorsSnap.docs.map((doc) {
                final data = doc.data();
                final name = data['name'] ?? 'Doctor';
                final activeCount = loadMap[doc.id] ?? 0;

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade50,
                    child: Text(
                      name.substring(0, 1).toUpperCase(),
                      style: TextStyle(
                        color: Colors.blue.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    'Dr. $name',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '$activeCount active case(s)',
                    style: TextStyle(
                      fontSize: 12,
                      color: activeCount > 3 ? Colors.orange : Colors.green,
                    ),
                  ),
                  trailing: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _assignToDoctor(
                        apptId: apptId,
                        farmerName: farmerName,
                        doctorId: doc.id,
                        doctorName: name,
                      );
                    },
                    child: const Text('Assign'),
                  ),
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ── Auto assign — picks least busy doctor ────────────────────────────────────

  Future<void> _autoAssign(String apptId, String farmerName) async {
    try {
      final doctorsSnap = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .where('isApproved', isEqualTo: true)
          .get();

      if (doctorsSnap.docs.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No approved doctors available.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      String bestDoctorId = '';
      String bestDoctorName = '';
      int minLoad = 999999;

      for (final doc in doctorsSnap.docs) {
        final appts = await FirebaseFirestore.instance
            .collection('appointments')
            .where('doctorId', isEqualTo: doc.id)
            .where('status', whereIn: ['pending', 'approved', 'in_progress'])
            .get();
        if (appts.docs.length < minLoad) {
          minLoad = appts.docs.length;
          bestDoctorId = doc.id;
          bestDoctorName = (doc.data()['name'] ?? 'Doctor') as String;
        }
      }

      await _assignToDoctor(
        apptId: apptId,
        farmerName: farmerName,
        doctorId: bestDoctorId,
        doctorName: bestDoctorName,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Auto-assign failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Shared assign logic (used by both auto and manual) ───────────────────────

  Future<void> _assignToDoctor({
    required String apptId,
    required String farmerName,
    required String doctorId,
    required String doctorName,
  }) async {
    try {
      // Get farmerId for notification
      final apptDoc = await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .get();
      final farmerId = apptDoc.data()?['farmerId'] as String?;

      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .update({
            'doctorId': doctorId,
            'doctorName': doctorName,
            'status': 'approved',
          });

      // Notify farmer
      if (farmerId != null) {
        await OneSignalService.instance.sendToUser(
          uid: farmerId,
          title: '✅ Doctor Assigned',
          body:
              'Dr. $doctorName has been assigned to your case. Please upload payment receipt.',
          data: {'type': 'doctor_assigned', 'apptId': apptId},
        );
      }

      // Notify doctor
      await OneSignalService.instance.sendToUser(
        uid: doctorId,
        title: '📋 New Case Assigned',
        body: 'You have a new case from $farmerName. Tap to view.',
        data: {'type': 'case_assigned', 'apptId': apptId},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Assigned "$farmerName" to Dr. $doctorName'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Assignment failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Doctor approve / reject ──────────────────────────────────────────────────

  Future<void> _approveDoctor(String uid, String name) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'isApproved': true,
      });

      await OneSignalService.instance.sendToUser(
        uid: uid,
        title: '🎉 Account Approved',
        body:
            'Congratulations Dr. $name! Your account is approved. You can now receive cases.',
        data: {'type': 'account_approved'},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dr. $name approved'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _rejectDoctor(String uid, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reject Doctor'),
        content: Text('Reject "$name"? Their role will be set to buyer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'role': 'buyer',
        'isApproved': false,
      });

      await OneSignalService.instance.sendToUser(
        uid: uid,
        title: '❌ Application Not Approved',
        body: 'Your doctor application was not approved. Please contact admin.',
        data: {'type': 'account_rejected'},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"$name" rejected'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  // ── Shared UI helpers ────────────────────────────────────────────────────────

  Widget _alertBanner(
    String message,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
    String? actionLabel,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color.withOpacity(0.9),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          if (onTap != null && actionLabel != null)
            TextButton(
              onPressed: onTap,
              child: Text(
                actionLabel,
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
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

  Widget _userStatCard(String title, int count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                title,
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Tab: Overview ────────────────────────────────────────────────────────────

  Widget _overviewTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('appointments').snapshots(),
      builder: (context, apptSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('users').snapshots(),
          builder: (context, userSnap) {
            final appts = apptSnap.data?.docs ?? [];
            final users = userSnap.data?.docs ?? [];

            final totalAppts = appts.length;
            final completed = appts
                .where((d) => d['status'] == 'completed')
                .length;
            final pending = appts.where((d) => d['status'] == 'pending').length;
            final inProg = appts
                .where((d) => d['status'] == 'in_progress')
                .length;
            final unassigned = appts.where((d) => d['doctorId'] == null).length;
            final totalFarmers = users
                .where((u) => u['role'] == 'farmer')
                .length;
            final totalDoctors = users
                .where((u) => u['role'] == 'doctor')
                .length;
            final pendingDoctors = users
                .where((u) => u['role'] == 'doctor' && u['isApproved'] != true)
                .length;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Admin Dashboard',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Krishi Kranti Management Panel',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.admin_panel_settings_outlined,
                          color: Colors.white38,
                          size: 44,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const SectionHeader('Appointment Stats'),
                  GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _statCard(
                        'Total',
                        totalAppts,
                        Icons.list_alt_outlined,
                        Colors.blueGrey,
                      ),
                      _statCard(
                        'Pending',
                        pending,
                        Icons.hourglass_top_outlined,
                        AppTheme.statusPending,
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
                    ],
                  ),
                  if (unassigned > 0) ...[
                    const SizedBox(height: 12),
                    _alertBanner(
                      '$unassigned appointment(s) not yet assigned.',
                      Icons.warning_amber_outlined,
                      Colors.red,
                      onTap: () => _tabController.animateTo(2),
                      actionLabel: 'Assign Now',
                    ),
                  ],
                  const SizedBox(height: 20),
                  const SectionHeader('User Overview'),
                  Row(
                    children: [
                      Expanded(
                        child: _userStatCard(
                          'Farmers',
                          totalFarmers,
                          Icons.agriculture_outlined,
                          AppTheme.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _userStatCard(
                          'Doctors',
                          totalDoctors,
                          Icons.medical_services_outlined,
                          Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  if (pendingDoctors > 0) ...[
                    const SizedBox(height: 12),
                    _alertBanner(
                      '$pendingDoctors doctor(s) awaiting approval.',
                      Icons.pending_outlined,
                      Colors.amber,
                      onTap: () => _tabController.animateTo(1),
                      actionLabel: 'Review',
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Tab: Doctors ─────────────────────────────────────────────────────────────

  Widget _doctorsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline, color: Colors.red, size: 56),
                  const SizedBox(height: 12),
                  const Text(
                    'Firestore Permission Error',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final docs = snap.data?.docs ?? [];
        final pending = docs.where((d) => d['isApproved'] != true).toList();
        final approved = docs.where((d) => d['isApproved'] == true).toList();

        if (docs.isEmpty) {
          return const Center(
            child: Text(
              'No doctor accounts found.',
              style: TextStyle(color: AppTheme.textMuted),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Pending approval ──────────────────────────────
            if (pending.isNotEmpty) ...[
              SectionHeader('Pending Approval (${pending.length})'),
              ...pending.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.amber.shade100,
                              child: Text(
                                (data['name'] ?? 'D')
                                    .substring(0, 1)
                                    .toUpperCase(),
                                style: TextStyle(
                                  color: Colors.amber.shade800,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data['name'] ?? '—',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    data['email'] ?? '—',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                  if ((data['phone'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Text(
                                      data['phone'].toString(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.amber.shade300,
                                ),
                              ),
                              child: const Text(
                                'Pending',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.deepOrange,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _rejectDoctor(doc.id, data['name'] ?? ''),
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Reject',
                                  style: TextStyle(color: Colors.red),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.red),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _approveDoctor(doc.id, data['name'] ?? ''),
                                icon: const Icon(Icons.check, size: 16),
                                label: const Text('Approve'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
            ],

            if (pending.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Colors.green),
                    SizedBox(width: 10),
                    Text(
                      'No doctors pending approval',
                      style: TextStyle(color: Colors.green),
                    ),
                  ],
                ),
              ),

            // ── Active doctors ────────────────────────────────
            SectionHeader('Active Doctors (${approved.length})'),

            if (approved.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'No approved doctors yet.',
                  style: TextStyle(color: AppTheme.textMuted),
                ),
              ),

            ...approved.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('appointments')
                    .where('doctorId', isEqualTo: doc.id)
                    .snapshots(),
                builder: (context, apptSnap) {
                  final appts = apptSnap.data?.docs ?? [];
                  final active = appts
                      .where((d) => d['status'] != 'completed')
                      .length;
                  final done = appts
                      .where((d) => d['status'] == 'completed')
                      .length;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.blue.shade50,
                        child: Text(
                          (data['name'] ?? 'D').substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        'Dr. ${data['name'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${appts.length} total · $active active · $done done',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active > 0
                              ? Colors.blue.shade50
                              : Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$active active',
                          style: TextStyle(
                            fontSize: 12,
                            color: active > 0
                                ? Colors.blue.shade700
                                : Colors.green,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            }),
          ],
        );
      },
    );
  }

  // ── Tab: Assign Appointments ─────────────────────────────────────────────────

  Widget _appointmentsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isNull: true)
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Error: ${snap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ],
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
                  Icons.assignment_turned_in_outlined,
                  size: 64,
                  color: Colors.green.shade300,
                ),
                const SizedBox(height: 16),
                const Text(
                  'All appointments are assigned!',
                  style: TextStyle(fontSize: 16, color: AppTheme.textMuted),
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _alertBanner(
              '${docs.length} unassigned appointment(s).',
              Icons.assignment_late_outlined,
              Colors.deepOrange,
            ),
            const SizedBox(height: 14),
            ...docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              DateTime? preferred;
              try {
                preferred = (data['preferredDate'] as dynamic)?.toDate();
              } catch (_) {}
              final dateStr = preferred != null
                  ? '${preferred.day}/${preferred.month}/${preferred.year}'
                  : '—';

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Farmer info
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline,
                            color: AppTheme.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              data['farmerName'] ?? '—',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          StatusBadge(data['status'] ?? 'pending'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        data['problem'] ?? '',
                        style: const TextStyle(color: AppTheme.textDark),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: AppTheme.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Preferred: $dateStr',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          if ((data['farmerPhone'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(width: 12),
                            const Icon(
                              Icons.phone_outlined,
                              size: 12,
                              color: AppTheme.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              data['farmerPhone'].toString(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 12),

                      // ── Two assign buttons ──────────────
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showManualAssignDialog(
                                doc.id,
                                data['farmerName'] ?? '',
                              ),
                              icon: const Icon(
                                Icons.person_search_outlined,
                                size: 16,
                              ),
                              label: const Text('Manual Assign'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _autoAssign(doc.id, data['farmerName'] ?? ''),
                              icon: const Icon(
                                Icons.auto_fix_high_outlined,
                                size: 16,
                              ),
                              label: const Text('Auto Assign'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  // ── Scaffold ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_outlined),
            tooltip: 'Logout',
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(icon: Icon(Icons.bar_chart_outlined), text: 'Overview'),
            Tab(icon: Icon(Icons.medical_services_outlined), text: 'Doctors'),
            Tab(icon: Icon(Icons.calendar_month_outlined), text: 'Assign'),
            Tab(icon: Icon(Icons.storefront_outlined), text: 'Products'),
            Tab(icon: Icon(Icons.campaign_outlined), text: 'Ads'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _overviewTab(),
          _doctorsTab(),
          _appointmentsTab(),
          _productsTab(),
          _adsTab(),
        ],
      ),
      floatingActionButton: _buildFab(),
    );
  }

  Widget _productsTab() => const AdminProductsTab();
  Widget _adsTab() => const AdminAdsTab();

  Widget? _buildFab() {
    if (_tabController.index == 3) {
      return FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const ProductFormSheet(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
        backgroundColor: AppTheme.primary,
      );
    }
    if (_tabController.index == 4) {
      return FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const AdFormSheet(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Create Ad'),
        backgroundColor: AppTheme.primary,
      );
    }
    return null;
  }
}
