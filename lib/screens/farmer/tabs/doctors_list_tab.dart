import 'package:flutter/material.dart';
import 'package:krishi_kranti/core/widgets/cached_base64_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/core/doctor_categories.dart';
import 'package:krishi_kranti/widgets/empty_state.dart';
import '../book_appointment_screen.dart';

class _DoctorsCache {
  static List<QueryDocumentSnapshot>? allDoctors;
  static bool isLoading = false;
  static bool hasError = false;
  static final List<VoidCallback> _listeners = [];

  static void addListener(VoidCallback cb) => _listeners.add(cb);
  static void removeListener(VoidCallback cb) => _listeners.remove(cb);
  static void _notify() {
    for (var cb in _listeners) {
      cb();
    }
  }

  static Future<void> fetch({bool force = false}) async {
    if (isLoading) return;
    if (allDoctors != null && !force) return;

    isLoading = true;
    hasError = false;
    _notify();

    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .where('isApproved', isEqualTo: true)
          .get(GetOptions(source: force ? Source.server : Source.serverAndCache));
      allDoctors = snap.docs;
    } catch (_) {
      hasError = true;
    } finally {
      isLoading = false;
      _notify();
    }
  }
}

class DoctorsListTab extends StatefulWidget {
  const DoctorsListTab({super.key});

  @override
  State<DoctorsListTab> createState() => _DoctorsListTabState();
}

class _DoctorsListTabState extends State<DoctorsListTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    // +1 for "All" tab
    _tabController = TabController(
      length: kDoctorCategories.length + 1,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctors Directory'),
        backgroundColor: AppTheme.primary,
        automaticallyImplyLeading: false,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
          tabAlignment: TabAlignment.start,
          tabs: [
            const Tab(text: 'All'),
            ...kDoctorCategories.map(
              (cat) => Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(cat.emoji, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Text(cat.label),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => _DoctorsCache.fetch(force: true),
            tooltip: 'Reload Doctors',
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // "All" tab
          _DoctorsList(categoryFilter: null),
          // Category tabs
          ...kDoctorCategories.map(
            (cat) => _DoctorsList(categoryFilter: cat.id),
          ),
        ],
      ),
    );
  }
}

class _DoctorsList extends StatefulWidget {
  final String? categoryFilter;

  const _DoctorsList({this.categoryFilter});

  @override
  State<_DoctorsList> createState() => _DoctorsListState();
}

class _DoctorsListState extends State<_DoctorsList> {
  @override
  void initState() {
    super.initState();
    _DoctorsCache.addListener(_onCacheUpdated);
    _DoctorsCache.fetch();
  }

  @override
  void dispose() {
    _DoctorsCache.removeListener(_onCacheUpdated);
    super.dispose();
  }

  void _onCacheUpdated() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_DoctorsCache.isLoading && _DoctorsCache.allDoctors == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_DoctorsCache.hasError && _DoctorsCache.allDoctors == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Error loading doctors',
              style: TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => _DoctorsCache.fetch(force: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    var doctors = _DoctorsCache.allDoctors ?? [];
    if (widget.categoryFilter != null) {
      doctors = doctors.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final cats = List<String>.from(data['categories'] ?? []);
        return cats.contains(widget.categoryFilter);
      }).toList();
    }

    if (doctors.isEmpty) {
      return EmptyStateWidget(
        title: 'No Doctors Found',
        subtitle: 'There are no verified doctors in this category.',
        icon: Icons.search_off,
        action: TextButton.icon(
          onPressed: () => _DoctorsCache.fetch(force: true),
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      );
    }

    // Sort: online first
    final sorted = List<QueryDocumentSnapshot>.from(doctors)
      ..sort((a, b) {
        final aOnline = (a.data() as Map<String, dynamic>)['isOnline'] == true;
        final bOnline = (b.data() as Map<String, dynamic>)['isOnline'] == true;
        if (aOnline && !bOnline) return -1;
        if (!aOnline && bOnline) return 1;
        return 0;
      });

    return RefreshIndicator(
      onRefresh: () => _DoctorsCache.fetch(force: true),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: sorted.length,
        itemBuilder: (context, index) {
          final doc = sorted[index];
          final data = doc.data() as Map<String, dynamic>;
          return _DoctorListCard(docId: doc.id, data: data);
        },
      ),
    );
  }
}

