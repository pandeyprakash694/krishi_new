import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/screens/admin/admin_products_tab.dart';
import 'package:krishi_kranti/screens/admin/admin_news_tab.dart';
import 'package:krishi_kranti/screens/admin/admin_ads_tab.dart';
import 'package:krishi_kranti/widgets/logout_button.dart';
import 'package:krishi_kranti/widgets/firestore_load_state.dart';

class AdminHomeScreenV2 extends StatefulWidget {
  const AdminHomeScreenV2({super.key});

  @override
  State<AdminHomeScreenV2> createState() => _AdminHomeScreenV2State();
}

class _AdminHomeScreenV2State extends State<AdminHomeScreenV2> {
  int _currentIndex = 0;
  int _contentTab = 0;

  static const _titles = ['Dashboard', 'Users', 'Content', 'Settings'];

  void _openProducts() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Products'), actions: const [LogoutButton()]),
          body: const _ProductsTabWrapper(),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const ProductFormSheet(),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Add Product'),
            backgroundColor: AppTheme.primary,
            foregroundColor: AppTheme.onPrimary,
          ),
        ),
      ),
    );
  }

  void _addContent() {
    if (_contentTab == 0) {
      AdminNewsTab.showCreateForm(context);
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const AdFormSheet(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_currentIndex]),
        centerTitle: true,
        elevation: 0,
        actions: const [LogoutButton()],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _AdminDashboard(
            onGoTo: (i) => setState(() => _currentIndex = i),
            onAddNews: () {
              setState(() {
                _currentIndex = 2;
                _contentTab = 0;
              });
              AdminNewsTab.showCreateForm(context);
            },
            onOpenProducts: _openProducts,
          ),
          const AdminUsers(),
          _AdminContent(
            tab: _contentTab,
            onTab: (i) => setState(() => _contentTab = i),
          ),
          const AdminSettings(),
        ],
      ),
      floatingActionButton: _currentIndex == 2
          ? FloatingActionButton.extended(
              onPressed: _addContent,
              icon: const Icon(Icons.add),
              label: Text(_contentTab == 0 ? 'New Post' : 'New Ad'),
              backgroundColor: AppTheme.primary,
              foregroundColor: AppTheme.onPrimary,
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Users',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'Content',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

/// Content hub: News posts (Facebook / YouTube / TikTok links) and Ads.
class _AdminContent extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  const _AdminContent({required this.tab, required this.onTab});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.newspaper_rounded),
                label: Text('News & Videos'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.ads_click),
                label: Text('Ads'),
              ),
            ],
            selected: {tab},
            onSelectionChanged: (s) => onTab(s.first),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: tab,
            children: const [AdminNewsTab(), AdminAdsTab()],
          ),
        ),
      ],
    );
  }
}

class _AdminDashboard extends StatefulWidget {
  final ValueChanged<int> onGoTo;
  final VoidCallback onAddNews;
  final VoidCallback onOpenProducts;
  const _AdminDashboard({
    required this.onGoTo,
    required this.onAddNews,
    required this.onOpenProducts,
  });

