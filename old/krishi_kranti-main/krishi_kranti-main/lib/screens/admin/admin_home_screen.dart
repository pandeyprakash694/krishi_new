import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:image_picker/image_picker.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/core/doctor_categories.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';
import 'package:krishi_kranti/screens/admin/admin_products_tab.dart';
import 'package:krishi_kranti/screens/admin/admin_ads_tab.dart';
import 'package:krishi_kranti/screens/admin/admin_news_tab.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/widgets/dashboard_widgets.dart';
import 'package:krishi_kranti/widgets/premium_glass_widgets.dart';
import 'package:krishi_kranti/core/utils/sample_data_seeder.dart'; // CsvDataSeeder

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging &&
        _tabController.index != _currentTabIndex) {
      setState(() => _currentTabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  // ── Manual assign — admin picks a specific doctor ────────────────────────────

  Future<void> _showManualAssignDialog(String apptId, String farmerName) async {
    try {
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

      // Fetch all active appointments in ONE query instead of N queries
      final Map<String, int> loadMap = {};
      final activeAppts = await FirebaseFirestore.instance
          .collection('appointments')
          .get();
      for (final appt in activeAppts.docs) {
        final status = (appt.data()['status'] ?? '').toString();
        if (status != 'pending' &&
            status != 'approved' &&
            status != 'in_progress') {
          continue;
        }
        final did = appt.data()['doctorId'] as String?;
        if (did != null) loadMap[did] = (loadMap[did] ?? 0) + 1;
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
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: doctorsSnap.docs.map((doc) {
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
                            color: activeCount > 3
                                ? Colors.orange
                                : Colors.green,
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
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load doctors: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Import CSV data ──────────────────────────────────────────────────────────

  Future<void> _importCsv(String collection) async {
    final label = collection == 'products' ? 'Products' : 'Ads';
    final hint = collection == 'products'
        ? 'name, category, price, unit, description, available'
        : 'title, description, link, targetAudience, active';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Import $label CSV'),
        content: Text(
          'Pick a CSV file to import into "$collection" collection.\n\n'
          'Expected columns:\n$hint\n\n'
          'First row must be column headers.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pick File'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Picking file...')));
      }

      final count = await CsvDataSeeder.pickAndSeed(collection);

      if (!mounted) return;
      if (count == -1) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Import cancelled.')));
      } else if (count == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No rows found in the CSV file.'),
            backgroundColor: Colors.orange,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$count $label imported successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

      // Single query instead of N queries per doctor
      final activeAppts = await FirebaseFirestore.instance
          .collection('appointments')
          .get();
      final Map<String, int> loadMap = {};
      for (final appt in activeAppts.docs) {
        final status = (appt.data()['status'] ?? '').toString();
        if (status != 'pending' &&
            status != 'approved' &&
            status != 'in_progress') {
          continue;
        }
        final did = appt.data()['doctorId'] as String?;
        if (did != null) loadMap[did] = (loadMap[did] ?? 0) + 1;
      }

      String bestDoctorId = '';
      String bestDoctorName = '';
      int minLoad = 999999;

      for (final doc in doctorsSnap.docs) {
        final load = loadMap[doc.id] ?? 0;
        if (load < minLoad) {
          minLoad = load;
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
        content: Text(
          'Reject "$name"?\n\nTheir account will be deleted. They can re-register after seeing the rejection notice.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reject & Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      // Mark as rejected first so the user sees the rejection screen
      // before we clean up, then delete after notification is sent.
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'status': 'rejected',
        'isApproved': false,
      });

      await OneSignalService.instance.sendToUser(
        uid: uid,
        title: '❌ Application Not Approved',
        body:
            'Your doctor application was not approved. You can re-register with updated details.',
        data: {'type': 'account_rejected'},
      );

      // Delete the Firestore document to free quota and allow re-registration
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"$name" rejected and entry deleted'),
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

  // ── Delete Doctor ────────────────────────────────────────────────────────────

  Future<void> _deleteDoctor(String uid, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Doctor'),
        content: Text('Permanently delete Dr. $name? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dr. $name deleted'),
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

  // ── Admin Powers ────────────────────────────────────────────────────────────

  Future<void> _dropAppointment(String apptId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Drop Appointment'),
        content: const Text(
          'Are you sure you want to permanently delete this appointment?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Drop'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Appointment dropped'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _createDoctorAccount() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final nmcCtrl = TextEditingController();

    final formKey = GlobalKey<FormState>();
    bool isSaving = false;
    List<String> selectedCategories = [];
    List<String> selectedSubSpecs = [];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          // Build available sub-specs based on selected categories
          final availableSubSpecs = getSubSpecsForCategories(
            selectedCategories,
          );
          // Remove any selected sub-specs that no longer belong to selected categories
          selectedSubSpecs.removeWhere(
            (s) => !availableSubSpecs.any((a) => a.id == s),
          );

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Create Direct Doctor Account',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Creates an active, instant account without kicking you out.',
                      style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 24),

                    TextFormField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Full Name *',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v!.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address *',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v!.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Temporary Password *',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v!.length < 6 ? 'Min 6 characters' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone *',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v!.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: addressCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Address',
                        prefixIcon: Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nmcCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'NVC Number *',
                        prefixIcon: Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v!.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 20),

                    // ── Category Selection ──
                    const Text(
                      'Categories',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: kDoctorCategories.map((cat) {
                        final selected = selectedCategories.contains(cat.id);
                        return FilterChip(
                          label: Text(cat.label),
                          avatar: Text(
                            cat.emoji,
                            style: const TextStyle(fontSize: 14),
                          ),
                          selected: selected,
                          selectedColor: cat.gradient[0],
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : AppTheme.textDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          checkmarkColor: Colors.white,
                          onSelected: (val) {
                            setModalState(() {
                              if (val) {
                                selectedCategories.add(cat.id);
                              } else {
                                selectedCategories.remove(cat.id);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),

                    if (availableSubSpecs.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Sub-Specializations',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: availableSubSpecs.map((sub) {
                          final selected = selectedSubSpecs.contains(sub.id);
                          return FilterChip(
                            label: Text(sub.label),
                            selected: selected,
                            selectedColor: AppTheme.primary,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textDark,
                              fontSize: 12,
                            ),
                            checkmarkColor: Colors.white,
                            onSelected: (val) {
                              setModalState(() {
                                if (val) {
                                  selectedSubSpecs.add(sub.id);
                                } else {
                                  selectedSubSpecs.remove(sub.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: 32),

                    SizedBox(
                      height: 52,
                      child: isSaving
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() => isSaving = true);
                                try {
                                  final secondaryApp = await Firebase.initializeApp(
                                    name:
                                        'SecondaryApp_${DateTime.now().millisecondsSinceEpoch}',
                                    options: Firebase.app().options,
                                  );

                                  final auth = FirebaseAuth.instanceFor(
                                    app: secondaryApp,
                                  );
                                  final newCred = await auth
                                      .createUserWithEmailAndPassword(
                                        email: emailCtrl.text.trim(),
                                        password: passCtrl.text.trim(),
                                      );

                                  final newUid = newCred.user!.uid;
                                  await secondaryApp.delete();

                                  await FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(newUid)
                                      .set({
                                        'uid': newUid,
                                        'name': nameCtrl.text.trim(),
                                        'email': emailCtrl.text
                                            .trim()
                                            .toLowerCase(),
                                        'phone': phoneCtrl.text.trim(),
                                        'address': addressCtrl.text.trim(),
                                        'nvcNumber': nmcCtrl.text.trim(),
                                        'nmcNumber': nmcCtrl.text.trim(),
                                        'role': 'doctor',
                                        'isApproved': true,
                                        'isBanned': false,
                                        'categories': selectedCategories,
                                        'subSpecializations': selectedSubSpecs,
                                        'createdAt':
                                            FieldValue.serverTimestamp(),
                                      });

                                  if (mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Doctor Account successfully created!',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setModalState(() => isSaving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Failed: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
                              child: const Text(
                                'Create & Activate',
                                style: TextStyle(fontSize: 16),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _sendBroadcast() async {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Send Broadcast Notification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: msgCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Message',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Broadcast'),
          ),
        ],
      ),
    );

    if (confirm == true &&
        titleCtrl.text.isNotEmpty &&
        msgCtrl.text.isNotEmpty) {
      try {
        await OneSignalService.instance.sendToAll(
          title: titleCtrl.text.trim(),
          body: msgCtrl.text.trim(),
          data: {'type': 'broadcast'},
        );
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Broadcast sent to all users!'),
              backgroundColor: Colors.green,
            ),
          );
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _manageForceUpdateSettings() async {
    bool isLoading = true;
    bool isSaving = false;
    bool enabled = false;

    final androidMinBuildCtrl = TextEditingController();
    final iosMinBuildCtrl = TextEditingController();
    final androidStoreUrlCtrl = TextEditingController();
    final iosStoreUrlCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final messageCtrl = TextEditingController();

    try {
      final snap = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('force_update')
          .get(const GetOptions(source: Source.serverAndCache));

      final data = snap.data() ?? <String, dynamic>{};
      enabled = data['enabled'] == true;
      androidMinBuildCtrl.text =
          ((data['androidMinBuild'] as num?)?.toInt() ?? 0).toString();
      iosMinBuildCtrl.text = ((data['iosMinBuild'] as num?)?.toInt() ?? 0)
          .toString();
      androidStoreUrlCtrl.text = (data['androidStoreUrl'] ?? '').toString();
      iosStoreUrlCtrl.text = (data['iosStoreUrl'] ?? '').toString();
      titleCtrl.text = (data['title'] ?? 'Update Available').toString();
      messageCtrl.text =
          (data['message'] ??
                  'A newer version is available. Please update when convenient.')
              .toString();
    } catch (_) {
      // Keep defaults if config fetch fails.
      androidMinBuildCtrl.text = '0';
      iosMinBuildCtrl.text = '0';
      titleCtrl.text = 'Update Available';
      messageCtrl.text =
          'A newer version is available. Please update when convenient.';
    } finally {
      isLoading = false;
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: const Text('Update Popup Settings'),
              content: SizedBox(
                width: 460,
                child: isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              value: enabled,
                              onChanged: (v) =>
                                  setModalState(() => enabled = v),
                              title: const Text('Enable Update Popup'),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: androidMinBuildCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Android Min Build Number',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: iosMinBuildCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'iOS Min Build Number',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: androidStoreUrlCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Android Store URL',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: iosStoreUrlCtrl,
                              decoration: const InputDecoration(
                                labelText: 'iOS Store URL',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: titleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Popup Title',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: messageCtrl,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Popup Message',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
                ElevatedButton.icon(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final androidMin =
                              int.tryParse(androidMinBuildCtrl.text.trim()) ??
                              0;
                          final iosMin =
                              int.tryParse(iosMinBuildCtrl.text.trim()) ?? 0;

                          setModalState(() => isSaving = true);
                          try {
                            await FirebaseFirestore.instance
                                .collection('app_config')
                                .doc('force_update')
                                .set({
                                  'enabled': enabled,
                                  'androidMinBuild': androidMin,
                                  'iosMinBuild': iosMin,
                                  'androidStoreUrl': androidStoreUrlCtrl.text
                                      .trim(),
                                  'iosStoreUrl': iosStoreUrlCtrl.text.trim(),
                                  'title': titleCtrl.text.trim(),
                                  'message': messageCtrl.text.trim(),
                                  'updatedAt': FieldValue.serverTimestamp(),
                                }, SetOptions(merge: true));

                            if (mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Update popup settings saved successfully.',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            setModalState(() => isSaving = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Failed to save: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                  icon: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── Shared UI helpers ────────────────────────────────────────────────────────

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

            String roleOf(QueryDocumentSnapshot userDoc) {
              final data = userDoc.data() as Map<String, dynamic>? ?? {};
              return (data['role'] ?? '').toString().toLowerCase();
            }

            String farmerTypeOf(QueryDocumentSnapshot userDoc) {
              final data = userDoc.data() as Map<String, dynamic>? ?? {};
              return (data['farmerType'] ?? 'farmer').toString().toLowerCase();
            }

            bool isDoctorApproved(QueryDocumentSnapshot userDoc) {
              final data = userDoc.data() as Map<String, dynamic>? ?? {};
              return data['isApproved'] == true;
            }

            final totalAppts = appts.length;
            final completed = appts
                .where((d) => d['status'] == 'completed')
                .length;
            final pending = appts.where((d) => d['status'] == 'pending').length;
            final inProg = appts
                .where((d) => d['status'] == 'in_progress')
                .length;
            final unassigned = appts.where((d) => d['doctorId'] == null).length;
            bool isConsultingAppt(QueryDocumentSnapshot appt) {
              final data = appt.data() as Map<String, dynamic>? ?? {};
              final rawType = (data['serviceType'] ?? '')
                  .toString()
                  .toLowerCase();
              final rawFee = data['serviceFee'];
              final fee = rawFee is int
                  ? rawFee
                  : int.tryParse(rawFee?.toString() ?? '0') ?? 0;
              final rawLabel = (data['serviceLabel'] ?? '')
                  .toString()
                  .toLowerCase();
              return rawType == 'consulting' ||
                  fee >= 1000 ||
                  rawLabel.contains('consult');
            }

            final medicalTotal = appts
                .where((d) => !isConsultingAppt(d))
                .length;
            final consultingTotal = appts
                .where((d) => isConsultingAppt(d))
                .length;
            final medicalCompleted = appts
                .where(
                  (d) => !isConsultingAppt(d) && d['status'] == 'completed',
                )
                .length;
            final consultingCompleted = appts
                .where((d) => isConsultingAppt(d) && d['status'] == 'completed')
                .length;
            final medicalLive = medicalTotal - medicalCompleted;
            final consultingLive = consultingTotal - consultingCompleted;
            final totalFarmers = users
                .where(
                  (u) =>
                      roleOf(u) == 'farmer' && farmerTypeOf(u) != 'technician',
                )
                .length;
            final totalTechnicians = users
                .where(
                  (u) =>
                      roleOf(u) == 'farmer' && farmerTypeOf(u) == 'technician',
                )
                .length;
            final totalDoctors = users
                .where((u) => roleOf(u) == 'doctor')
                .length;
            final pendingDoctors = users
                .where((u) => roleOf(u) == 'doctor' && !isDoctorApproved(u))
                .length;

            return AnimatedAmbientBackground(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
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
                    const Text(
                      'Admin Command Center',
                      style: TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Platform Diagnostics & Analytics',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2E7D32).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF2E7D32).withOpacity(0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.medical_services_outlined,
                                size: 13,
                                color: Color(0xFF2E7D32),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Medical $medicalTotal',
                                style: const TextStyle(
                                  color: Color(0xFF2E7D32),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B4F6C).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF0B4F6C).withOpacity(0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.support_agent_outlined,
                                size: 13,
                                color: Color(0xFF0B4F6C),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Consulting $consultingTotal',
                                style: const TextStyle(
                                  color: Color(0xFF0B4F6C),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppTheme.primary.withOpacity(0.25),
                            ),
                          ),
                          child: Text(
                            'Total $totalAppts',
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    GlassDonutChart(
                      completed: completed,
                      inProgress: inProg,
                      pending: pending,
                      unassigned: unassigned,
                    ),

                    const SizedBox(height: 16),
                    ServiceSplitChart(
                      medicalTotal: medicalTotal,
                      medicalCompleted: medicalCompleted,
                      medicalLive: medicalLive,
                      consultingTotal: consultingTotal,
                      consultingCompleted: consultingCompleted,
                      consultingLive: consultingLive,
                    ),

                    if (unassigned > 0) ...[
                      const SizedBox(height: 12),
                      GlowingAlertBanner(
                        message: '$unassigned appointment(s) not yet assigned.',
                        icon: Icons.warning_amber_outlined,
                        color: Colors.redAccent,
                        onTap: () => _tabController.animateTo(2),
                        actionLabel: 'Assign Now',
                      ),
                    ],

                    const SizedBox(height: 24),
                    NeonBarChart(
                      totalFarmers: totalFarmers,
                      totalTechnicians: totalTechnicians,
                      totalDoctors: totalDoctors,
                    ),

                    if (pendingDoctors > 0) ...[
                      const SizedBox(height: 12),
                      GlowingAlertBanner(
                        message: '$pendingDoctors doctor(s) awaiting approval.',
                        icon: Icons.pending_outlined,
                        color: Colors.amberAccent,
                        onTap: () => _tabController.animateTo(1),
                        actionLabel: 'Review',
                      ),
                    ],

                    const SizedBox(height: 24),
                    const Text(
                      'Advanced Actions',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _sendBroadcast,
                        icon: const Icon(Icons.podcasts_outlined),
                        label: const Text('Broadcast'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.deepOrangeAccent,
                          side: const BorderSide(
                            color: Colors.deepOrangeAccent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _manageForceUpdateSettings,
                        icon: const Icon(Icons.system_update_alt_outlined),
                        label: const Text('Update Popup Settings'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blueAccent,
                          side: const BorderSide(color: Colors.blueAccent),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _importCsv('products'),
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: const Text('Import Products CSV'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _importCsv('ads'),
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: const Text('Import Ads CSV'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── Tab: Doctors ─────────────────────────────────────────────────────────────

  Widget _doctorsTab() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: TabBar(
              labelColor: AppTheme.primary,
              unselectedLabelColor: AppTheme.textMuted,
              indicatorColor: AppTheme.primary,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold),
              tabs: const [
                Tab(
                  icon: Icon(Icons.hourglass_empty, size: 18),
                  text: 'Pending',
                ),
                Tab(
                  icon: Icon(Icons.verified_outlined, size: 18),
                  text: 'Registered',
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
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
                          const Icon(
                            Icons.lock_outline,
                            color: Colors.red,
                            size: 56,
                          ),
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
                // Sort pending by createdAt ascending (earliest first)
                final pending =
                    docs.where((d) => d['isApproved'] != true).toList()
                      ..sort((a, b) {
                        final ta = a['createdAt'] as Timestamp?;
                        final tb = b['createdAt'] as Timestamp?;
                        if (ta == null && tb == null) return 0;
                        if (ta == null) return 1;
                        if (tb == null) return -1;
                        return ta.compareTo(tb);
                      });
                final approved = docs
                    .where((d) => d['isApproved'] == true)
                    .toList();

                return TabBarView(
                  children: [
                    // ── Pending Tab ─────────────────────────────────────────
                    _DoctorPendingTab(
                      pending: pending,
                      onApprove: _approveDoctor,
                      onReject: _rejectDoctor,
                      onCreateAccount: _createDoctorAccount,
                    ),
                    // ── Registered Tab ─────────────────────────────────────
                    _DoctorRegisteredTab(
                      approved: approved,
                      onEdit: _editDoctorProfile,
                      onDelete: _deleteDoctor,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Tab: Assign Appointments ─────────────────────────────────────────────────

  Widget _appointmentsTab() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const TabBar(
              labelColor: AppTheme.primary,
              unselectedLabelColor: AppTheme.textMuted,
              indicatorColor: AppTheme.primary,
              indicatorWeight: 3,
              labelStyle: TextStyle(fontWeight: FontWeight.bold),
              tabs: [
                Tab(text: 'Pending Assignments'),
                Tab(text: 'Completed cases'),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('appointments')
                  .orderBy('createdAt', descending: true)
                  .limit(100)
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
                          const Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Error: ${snap.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final docs = snap.data?.docs ?? [];
                final pendingDocs = docs
                    .where((d) => d['status'] != 'completed')
                    .toList();
                final completedDocs = docs
                    .where((d) => d['status'] == 'completed')
                    .toList();

                return TabBarView(
                  children: [
                    // Pending Assignments Tab
                    _buildApptListView(pendingDocs, 'No pending assignments.'),
                    // Completed Cases Tab
                    _buildApptListView(completedDocs, 'No completed cases.'),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApptListView(List<DocumentSnapshot> docs, String emptyMsg) {
    if (docs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            emptyMsg,
            style: const TextStyle(color: AppTheme.textMuted),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: docs.length,
      itemBuilder: (context, index) => _buildApptCard(docs[index]),
    );
  }

  Widget _buildApptCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final status = data['status'] ?? 'pending';
    final isCompleted = status == 'completed';
    final isAssigned = data['doctorId'] != null;

    // Determine service type
    final rawServiceType = (data['serviceType'] ?? '').toString().toLowerCase();
    final rawServiceFee = (data['serviceFee'] ?? 0) is int
        ? (data['serviceFee'] ?? 0) as int
        : int.tryParse(data['serviceFee'].toString()) ?? 0;
    final rawServiceLabel = (data['serviceLabel'] ?? '')
        .toString()
        .toLowerCase();
    final isConsulting =
        rawServiceType == 'consulting' ||
        rawServiceFee >= 1000 ||
        rawServiceLabel.contains('consult');
    final serviceLabel = isConsulting ? 'Consulting' : 'Medical';
    final serviceColor = isConsulting
        ? const Color(0xFF0B4F6C)
        : const Color(0xFF2E7D32);
    final serviceIcon = isConsulting
        ? Icons.support_agent_outlined
        : Icons.medical_services_outlined;

    DateTime? preferred;
    try {
      preferred = (data['preferredDate'] as dynamic)?.toDate();
    } catch (_) {}
    final dateStr = preferred != null
        ? '${preferred.day}/${preferred.month}/${preferred.year}'
        : '—';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusBadge(status),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: serviceColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: serviceColor.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(serviceIcon, size: 12, color: serviceColor),
                          const SizedBox(width: 4),
                          Text(
                            serviceLabel,
                            style: TextStyle(
                              color: serviceColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
                if ((data['farmerPhone'] ?? '').toString().isNotEmpty) ...[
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
            if (isAssigned) ...[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? Colors.green.shade50
                      : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      isCompleted
                          ? Icons.check_circle_outline
                          : Icons.medical_services_outlined,
                      size: 16,
                      color: isCompleted
                          ? Colors.green.shade700
                          : Colors.blue.shade700,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Assigned to: Dr. ${data['doctorName'] ?? ''}',
                      style: TextStyle(
                        fontSize: 13,
                        color: isCompleted
                            ? Colors.green.shade900
                            : Colors.blue.shade900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                if (!isCompleted && !isAssigned) ...[
                  // Unassigned case actions
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showManualAssignDialog(
                        doc.id,
                        data['farmerName'] ?? '',
                      ),
                      icon: const Icon(Icons.person_search_outlined, size: 16),
                      label: const Text(
                        'Manual Assign',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _autoAssign(doc.id, data['farmerName'] ?? ''),
                      icon: const Icon(Icons.auto_fix_high_outlined, size: 16),
                      label: const Text(
                        'Auto Assign',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
                if (!isCompleted && isAssigned) ...[
                  // Assigned pending case actions
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showManualAssignDialog(
                        doc.id,
                        data['farmerName'] ?? '',
                      ),
                      icon: const Icon(Icons.swap_horiz, size: 16),
                      label: const Text(
                        'Reassign',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
                if (isCompleted || isAssigned) ...[
                  if (!isCompleted && isAssigned) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _dropAppointment(doc.id),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Drop',
                        style: TextStyle(fontSize: 12, color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ] else if (!isCompleted && !isAssigned) ...[
                  // Drop button for unassigned cases as well (since drop is required for both pending/completed)
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _dropAppointment(doc.id),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Drop',
                        style: TextStyle(fontSize: 12, color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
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
          IconButton(
            icon: const Icon(Icons.logout_outlined),
            tooltip: 'Logout',
            onPressed: () async => await AuthService().logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.bar_chart_outlined), text: 'Overview'),
            Tab(icon: Icon(Icons.medical_services_outlined), text: 'Doctors'),
            Tab(icon: Icon(Icons.calendar_month_outlined), text: 'Assign'),
            Tab(icon: Icon(Icons.storefront_outlined), text: 'Products'),
            Tab(icon: Icon(Icons.campaign_outlined), text: 'Ads'),
            Tab(icon: Icon(Icons.newspaper_outlined), text: 'News'),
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
          _newsTab(),
        ],
      ),
      floatingActionButton: _buildFab(),
    );
  }

  Widget _productsTab() => const AdminProductsTab();
  Widget _adsTab() => const AdminAdsTab();
  Widget _newsTab() => const AdminNewsTab();

  Widget? _buildFab() {
    if (_currentTabIndex == 3) {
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
    if (_currentTabIndex == 4) {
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
    if (_currentTabIndex == 5) {
      return FloatingActionButton.extended(
        onPressed: () => AdminNewsTab.showCreateForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Post'),
        backgroundColor: AppTheme.primary,
      );
    }
    return null;
  }

  Future<void> _editDoctorProfile(String uid, Map<String, dynamic> data) async {
    final nameCtrl = TextEditingController(text: data['name'] ?? '');
    final expertiseCtrl = TextEditingController(text: data['expertise'] ?? '');
    final experienceCtrl = TextEditingController(
      text: data['experience'] ?? '',
    );
    final nmcCtrl = TextEditingController(
      text: (data['nvcNumber'] ?? data['nmcNumber'] ?? '').toString(),
    );
    File? selectedImage;
    String? currentPhotoBase64 = data['photoBase64'];
    bool isSaving = false;

    List<String> selectedCategories = List<String>.from(
      data['categories'] ?? [],
    );
    List<String> selectedSubSpecs = List<String>.from(
      data['subSpecializations'] ?? [],
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (stCtx, setModalState) {
            final availableSubSpecs = getSubSpecsForCategories(
              selectedCategories,
            );
            selectedSubSpecs.removeWhere(
              (s) => !availableSubSpecs.any((a) => a.id == s),
            );

            Future<void> pickImage() async {
              final picker = ImagePicker();
              final picked = await picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 50,
                maxWidth: 800,
                maxHeight: 800,
              );
              if (picked != null) {
                setModalState(() {
                  selectedImage = File(picked.path);
                  currentPhotoBase64 = null;
                });
              }
            }

            Future<void> saveProfile() async {
              final nav = Navigator.of(ctx);
              final name = nameCtrl.text.trim();
              final expertise = expertiseCtrl.text.trim();
              final exp = experienceCtrl.text.trim();
              final nmc = nmcCtrl.text.trim();

              if (name.isEmpty ||
                  expertise.isEmpty ||
                  exp.isEmpty ||
                  nmc.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('All fields are compulsory')),
                );
                return;
              }

              if (selectedImage == null && currentPhotoBase64 == null) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Photo is compulsory')),
                );
                return;
              }

              setModalState(() => isSaving = true);

              try {
                String? newPhotoBase64 = currentPhotoBase64;
                if (selectedImage != null) {
                  final bytes = await selectedImage!.readAsBytes();
                  newPhotoBase64 = base64Encode(bytes);
                }

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .update({
                      'name': name,
                      'expertise': expertise,
                      'experience': exp,
                      'nvcNumber': nmc,
                      'nmcNumber': nmc,
                      'photoBase64': newPhotoBase64,
                      'categories': selectedCategories,
                      'subSpecializations': selectedSubSpecs,
                    });
                nav.pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Profile updated successfully'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                setModalState(() => isSaving = false);
                ScaffoldMessenger.of(
                  ctx,
                ).showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            }

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Edit Doctor Profile',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: pickImage,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: selectedImage != null
                          ? FileImage(selectedImage!) as ImageProvider
                          : (currentPhotoBase64 != null
                                ? MemoryImage(base64Decode(currentPhotoBase64!))
                                : null),
                      child:
                          (selectedImage == null && currentPhotoBase64 == null)
                          ? const Icon(Icons.add_a_photo, color: Colors.grey)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tap to change photo',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Name *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: expertiseCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Expertise (e.g. Livestock Vet) *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: experienceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Experience (e.g. 5 Years) *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nmcCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'NVC Number *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── Category Selection ──
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Categories',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: kDoctorCategories.map((cat) {
                      final selected = selectedCategories.contains(cat.id);
                      return FilterChip(
                        label: Text(cat.label),
                        avatar: Text(
                          cat.emoji,
                          style: const TextStyle(fontSize: 14),
                        ),
                        selected: selected,
                        selectedColor: cat.gradient[0],
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppTheme.textDark,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        checkmarkColor: Colors.white,
                        onSelected: (val) {
                          setModalState(() {
                            if (val) {
                              selectedCategories.add(cat.id);
                            } else {
                              selectedCategories.remove(cat.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),

                  if (availableSubSpecs.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Sub-Specializations',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: availableSubSpecs.map((sub) {
                        final selected = selectedSubSpecs.contains(sub.id);
                        return FilterChip(
                          label: Text(sub.label),
                          selected: selected,
                          selectedColor: AppTheme.primary,
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : AppTheme.textDark,
                            fontSize: 12,
                          ),
                          checkmarkColor: Colors.white,
                          onSelected: (val) {
                            setModalState(() {
                              if (val) {
                                selectedSubSpecs.add(sub.id);
                              } else {
                                selectedSubSpecs.remove(sub.id);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: isSaving ? null : saveProfile,
                      child: isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Save Profile'),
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
}

// ── Doctor Pending Tab (paginated) ───────────────────────────────────────────

class _DoctorPendingTab extends StatefulWidget {
  final List<QueryDocumentSnapshot> pending;
  final Future<void> Function(String id, String name) onApprove;
  final Future<void> Function(String id, String name) onReject;
  final VoidCallback onCreateAccount;

  const _DoctorPendingTab({
    required this.pending,
    required this.onApprove,
    required this.onReject,
    required this.onCreateAccount,
  });

  @override
  State<_DoctorPendingTab> createState() => _DoctorPendingTabState();
}

class _DoctorPendingTabState extends State<_DoctorPendingTab> {
  int _page = 0;
  static const int _pageSize = 10;

  @override
  Widget build(BuildContext context) {
    final total = widget.pending.length;
    final totalPages = (total / _pageSize).ceil().clamp(1, 999);
    final pageItems = widget.pending
        .skip(_page * _pageSize)
        .take(_pageSize)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Create account button
        OutlinedButton.icon(
          onPressed: widget.onCreateAccount,
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('Create Doctor Account'),
        ),
        const SizedBox(height: 12),
        Text(
          'Pending Approval ($total)',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: AppTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        if (pageItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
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
        ...pageItems.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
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
                          (data['name'] ?? 'D').substring(0, 1).toUpperCase(),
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
                            if ((data['phone'] ?? '').toString().isNotEmpty)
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
                          border: Border.all(color: Colors.amber.shade300),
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
                              widget.onReject(doc.id, data['name'] ?? ''),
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
                              widget.onApprove(doc.id, data['name'] ?? ''),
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
        // Pagination controls
        if (total > _pageSize)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: _page > 0 ? () => setState(() => _page--) : null,
                icon: const Icon(Icons.chevron_left),
                label: const Text('Prev'),
              ),
              Text(
                'Page ${_page + 1} of $totalPages',
                style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
              TextButton.icon(
                onPressed: (_page + 1) < totalPages
                    ? () => setState(() => _page++)
                    : null,
                icon: const Icon(Icons.chevron_right),
                label: const Text('Next'),
              ),
            ],
          ),
      ],
    );
  }
}

// ── Doctor Registered Tab ─────────────────────────────────────────────────────

class _DoctorRegisteredTab extends StatelessWidget {
  final List<QueryDocumentSnapshot> approved;
  final Future<void> Function(String id, Map<String, dynamic> data) onEdit;
  final Future<void> Function(String id, String name) onDelete;

  const _DoctorRegisteredTab({
    required this.approved,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (approved.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No approved doctors yet.',
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: approved.length,
      itemBuilder: (context, index) {
        final doc = approved[index];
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
            final done = appts.where((d) => d['status'] == 'completed').length;
            final cats = List<String>.from(data['categories'] ?? []);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.blue.shade50,
                          child: Text(
                            (data['name'] ?? 'D').substring(0, 1).toUpperCase(),
                            style: TextStyle(
                              color: Colors.blue.shade700,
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
                                'Dr. ${data['name'] ?? ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                (data['nvcNumber'] ?? data['nmcNumber'] ?? '')
                                        .toString()
                                        .trim()
                                        .isEmpty
                                    ? 'NVC: Not added'
                                    : 'NVC: ${data['nvcNumber'] ?? data['nmcNumber']}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              Text(
                                '${appts.length} total · $active active · $done done',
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
                      ],
                    ),
                    if (cats.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: cats.map((catId) {
                          final cat = getCategoryById(catId);
                          if (cat == null) return const SizedBox.shrink();
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: cat.gradient[0].withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: cat.gradient[0].withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cat.emoji,
                                  style: const TextStyle(fontSize: 10),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  cat.label,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: cat.gradient[0],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                          onPressed: () => onEdit(doc.id, data),
                          tooltip: 'Edit Profile',
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          onPressed: () => onDelete(doc.id, data['name'] ?? ''),
                          tooltip: 'Delete Doctor',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
