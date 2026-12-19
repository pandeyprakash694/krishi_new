import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/core/doctor_categories.dart';
import 'package:krishi_kranti/core/widgets/cached_base64_image.dart';
import 'package:krishi_kranti/core/services/image_cache_service.dart';
import 'package:krishi_kranti/widgets/marketplace_bridge_panel.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';
import '../category_doctors_screen.dart';
import '../book_appointment_screen.dart';

// ── Top Doctors Section ───────────────────────────────────────────────────────

class _TopDoctorsSection extends StatelessWidget {
  const _TopDoctorsSection();

  static const _drBhatPhone = '9849895711';

  bool _isDrBhat(Map<String, dynamic> data) {
    final phone = (data['phone'] ?? '').toString();
    final name = (data['name'] ?? '').toString().toLowerCase();
    return phone.contains(_drBhatPhone) ||
        (name.contains('bhat') && name.contains('kamle'));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: _SectionHeader('⭐ Top Doctors · Book in one tap'),
        ),
        const SizedBox(height: 4),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Our most trusted vet, ready to help your animals',
            style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance
              .collection('users')
              .where('role', isEqualTo: 'doctor')
              .where('isApproved', isEqualTo: true)
              .get(const GetOptions(source: Source.serverAndCache)),
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            QueryDocumentSnapshot? bhat;
            for (final d in docs) {
              if (_isDrBhat(d.data() as Map<String, dynamic>)) {
                bhat = d;
                break;
              }
            }
            if (bhat == null) return const SizedBox.shrink();

            final data = bhat.data() as Map<String, dynamic>;
            final name = (data['name'] ?? 'Dr. Kamleshwor Bhat').toString();
            final experience = (data['experience'] ?? '').toString();
            final photoBase64 = data['photoBase64'] as String?;
            final cats = List<String>.from(data['categories'] ?? []);
            final specialty = cats.isNotEmpty
                ? kDoctorCategories
                      .where((c) => cats.contains(c.id))
                      .map((c) => c.label)
                      .join(' • ')
                : 'Veterinary Specialist';

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.bannerStart, AppTheme.bannerEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppTheme.glow(AppTheme.primary, 0.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: Colors.white,
                          backgroundImage: photoBase64 != null
                              ? CachedBase64ImageProvider(photoBase64)
                              : null,
                          child: photoBase64 == null
                              ? const Icon(
                                  Icons.medical_services,
                                  color: AppTheme.primary,
                                  size: 30,
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                specialty,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                              if (experience.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Experience: $experience',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.primaryDark,
                          shadowColor: Colors.white,
                          elevation: 10,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookAppointmentScreen(
                              doctorId: bhat!.id,
                              doctorName: name,
                              fixedServiceType: 'medical',
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.bolt),
                        label: const Text('Book Appointment Now'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class FarmerHomeTab extends StatelessWidget {
  const FarmerHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, userSnap) {
        final data = userSnap.hasData && userSnap.data!.exists
            ? userSnap.data!.data() as Map<String, dynamic>
            : <String, dynamic>{};
        final name = data['name'] ?? 'Farmer/Technician';
        final photoBase64 = data['photoBase64'] as String?;

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Sleek Hero Banner ──────────────────────────────────────────
              _VetHeroBanner(name: name, photoBase64: photoBase64),

              const SizedBox(height: 20),

              // ── Top Doctors (one-tap booking) ──────────────────────────────
              const _TopDoctorsSection(),

              const SizedBox(height: 24),
              // ── Quick Actions (How to book / QR) ───────────────────────────
              const _QuickActionsSection(),

              const SizedBox(height: 24),

              // ── Doctor Categories Grid ───────────────────────────────────
              const _DoctorCategoriesSection(),

              const SizedBox(height: 24),

              // ── Admin Ads (farmer-targeted) ─────────────────────────────
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('ads')
                    .where('active', isEqualTo: true)
                    .snapshots(),
                builder: (context, adSnap) {
                  final allAds = adSnap.data?.docs ?? [];
                  // Filter: show only farmer-targeted or 'all' ads
                  final ads = allAds.where((d) {
                    final data = d.data() as Map<String, dynamic>;
                    final audience = data['targetAudience'] ?? 'all';
                    return audience == 'farmer' || audience == 'all';
                  }).toList();
                  if (ads.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionHeader('Promotional Partners'),
                        const SizedBox(height: 10),
                        _AdsCarousel(ads: ads),
                        const SizedBox(height: 8),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: MarketplaceBridgePanel(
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
              ),

              const SizedBox(height: 16),

              // ── Emergency Support Panel ────────────────────────────────────
              const _EmergencySupportPanel(),
            ],
          ),
        );
      },
    );
  }
}

// ── Vet Hero Banner ───────────────────────────────────────────────────────────

class _VetHeroBanner extends StatelessWidget {
  final String name;
  final String? photoBase64;

