import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../../lib_old/core/theme/app_theme.dart';
import '../book_appointment_screen.dart';

class FarmerDashboardTab extends StatelessWidget {
  const FarmerDashboardTab({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, userSnap) {
        final name = userSnap.hasData && userSnap.data!.exists
            ? (userSnap.data!.data() as Map)['name'] ?? 'Farmer'
            : 'Farmer';

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('appointments')
              .where('farmerId', isEqualTo: uid)
              .snapshots(),
          builder: (context, apptSnap) {
            final docs = apptSnap.data?.docs ?? [];

            final total = docs.length;
            final pending = docs.where((d) => d['status'] == 'pending').length;
            final approved = docs
                .where((d) => d['status'] == 'approved')
                .length;
            final inProgress = docs
                .where((d) => d['status'] == 'in_progress')
                .length;
            final completed = docs
                .where((d) => d['status'] == 'completed')
                .length;

            // Recent appointment
            final recent = docs.isNotEmpty ? docs.last : null;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Greeting banner ───────────────────────────────
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.primaryDark],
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
                                'Hello, $name 👋',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Welcome to Krishi Kranti',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.agriculture,
                          color: Colors.white38,
                          size: 48,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Stats grid ────────────────────────────────────
                  const SectionHeader('Appointment Overview'),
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
                        total,
                        Icons.list_alt,
                        // ── Category Cards (All) ───────────────────────────────
                        const SectionHeader('Categories'),
                        _categoryCardsGrid(),
                        const SizedBox(height: 20),
                        Colors.blueGrey,
                      ),
                      _statCard(
                        'Pending',
                          Widget _categoryCardsGrid() {
                            // Import kDoctorCategories from core/doctor_categories.dart
                            // ignore: unnecessary_import
                            import 'package:krishi_kranti/lib/core/doctor_categories.dart' as core;

                            final categories = core.kDoctorCategories;
                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.3,
                              ),
                              itemCount: categories.length,
                              itemBuilder: (context, idx) {
                                final cat = categories[idx];
                                return Card(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  elevation: 2,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: cat.gradient,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Text(cat.emoji, style: const TextStyle(fontSize: 32)),
                                        const SizedBox(height: 8),
                                        Text(
                                          cat.label,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: Colors.white,
                                          ),
                                        ),
                                        if (cat.labelNp.isNotEmpty)
                                          Text(
                                            cat.labelNp,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.white70,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          }
                        pending,
                        Icons.hourglass_top,
                        AppTheme.statusPending,
                      ),
                      _statCard(
                        'Approved',
                        approved,
                        Icons.verified_outlined,
                        AppTheme.statusApproved,
                      ),
                      _statCard(
                        'Completed',
                        completed,
                        Icons.check_circle_outline,
                        AppTheme.statusCompleted,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ── Quick action ──────────────────────────────────
                  if (pending == 0 && inProgress == 0 && approved == 0) ...[
                    const SectionHeader('Quick Action'),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BookAppointmentScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Book a Vet Appointment'),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // ── Recent appointment ────────────────────────────
                  if (recent != null) ...[
                    const SectionHeader('Recent Appointment'),
                    _recentCard(recent),
                  ],
                ],
              ),
            );
          },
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
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _recentCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined, color: AppTheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['problem'] ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Doctor: ${data['doctorName'] ?? 'Not yet assigned'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            StatusBadge(data['status'] ?? 'pending'),
          ],
        ),
      ),
    );
  }
}