class _DoctorListCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _DoctorListCard({required this.docId, required this.data});

  void _openDoctorPreview(BuildContext context) {
    final name = (data['name'] ?? 'Doctor').toString();
    final expertise = (data['expertise'] ?? 'General Veterinary').toString();
    final experience = (data['experience'] ?? '').toString();
    final address = (data['address'] ?? '').toString();
    final isOnline = data['isOnline'] == true;
    final categories = List<String>.from(data['categories'] ?? []);
    final subSpecs = List<String>.from(data['subSpecializations'] ?? []);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Dr. $name',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isOnline
                              ? Colors.green.withValues(alpha: 0.16)
                              : AppTheme.cardAlt,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            color: isOnline
                                ? Colors.green.shade700
                                : AppTheme.textMuted,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Review the doctor details before continuing with the appointment.',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  _doctorInfoTile(
                    icon: Icons.medical_services_outlined,
                    title: 'Expertise',
                    value: expertise.isEmpty ? 'General Veterinary' : expertise,
                  ),
                  _doctorInfoTile(
                    icon: Icons.work_history_outlined,
                    title: 'Experience',
                    value: experience.isEmpty ? 'Not provided' : experience,
                  ),
                  if (address.isNotEmpty)
                    _doctorInfoTile(
                      icon: Icons.location_on_outlined,
                      title: 'Location',
                      value: address,
                    ),
                  if (categories.isNotEmpty || subSpecs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Specializations',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...categories.map((catId) {
                          final cat = getCategoryById(catId);
                          if (cat == null) return const SizedBox.shrink();
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: cat.gradient[0].withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: cat.gradient[0].withOpacity(0.2),
                              ),
                            ),
                            child: Text(
                              '${cat.emoji} ${cat.label}',
                              style: TextStyle(
                                fontSize: 12,
                                color: cat.gradient[0],
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        }),
                        ...subSpecs.map(
                          (spec) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.card,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              spec[0].toUpperCase() + spec.substring(1),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BookAppointmentScreen(
                            doctorId: docId,
                            doctorName: name,
                            fixedServiceType: 'medical',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.medical_services_outlined, size: 16),
                    label: const Text('Book Medical Appointment'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: AppTheme.onPrimary,
                      minimumSize: const Size(double.infinity, 48),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _doctorInfoTile({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Doctor';
    final expertise = data['expertise'] ?? 'General Veterinary';
    final experience = data['experience'] ?? '';
    final photoBase64 = data['photoBase64'] as String?;
    final isOnline = data['isOnline'] == true;
    final categories = List<String>.from(data['categories'] ?? []);
    final subSpecs = List<String>.from(data['subSpecializations'] ?? []);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo and Online Status
                Stack(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.card,
                        border: Border.all(
                          color: Colors.grey.shade300,
                          width: 2,
                        ),
                        image: photoBase64 != null
                            ? DecorationImage(
                                image: CachedBase64ImageProvider(photoBase64),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: photoBase64 == null
                          ? Icon(
                              Icons.person,
                              size: 28,
                              color: Colors.grey.shade400,
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 2,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isOnline ? Colors.green : Colors.grey.shade400,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dr. $name',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.medical_services_outlined,
                            size: 13,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              expertise.isEmpty
                                  ? 'General Veterinary'
                                  : expertise,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textDark,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (experience.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.work_history_outlined,
                              size: 13,
                              color: Colors.orange,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '$experience experience',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Online badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isOnline
                        ? Colors.green.withValues(alpha: 0.16)
                        : AppTheme.cardAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isOnline ? 'Online' : 'Offline',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isOnline
                          ? Colors.green.shade700
                          : AppTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),

            // Category + sub-spec chips
            if (categories.isNotEmpty) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ...categories.map((catId) {
                      final cat = getCategoryById(catId);
                      if (cat == null) return const SizedBox.shrink();
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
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
                    }),
                    ...subSpecs.map((s) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.card,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          s[0].toUpperCase() + s.substring(1),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: ElevatedButton.icon(
                onPressed: () => _openDoctorPreview(context),
                icon: const Icon(Icons.calendar_month_outlined, size: 16),
                label: const Text(
                  'Book Appointment',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: AppTheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