  const _VetHeroBanner({required this.name, this.photoBase64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: AppTheme.primary.withOpacity(0.05)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Icon(
              Icons.pets,
              size: 140,
              color: AppTheme.primary.withOpacity(0.05),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppTheme.primary.withOpacity(0.1),
                      backgroundImage: photoBase64 != null
                          ? CachedBase64ImageProvider(photoBase64!)
                          : null,
                      child: photoBase64 == null
                          ? Text(
                              name[0].toUpperCase(),
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppTheme.getGreeting(),
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '$name 👋',
                            style: const TextStyle(
                              color: AppTheme.textDark,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'तपाईंको पशु चौपायाको स्वास्थ्य,\nहाम्रो प्राथमिकता',
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'घरमै बसेर विशेषज्ञ पशु चिकित्सा सल्लाह लिनुहोस्।',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Quick Actions Section ─────────────────────────────────────────────────────

class _QuickActionsSection extends StatelessWidget {
  const _QuickActionsSection();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _ActionCard(
              title: 'How to Book',
              icon: Icons.help_outline,
              color: AppTheme.primaryLight,
              onTap: () => _showHowToBookSheet(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionCard(
              title: 'Pay QR',
              icon: Icons.qr_code_scanner,
              color: AppTheme.accentDark,
              onTap: () => _showQRSheet(context),
            ),
          ),
        ],
      ),
    );
  }

  void _showHowToBookSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'How to Book an Appointment',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const ListTile(
              leading: Icon(Icons.payments_outlined, color: Colors.green),
              title: Text('1. Pay Consultation Fee'),
              subtitle: Text('Send Nrs 250 via eSewa / Khalti / Bank'),
            ),
            const ListTile(
              leading: Icon(Icons.receipt_long, color: Colors.blue),
              title: Text('2. Save Your Receipt'),
              subtitle: Text('Take a screenshot of the payment receipt'),
            ),
            const ListTile(
              leading: Icon(Icons.health_and_safety, color: AppTheme.primary),
              title: Text('3. Book & Upload'),
              subtitle: Text(
                'Select a doctor, describe your problem, and upload the receipt',
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.deepOrange),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your appointment is confirmed after the doctor reviews your receipt.',
                      style: TextStyle(color: Colors.deepOrange, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showQRSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pay Consultation Fee',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/images/qr.jpg',
                  height: 420,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Column(
                      children: [
                        Icon(Icons.qr_code_2, size: 160, color: AppTheme.textDark),
                        Padding(
                          padding: EdgeInsets.only(top: 8.0),
                          child: Text(
                            'QR Code Image Missing\n(assets/images/qr.jpg)',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.red, fontSize: 12),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Scan via eSewa / Khalti / Mobile Banking',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            const Text(
              'Take a screenshot after payment!',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Top Doctors Section ───────────────────────────────────────────────────────

class _DoctorCategoriesSection extends StatelessWidget {
  const _DoctorCategoriesSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: _SectionHeader('Find a Specialist'),
        ),
        const SizedBox(height: 4),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Browse doctors by their specialization',
            style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance
              .collection('users')
              .where('role', isEqualTo: 'doctor')
              .where('isApproved', isEqualTo: true)
              .get(const GetOptions(source: Source.serverAndCache)),
          builder: (context, snapshot) {
            // Count doctors per category
            final allDocs = snapshot.data?.docs ?? [];
            final countMap = <String, int>{};
            for (final doc in allDocs) {
              final data = doc.data() as Map<String, dynamic>;
              final cats = List<String>.from(data['categories'] ?? []);
              for (final cat in cats) {
                countMap[cat] = (countMap[cat] ?? 0) + 1;
              }
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: kDoctorCategories.map((cat) {
                  final count = countMap[cat.id] ?? 0;
                  return _CategoryCard(
                    category: cat,
                    doctorCount: count,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CategoryDoctorsScreen(category: cat),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final DoctorCategory category;
  final int doctorCount;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.category,
    required this.doctorCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Clean English title (e.g. 'Livestock' from 'Livestock (...)')
    final titleEn = category.label.contains('(')
        ? category.label.split('(').first.trim()
        : category.label;

    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [category.gradient[0], category.gradient[1]],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              // Decorative emoji
              Positioned(
                right: -4,
                bottom: -4,
                child: Text(
                  category.emoji,
                  style: TextStyle(
                    fontSize: 54,
                    color: Colors.white.withOpacity(0.15),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        category.emoji,
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          titleEn,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          category.labelNp,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$doctorCount doctor${doctorCount == 1 ? '' : 's'}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Ads Carousel ──────────────────────────────────────────────────────────────

class _AdsCarousel extends StatefulWidget {
  final List<QueryDocumentSnapshot> ads;
  const _AdsCarousel({required this.ads});

  @override
  State<_AdsCarousel> createState() => _AdsCarouselState();
}

class _AdsCarouselState extends State<_AdsCarousel> {
  final PageController _controller = PageController();
  int _current = 0;

  // Cache decoded bytes so base64Decode doesn't run on every rebuild
  // Uses global ImageCacheService for LRU memory + disk persistence

  Uint8List? _getDecodedImage(Map<String, dynamic> data) {
    final b64 = (data['imageBase64'] ?? '').toString();
    if (b64.isEmpty) return null;
    return ImageCacheService.instance.getSync(b64);
  }

  @override
  void initState() {
    super.initState();
    // Pre-decode all ad images in initState to avoid jank during scroll
    for (final ad in widget.ads) {
      final data = ad.data() as Map<String, dynamic>;
      _getDecodedImage(data);
    }
    _startAutoPlay();
  }

  void _startAutoPlay() {
    Future.delayed(const Duration(seconds: 5), () {
      if (!mounted || widget.ads.isEmpty) return;
      final next = (_current + 1) % widget.ads.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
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
      children: [
        SizedBox(
          height: 160,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _current = i),
            itemCount: ads.length,
            itemBuilder: (context, i) {
              final data = ads[i].data() as Map<String, dynamic>;
              final cachedBytes = _getDecodedImage(data);
              return RepaintBoundary(
                child: _AdCard(data: data, cachedImageBytes: cachedBytes),
              );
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
                      ? AppTheme.primary
                      : AppTheme.primary.withOpacity(0.25),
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

class _AdCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final Uint8List? cachedImageBytes;
  const _AdCard({required this.data, this.cachedImageBytes});

  void _showAdDetails(BuildContext context, Color themeColor) {
    final title = (data['title'] ?? '').toString();
    final description = (data['description'] ?? '').toString();
    final link = (data['link'] ?? '').toString().trim();
    final hasImage = cachedImageBytes != null;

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
          bottom: MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasImage)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: Image.memory(
                  cachedImageBytes!,
                  fit: BoxFit.cover,
                  height: 220,
                  width: double.infinity,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => _fallbackBanner(themeColor),
                ),
              )
            else
              _fallbackBanner(themeColor),

            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.isNotEmpty)
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppTheme.textDark,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (link.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: themeColor,
                          foregroundColor: AppTheme.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () async {
                          var finalLink = link;
                          if (!finalLink.startsWith('http')) {
                            finalLink = 'https://$finalLink';
                          }
                          final uri = Uri.tryParse(finalLink);
                          if (uri != null && await canLaunchUrl(uri)) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          } else {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not open link. Link may be invalid.',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.open_in_new),
                        label: const Text(
                          'Visit Link',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackBanner(Color color) {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Center(child: Icon(Icons.campaign, size: 48, color: color)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = cachedImageBytes != null;
    final title = (data['title'] ?? '').toString();
    final description = (data['description'] ?? '').toString();

    // A rich, modern palette of gradients for dynamic ad looks
    final gradients = [
      const [AppTheme.bannerStart, AppTheme.bannerEnd],
      const [AppTheme.terracottaStart, AppTheme.terracottaEnd],
      const [Color(0xFF3A3F2C), Color(0xFF2B2F20)],
      const [Color(0xFF4A3A2E), Color(0xFF382C24)],
      const [Color(0xFF34402F), Color(0xFF273022)],
    ];

    // Pick a gradient based on the title's hash to remain consistent but varied
    final colorIndex = title.hashCode.abs() % gradients.length;
    final gradientColors = gradients[colorIndex];

    return GestureDetector(
      onTap: () => _showAdDetails(context, gradientColors[0]),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: gradientColors[1].withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Decorative subtle shape on the left
            Positioned(
              left: -40,
              top: -40,
              child: CircleAvatar(
                radius: 80,
                backgroundColor: Colors.white.withOpacity(0.06),
              ),
            ),

            // Dynamic Right-side Image Fade
            if (hasImage)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 140,
                child: ShaderMask(
                  shaderCallback: (rect) {
                    return const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Colors.transparent, Colors.black],
                      stops: [0.0, 0.4],
                    ).createShader(rect);
                  },
                  blendMode: BlendMode.dstIn,
                  child: Image.memory(
                    cachedImageBytes!,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),

            // Text content on the left
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (title.isNotEmpty)
                            Flexible(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                  height: 1.2,
                                  letterSpacing: 0.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (description.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Flexible(
                              child: Text(
                                description,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.card,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Read More',
                                  style: TextStyle(
                                    color: gradientColors[0],
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_ios,
                                  color: gradientColors[0],
                                  size: 10,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasImage)
                      const Expanded(flex: 2, child: SizedBox.shrink()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: AppTheme.textDark,
      ),
    );
  }
}

// ── Emergency Support Panel ───────────────────────────────────────────────────

class _EmergencySupportPanel extends StatelessWidget {
  const _EmergencySupportPanel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.red.withValues(alpha: 0.16), Colors.orange.withValues(alpha: 0.16)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.28),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.support_agent,
                color: Colors.red,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Need Emergency Help?',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Difficulty contacting a doctor? Ring us, we will assist you.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textDark,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 38,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: AppTheme.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(
                          'tel:+9779851036944',
                        ); // Replace with actual admin contact if needed
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not open dialer.'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.call, size: 16),
                      label: const Text(
                        'Call Admin',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