  @override
  State<_AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<_AdminDashboard> {
  late Future<List<Map<String, int>>> _future = _load(false);

  Future<List<Map<String, int>>> _load(bool force) => Future.wait([
    AdminCounts.userCounts(force: force),
  ]);

  Future<void> _refresh() async {
    final f = _load(true);
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          FutureBuilder<List<Map<String, int>>>(
            future: _future,
            builder: (context, snap) {
              final users = snap.data?[0];
              String v(Map<String, int>? m, String k) =>
                  m == null ? '–' : '${m[k] ?? 0}';
              if (snap.hasError) {
                return FirestoreLoadState(
                  error: snap.error,
                  onRetry: _refresh,
                );
              }
              return GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  _StatTile(
                    label: 'Doctors',
                    value: v(users, 'doctors'),
                    icon: Icons.local_hospital_outlined,
                    color: AppTheme.primary,
                    onTap: () => widget.onGoTo(1),
                  ),
                  _StatTile(
                    label: 'Farmers',
                    value: v(users, 'farmers'),
                    icon: Icons.agriculture_outlined,
                    color: AppTheme.accent,
                    onTap: () => widget.onGoTo(1),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Quick actions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _ActionTile(
            icon: Icons.add_link_rounded,
            title: 'Post Facebook / YouTube link',
            subtitle: 'Paste a link and notify all users',
            onTap: widget.onAddNews,
          ),
          _ActionTile(
            icon: Icons.inventory_2_outlined,
            title: 'Products',
            subtitle: 'Add or edit marketplace items',
            onTap: widget.onOpenProducts,
          ),
          _ActionTile(
            icon: Icons.campaign_outlined,
            title: 'Ads & news',
            subtitle: 'Manage promotions and posts',
            onTap: () => widget.onGoTo(2),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: CircleAvatar(
            backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
            child: Icon(icon, color: AppTheme.primary),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          trailing: const Icon(Icons.chevron_right, color: AppTheme.textMuted),
          onTap: onTap,
        ),
      ),
    );
  }
}
/// Products tab — loads nothing until the admin taps "Load Products".
/// A one-time get() (not a stream) keeps it from burning reads on every device.
class _ProductsTabWrapper extends StatefulWidget {
  const _ProductsTabWrapper();

  @override
  State<_ProductsTabWrapper> createState() => _ProductsTabWrapperState();
}

class _ProductsTabWrapperState extends State<_ProductsTabWrapper> {
  List<QueryDocumentSnapshot>? _products;
  int? _totalCount;
  bool _isLoading = false;
  String? _error;

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final snap = await FirebaseFirestore.instance
          .collection('products')
          .limit(100)
          .get();
      if (mounted) {
        setState(() {
          _products = snap.docs;
          _totalCount = snap.docs.length;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _deleteProduct(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product'),
        content: const Text('Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('products').doc(id).delete();
    _loadProducts();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Products (${_totalCount ?? '…'})',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _loadProducts,
                icon: Icon(
                  _products == null ? Icons.download_outlined : Icons.refresh,
                ),
                label: Text(_products == null ? 'Load Products' : 'Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Product list loads only on demand to save Firestore reads. Use the + button to add.',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Text(
                      'Error: $_error',
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center,
                    ),
                  )
                : _products == null
                ? const Center(
                    child: Text(
                      'Tap "Load Products" to view the catalog.',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  )
                : _products!.isEmpty
                ? const Center(child: Text('No products yet'))
                : ListView.builder(
                    itemCount: _products!.length,
                    itemBuilder: (context, index) {
                      final doc = _products![index];
                      final data = doc.data() as Map<String, dynamic>;
                      return ListTile(
                        title: Text(data['name']?.toString() ?? 'N/A'),
                        subtitle: Text(
                          '${data['category'] ?? 'N/A'} • ₹${data['price']} / ${data['unit'] ?? ''}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                          onPressed: () => _deleteProduct(doc.id),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SHARED COUNTS — single-field queries only (NO composite index required),
// cached in memory for 60s to protect the Firestore quota. Aggregate count()
// queries cost ~1 read per 1000 docs instead of 1 read per doc.
// ═══════════════════════════════════════════════════════════════════════════

class AdminCounts {
  AdminCounts._();

  static Map<String, int>? _userCounts;
  static DateTime? _userFetchedAt;
  static Map<String, int>? _apptCounts;
  static DateTime? _apptFetchedAt;

  static const _ttl = Duration(minutes: 10);

  /// True when the exception is a Firestore quota exhaustion.
  static bool _isQuotaError(Object e) =>
      e.toString().contains('resource-exhausted') ||
      e.toString().contains('RESOURCE_EXHAUSTED');

  static Future<Map<String, int>> userCounts({bool force = false}) async {
    if (!force &&
        _userCounts != null &&
        _userFetchedAt != null &&
        DateTime.now().difference(_userFetchedAt!) < _ttl) {
      return _userCounts!;
    }

    try {
      final col = FirebaseFirestore.instance.collection('users');

      // Single-field queries only — composite queries like
      // role==farmer + farmerType!=technician require a manual index.
      final doctorsSnap = await col
          .where('role', isEqualTo: 'doctor')
          .count()
          .get();
      final farmerRoleSnap = await col
          .where('role', isEqualTo: 'farmer')
          .count()
          .get();
      final techniciansSnap = await col
          .where('farmerType', isEqualTo: 'technician')
          .count()
          .get();

      final doctors = doctorsSnap.count ?? 0;
      final farmerRole = farmerRoleSnap.count ?? 0;
      final technicians = techniciansSnap.count ?? 0;
      final farmers = farmerRole - technicians;

      _userCounts = {
        'farmers': farmers < 0 ? 0 : farmers,
        'technicians': technicians,
        'doctors': doctors,
      };
      _userFetchedAt = DateTime.now();
      return _userCounts!;
    } catch (e) {
      // Quota exhausted → serve last known counts instead of crashing
      if (_isQuotaError(e) && _userCounts != null) {
        return _userCounts!;
      }
      rethrow;
    }
  }

  static Future<Map<String, int>> appointmentCounts({
    bool force = false,
  }) async {
    if (!force &&
        _apptCounts != null &&
        _apptFetchedAt != null &&
        DateTime.now().difference(_apptFetchedAt!) < _ttl) {
      return _apptCounts!;
    }

    try {
      final col = FirebaseFirestore.instance.collection('appointments');

      final totalSnap = await col.count().get();
      final pendingSnap = await col
          .where('status', isEqualTo: 'pending')
          .count()
          .get();
      final approvedSnap = await col
          .where('status', isEqualTo: 'approved')
          .count()
          .get();
      final inProgressSnap = await col
          .where('status', isEqualTo: 'in_progress')
          .count()
          .get();
      final completedSnap = await col
          .where('status', isEqualTo: 'completed')
          .count()
          .get();

      _apptCounts = {
        'total': totalSnap.count ?? 0,
        'pending': pendingSnap.count ?? 0,
        'approved': approvedSnap.count ?? 0,
        'inProgress': inProgressSnap.count ?? 0,
        'completed': completedSnap.count ?? 0,
      };
      _apptFetchedAt = DateTime.now();
      return _apptCounts!;
    } catch (e) {
      // Quota exhausted → serve last known counts instead of crashing
      if (_isQuotaError(e) && _apptCounts != null) {
        return _apptCounts!;
      }
      rethrow;
    }
  }
}


// ═══════════════════════════════════════════════════════════════════════════
// APPOINTMENTS TAB — full details + assign / reassign / drop
// ═══════════════════════════════════════════════════════════════════════════

class AdminAppointments extends StatefulWidget {
  const AdminAppointments({super.key});

  @override
  State<AdminAppointments> createState() => _AdminAppointmentsState();
}

class _AdminAppointmentsState extends State<AdminAppointments> {
  // Active statuses only — completed/cancelled live in the History tab,
  // loaded on demand with a date range (saves reads).
  static const _activeStatuses = ['pending', 'approved', 'in_progress'];
  static const int _limit = 100;
  List<QueryDocumentSnapshot> _appointments = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadActive();
  }

  void _refresh() {
    setState(() {
      _appointments = [];
      _error = null;
    });
    _loadActive();
  }

  Future<void> _loadActive() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // whereIn on a single field — no composite index needed.
      // No orderBy: sorting is done client-side (avoids index requirement).
      final snapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('status', whereIn: _activeStatuses)
          .limit(_limit)
          .get();

      final docs = snapshot.docs.where((d) {
        final data = d.data() as Map<String, dynamic>;
        return data['serviceType']?.toString().toLowerCase() != 'medical';
      }).toList();
      docs.sort((a, b) {
        final ad = (a.data() as Map)['createdAt'];
        final bd = (b.data() as Map)['createdAt'];
        try {
          return (bd as dynamic).toDate().compareTo((ad as dynamic).toDate());
        } catch (_) {
          return 0;
        }
      });

      setState(() {
        _appointments = docs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  // ── Assign / Reassign helpers ─────────────────────────────────────────────

  Future<void> _assignToDoctor({
    required String apptId,
    required String farmerName,
    required String doctorId,
    required String doctorName,
  }) async {
    try {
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

      if (farmerId != null) {
        try {
          await OneSignalService.instance.sendToUser(
            uid: farmerId,
            title: '✅ Doctor Assigned',
            body: 'Dr. $doctorName has been assigned to your case.',
            data: {'type': 'doctor_assigned', 'apptId': apptId},
          );
          await OneSignalService.instance.sendToUser(
            uid: doctorId,
            title: '📋 New Case Assigned',
            body: 'You have a new case from $farmerName.',
            data: {'type': 'case_assigned', 'apptId': apptId},
          );
        } catch (_) {
          // Notification failure should not block assignment
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Assigned "$farmerName" to Dr. $doctorName'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _refresh();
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

  Future<void> _showAssignDialog(
    String apptId,
    String farmerName, {
    String? currentDoctorName,
  }) async {
    try {
      final doctorsSnap = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .where('isApproved', isEqualTo: true)
          .get();

      if (!mounted) return;

      if (doctorsSnap.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No approved doctors available.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Count active cases per doctor using loaded appointments in memory (0 Firestore reads)
      final Map<String, int> loadMap = {};
      for (final doc in doctorsSnap.docs) {
        loadMap[doc.id] = _appointments.where((a) {
          final data = a.data() as Map<String, dynamic>?;
          return data?['doctorId'] == doc.id;
        }).length;
      }

      if (!mounted) return;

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
                Text(
                  currentDoctorName != null
                      ? 'Reassign Doctor'
                      : 'Select a Doctor',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  currentDoctorName != null
                      ? 'Currently: Dr. $currentDoctorName • Case: $farmerName'
                      : 'Assigning case for: $farmerName',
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
                      final name = (data['name'] ?? 'Doctor').toString();
                      final activeCount = loadMap[doc.id] ?? 0;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.withValues(alpha: 0.16),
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

  Future<void> _unassign(String apptId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Assignment'),
        content: const Text(
          'Remove the assigned doctor? The appointment will go back to pending.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(apptId)
          .update({'doctorId': null, 'doctorName': null, 'status': 'pending'});
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _dropAppointment(String apptId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Drop Appointment'),
        content: const Text(
          'Are you sure you want to permanently delete this appointment?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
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
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return _buildActiveTab();
  }

  Widget _buildActiveTab() {
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: _error != null && _appointments.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 80),
                Center(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 40,
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          'Failed to load appointments:\n$_error',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _appointments.isEmpty && !_isLoading
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(child: Text('No active appointments')),
              ],
            )
          : _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _appointments.length,
              itemBuilder: (context, index) {
                final appt = _appointments[index];
                return _AppointmentCard(
                  appt: appt,
                  onAssign: (isReassign) => _showAssignDialog(
                    appt.id,
                    (appt.data() as Map<String, dynamic>)['farmerName']
                            ?.toString() ??
                        '',
                    currentDoctorName: isReassign
                        ? (appt.data() as Map<String, dynamic>)['doctorName']
                              ?.toString()
                        : null,
                  ),
                  onDrop: () => _dropAppointment(appt.id),
                );
              },
            ),
    );
  }
}


class _AppointmentCard extends StatelessWidget {
  final QueryDocumentSnapshot appt;
  final void Function(bool isReassign) onAssign;
  final VoidCallback onDrop;

  const _AppointmentCard({
    required this.appt,
    required this.onAssign,
    required this.onDrop,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'approved':
        return Colors.blue;
      case 'in_progress':
        return Colors.purple;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = appt.data() as Map<String, dynamic>;
    final status = (data['status'] ?? 'pending').toString();
    final doctorName = data['doctorName']?.toString();
    final isAssigned = data['doctorId'] != null;

    DateTime? preferred;
    try {
      preferred = (data['preferredDate'] as dynamic)?.toDate();
    } catch (_) {}
    final dateStr = preferred != null
        ? '${preferred.day}/${preferred.month}/${preferred.year}'
        : (data['date']?.toString() ?? '—');

    final serviceLabel = (data['serviceLabel'] ?? data['serviceType'] ?? '')
        .toString();
    final problem = (data['problem'] ?? data['description'] ?? '').toString();
    final phone = (data['farmerPhone'] ?? '').toString();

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
                    data['farmerName']?.toString() ?? '—',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _statusColor(status),
                    ),
                  ),
                ),
              ],
            ),
            if (problem.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                problem,
                style: const TextStyle(color: AppTheme.textDark, fontSize: 13),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: AppTheme.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dateStr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                if (phone.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.phone_outlined,
                        size: 12,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        phone,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                if (serviceLabel.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.medical_services_outlined,
                        size: 12,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        serviceLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            if (isAssigned && doctorName != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.medical_services_outlined,
                      size: 16,
                      color: Colors.blue.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Assigned to: Dr. $doctorName',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.blue.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => onAssign(isAssigned),
                    icon: Icon(
                      isAssigned
                          ? Icons.swap_horiz_outlined
                          : Icons.person_add_outlined,
                      size: 16,
                    ),
                    label: Text(
                      isAssigned ? 'Reassign' : 'Assign',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDrop,
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: Colors.red,
                    ),
                    label: const Text(
                      'Drop',
                      style: TextStyle(fontSize: 13, color: Colors.red),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// USERS TAB — counts only (no user list = no per-doc reads)
// ═══════════════════════════════════════════════════════════════════════════

class AdminUsers extends StatefulWidget {
  const AdminUsers({super.key});

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> {
  late Future<Map<String, int>> _countsFuture = _loadCounts();

  void _refresh() {
    setState(() => _countsFuture = _loadCounts());
  }

  Future<Map<String, int>> _loadCounts() async {
    final counts = await AdminCounts.userCounts(force: true);
    // Total users — single aggregate read, cached with the rest
    try {
      final totalSnap = await FirebaseFirestore.instance
          .collection('users')
          .count()
          .get();
      counts['total'] = totalSnap.count ?? 0;
    } catch (_) {
      counts['total'] =
          (counts['farmers'] ?? 0) +
          (counts['technicians'] ?? 0) +
          (counts['doctors'] ?? 0);
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'User Overview',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
              IconButton(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh counts',
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'User details are managed in the web analytics dashboard to save Firestore reads.',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 20),
          FutureBuilder<Map<String, int>>(
            future: _countsFuture,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 40,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Failed to load counts',
                        style: TextStyle(color: Colors.red.shade400),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              final m = snapshot.data!;
              return Column(
                children: [
                  _countCard(
                    'Total Users',
                    m['total'] ?? 0,
                    Colors.blueGrey,
                    Icons.groups_outlined,
                  ),
                  const SizedBox(height: 12),
                  _countCard(
                    'Farmers',
                    m['farmers'] ?? 0,
                    Colors.green,
                    Icons.agriculture_outlined,
                  ),
                  const SizedBox(height: 12),
                  _countCard(
                    'Doctors',
                    m['doctors'] ?? 0,
                    Colors.orange,
                    Icons.medical_services_outlined,
                  ),
                  const SizedBox(height: 12),
                  _countCard(
                    'Technicians',
                    m['technicians'] ?? 0,
                    Colors.teal,
                    Icons.engineering_outlined,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _countCard(String label, int count, Color color, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.15),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SETTINGS TAB
// ═══════════════════════════════════════════════════════════════════════════

class AdminSettings extends StatelessWidget {
  const AdminSettings({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Settings',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Text('Not logged in');
            }
            return Text(
              'Admin: ${snapshot.data!.email}',
              style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textMuted),
            );
          },
        ),
        const SizedBox(height: 20),
        const _AppUpdateControlCard(),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Logout'),
                content: const Text('Are you sure?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Logout'),
                  ),
                ],
              ),
            );

            if (confirm == true) {
              await AuthService().logout();
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: AppTheme.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }
}

class _AppUpdateControlCard extends StatefulWidget {
  const _AppUpdateControlCard();

  @override
  State<_AppUpdateControlCard> createState() => _AppUpdateControlCardState();
}

class _AppUpdateControlCardState extends State<_AppUpdateControlCard> {
  final _buildCtrl = TextEditingController(text: '87');
  final _titleCtrl = TextEditingController(text: 'नयाँ अपडेट उपलब्ध छ! 🚀');
  final _msgCtrl = TextEditingController(
    text: 'कृषि क्रान्तिको नयाँ संस्करण उपलब्ध छ। कृपया नयाँ सुविधाहरू र सुधारहरूको लागि प्ले स्टोरबाट एप अपडेट गर्नुहोस्।',
  );
  bool _enabled = true;
  bool _isForceMandatory = false;
  bool _saving = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _fetchConfig();
  }

  Future<void> _fetchConfig() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('force_update')
          .get();
      if (snap.exists && mounted) {
        final data = snap.data() ?? {};
        setState(() {
          _enabled = data['enabled'] != false;
          final b = data['androidLatestBuild'] ?? data['androidMinBuild'] ?? 87;
          _buildCtrl.text = b.toString();
          if (data['title'] != null) _titleCtrl.text = data['title'].toString();
          if (data['message'] != null) _msgCtrl.text = data['message'].toString();
          final minB = (data['androidMinBuild'] as num?)?.toInt() ?? 0;
          _isForceMandatory = minB > 0;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _saveConfig() async {
    setState(() => _saving = true);
    try {
      final buildNum = int.tryParse(_buildCtrl.text.trim()) ?? 87;
      await FirebaseFirestore.instance
          .collection('app_config')
          .doc('force_update')
          .set({
        'enabled': _enabled,
        'androidLatestBuild': buildNum,
        'androidMinBuild': _isForceMandatory ? buildNum : 0,
        'androidStoreUrl':
            'https://play.google.com/store/apps/details?id=com.krishikranti.app',
        'title': _titleCtrl.text.trim(),
        'message': _msgCtrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Update notification published to all users!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.system_update, color: AppTheme.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'App Update Broadcast',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                Switch(
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                  activeColor: AppTheme.primary,
                ),
              ],
            ),
            const Text(
              'Show update popup to users when new version is on Play Store.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
            const Divider(height: 24),
            TextField(
              controller: _buildCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Target Build Number (e.g. 87)',
                hintText: 'Users with lower build will see update popup',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Popup Title',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _msgCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Popup Message / Release News',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Force Mandatory Update', style: TextStyle(fontSize: 13)),
              subtitle: const Text('User cannot dismiss until updated', style: TextStyle(fontSize: 11)),
              value: _isForceMandatory,
              onChanged: (v) => setState(() => _isForceMandatory = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _saveConfig,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.broadcast_on_personal, size: 18),
                label: Text(_saving ? 'Publishing...' : 'Publish Update to Users'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: AppTheme.onPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
