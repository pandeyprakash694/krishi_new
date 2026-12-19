import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/widgets/firestore_load_state.dart';
import 'package:krishi_kranti/services/firestore_stream_timeout.dart';

// ── Admin Ads Tab ─────────────────────────────────────────────────────────────

class AdminAdsTab extends StatefulWidget {
  const AdminAdsTab({super.key});

  @override
  State<AdminAdsTab> createState() => _AdminAdsTabState();
}

class _AdminAdsTabState extends State<AdminAdsTab> {
  String _filterAudience =
      'all'; // 'all', 'farmer', 'doctor', 'active', 'inactive'

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: firestoreStreamWithTimeout(
        FirebaseFirestore.instance.collection('ads').snapshots(),
      ),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const FirestoreLoadState();
        }
        if (snap.hasError || !snap.hasData) {
          return FirestoreLoadState(error: snap.error);
        }

        final allDocs = snap.data!.docs;

        // Compute stats
        final totalAds = allDocs.length;
        final activeAds = allDocs
            .where((d) => (d.data() as Map)['active'] == true)
            .length;
        final inactiveAds = totalAds - activeAds;
        final farmerAds = allDocs
            .where((d) => (d.data() as Map)['targetAudience'] == 'farmer')
            .length;
        final doctorAds = allDocs
            .where((d) => (d.data() as Map)['targetAudience'] == 'doctor')
            .length;
        final allAudienceAds = totalAds - farmerAds - doctorAds;
        final withImage = allDocs
            .where(
              (d) => ((d.data() as Map)['imageBase64'] ?? '')
                  .toString()
                  .isNotEmpty,
            )
            .length;
        final withLink = allDocs
            .where(
              (d) => ((d.data() as Map)['link'] ?? '').toString().isNotEmpty,
            )
            .length;

        // Filter
        final docs = _applyFilter(allDocs);

        return Column(
          children: [
            // ── Stats Summary Row ──────────────────────────────────────────
            Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  _StatMini(
                    label: 'Total',
                    value: '$totalAds',
                    icon: Icons.campaign,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  _StatMini(
                    label: 'Live',
                    value: '$activeAds',
                    icon: Icons.play_circle_filled,
                    color: Colors.green,
                  ),
                  const SizedBox(width: 8),
                  _StatMini(
                    label: 'Paused',
                    value: '$inactiveAds',
                    icon: Icons.pause_circle_filled,
                    color: Colors.orange,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // ── Audience Breakdown Mini Bar ─────────────────────────────────
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.analytics_outlined,
                        size: 16,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Audience Breakdown',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const Spacer(),
                      _MiniTag(
                        label: '$withImage with image',
                        color: Colors.indigo,
                      ),
                      const SizedBox(width: 6),
                      _MiniTag(
                        label: '$withLink with link',
                        color: Colors.teal,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (totalAds > 0)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Row(
                        children: [
                          if (allAudienceAds > 0)
                            Flexible(
                              flex: allAudienceAds,
                              child: Container(
                                height: 8,
                                color: Colors.blue.shade400,
                              ),
                            ),
                          if (farmerAds > 0)
                            Flexible(
                              flex: farmerAds,
                              child: Container(
                                height: 8,
                                color: Colors.teal.shade400,
                              ),
                            ),
                          if (doctorAds > 0)
                            Flexible(
                              flex: doctorAds,
                              child: Container(
                                height: 8,
                                color: Colors.purple.shade400,
                              ),
                            ),
                        ],
                      ),
                    )
                  else
                    Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppTheme.card,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _LegendDot(
                        color: Colors.blue.shade400,
                        label: 'Everyone ($allAudienceAds)',
                      ),
                      const SizedBox(width: 12),
                      _LegendDot(
                        color: Colors.teal.shade400,
                        label: 'Farmers ($farmerAds)',
                      ),
                      const SizedBox(width: 12),
                      _LegendDot(
                        color: Colors.purple.shade400,
                        label: 'Doctors ($doctorAds)',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // ── Filter Chips ───────────────────────────────────────────────
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _FilterChip(
                    label: 'All ($totalAds)',
                    selected: _filterAudience == 'all',
                    onTap: () => setState(() => _filterAudience = 'all'),
                  ),
                  _FilterChip(
                    label: 'Active ($activeAds)',
                    selected: _filterAudience == 'active',
                    onTap: () => setState(() => _filterAudience = 'active'),
                  ),
                  _FilterChip(
                    label: 'Inactive ($inactiveAds)',
                    selected: _filterAudience == 'inactive',
                    onTap: () => setState(() => _filterAudience = 'inactive'),
                  ),
                  _FilterChip(
                    label: 'Farmers',
                    selected: _filterAudience == 'farmer',
                    onTap: () => setState(() => _filterAudience = 'farmer'),
                  ),
                  _FilterChip(
                    label: 'Doctors',
                    selected: _filterAudience == 'doctor',
                    onTap: () => setState(() => _filterAudience = 'doctor'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // ── Ad List ────────────────────────────────────────────────────
            Expanded(
              child: docs.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.campaign_outlined,
                            size: 64,
                            color: AppTheme.textMuted.withOpacity(0.3),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _filterAudience == 'all'
                                ? 'No ads yet'
                                : 'No matching ads',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _filterAudience == 'all'
                                ? 'Tap + to create your first promotional ad'
                                : 'Try a different filter',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textMuted.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: docs.length,
                      itemBuilder: (ctx, i) {
                        final data = docs[i].data() as Map<String, dynamic>;
                        return _AdListCard(docId: docs[i].id, data: data);
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  List<QueryDocumentSnapshot> _applyFilter(List<QueryDocumentSnapshot> docs) {
    switch (_filterAudience) {
      case 'active':
        return docs.where((d) => (d.data() as Map)['active'] == true).toList();
      case 'inactive':
        return docs.where((d) => (d.data() as Map)['active'] != true).toList();
      case 'farmer':
        return docs
            .where((d) => (d.data() as Map)['targetAudience'] == 'farmer')
            .toList();
      case 'doctor':
        return docs
            .where((d) => (d.data() as Map)['targetAudience'] == 'doctor')
            .toList();
      default:
        return docs;
    }
  }
}

// ── Stat Mini Card ───────────────────────────────────────────────────────────

class _StatMini extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatMini({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.15)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w600,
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

// ── Mini Tag ─────────────────────────────────────────────────────────────────

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

// ── Legend Dot ────────────────────────────────────────────────────────────────

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
        ),
      ],
    );
  }
}

// ── Filter Chip ──────────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primary : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? AppTheme.primary
                  : AppTheme.primary.withOpacity(0.2),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppTheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Ad List Card ─────────────────────────────────────────────────────────────

class _AdListCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _AdListCard({required this.docId, required this.data});

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Unknown date';
    if (timestamp is Timestamp) {
      final d = timestamp.toDate();
      final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
      final amPm = d.hour >= 12 ? 'PM' : 'AM';
      final min = d.minute.toString().padLeft(2, '0');
      return '${_months[d.month - 1]} ${d.day}, ${d.year} · $h:$min $amPm';
    }
    return 'Unknown date';
  }

  String _timeAgo(dynamic timestamp) {
    if (timestamp == null || timestamp is! Timestamp) return '';
    final now = DateTime.now();
    final date = timestamp.toDate();
    final diff = now.difference(date);
    if (diff.inDays > 30) return '${(diff.inDays / 30).floor()}mo ago';
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    final isActive = data['active'] ?? true;
    final imageBase64 = data['imageBase64'] as String?;
    final audience = data['targetAudience'] ?? 'all';
    final title = data['title'] ?? 'Untitled Ad';
    final description = (data['description'] ?? '').toString();
    final link = (data['link'] ?? '').toString();
    final createdAt = data['createdAt'];
    final hasImage = imageBase64 != null && imageBase64.isNotEmpty;
    final hasLink = link.isNotEmpty;
    final hasDescription = description.isNotEmpty;

    final (
      Color audienceColor,
      String audienceLabel,
      IconData audienceIcon,
    ) = switch (audience) {
      'doctor' => (Colors.purple, 'Doctors', Icons.medical_services_outlined),
      'farmer' => (Colors.teal, 'Farmers', Icons.agriculture_outlined),
      _ => (Colors.blue, 'Everyone', Icons.groups_outlined),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isActive ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isActive
              ? Colors.green.withOpacity(0.2)
              : Colors.grey.withOpacity(0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Banner Image or Gradient Header ─────────────────────────────
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Stack(
              children: [
                if (hasImage)
                  Image.memory(
                    base64Decode(imageBase64!),
                    height: 130,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _gradientHeader(title, audienceColor),
                  )
                else
                  _gradientHeader(title, audienceColor),

                // Status badge
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? Colors.green.shade600
                          : Colors.grey.shade600,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isActive ? Icons.circle : Icons.pause_circle_outline,
                          size: 8,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isActive ? 'LIVE' : 'PAUSED',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Audience badge
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(audienceIcon, size: 12, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          audienceLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Content ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title + toggle
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: isActive,
                        onChanged: (_) => _toggleActive(isActive),
                        activeColor: AppTheme.accent,
                      ),
                    ),
                  ],
                ),

                if (hasDescription) ...[
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                const SizedBox(height: 10),

                // ── Info Chips Row ─────────────────────────────────────────
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    // Created date
                    if (createdAt != null)
                      _InfoChip(
                        icon: Icons.schedule,
                        label: _timeAgo(createdAt),
                        tooltip: _formatDate(createdAt),
                        color: Colors.grey,
                      ),
                    // Audience
                    _InfoChip(
                      icon: audienceIcon,
                      label: audienceLabel,
                      color: audienceColor,
                    ),
                    // Has image
                    if (hasImage)
                      const _InfoChip(
                        icon: Icons.image_outlined,
                        label: 'Banner',
                        color: Colors.indigo,
                      ),
                    // Has link
                    if (hasLink)
                      _InfoChip(
                        icon: Icons.link,
                        label: 'Link',
                        color: Colors.teal,
                        tooltip: link,
                      ),
                  ],
                ),

                // Link preview
                if (hasLink) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.link, size: 14, color: Colors.blue.shade700),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            link,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.blue.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 8),

                // ── Action Buttons ────────────────────────────────────────
                Row(
                  children: [
                    // Created date (full)
                    if (createdAt != null)
                      Expanded(
                        child: Text(
                          _formatDate(createdAt),
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.textMuted.withOpacity(0.7),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    _ActionButton(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      color: AppTheme.primary,
                      onTap: () =>
                          _showAdForm(context, docId: docId, existing: data),
                    ),
                    const SizedBox(width: 8),
                    _ActionButton(
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      color: Colors.red,
                      onTap: () => _deleteAd(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gradientHeader(String title, Color color) {
    return Container(
      height: 90,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.8), color.withOpacity(0.4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Icon(
              Icons.campaign,
              size: 100,
              color: Colors.white.withOpacity(0.08),
            ),
          ),
          Center(
            child: Icon(
              Icons.campaign_outlined,
              size: 36,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleActive(bool current) async {
    await FirebaseFirestore.instance.collection('ads').doc(docId).update({
      'active': !current,
    });
  }

  Future<void> _deleteAd(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            const Text('Delete Ad'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You are about to permanently delete:'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.campaign, size: 18, color: Colors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      data['title'] ?? 'Untitled',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'This action cannot be undone.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_forever, size: 18),
            label: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('ads').doc(docId).delete();
    }
  }

  void _showAdForm(
    BuildContext context, {
    String? docId,
    Map<String, dynamic>? existing,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdFormSheet(docId: docId, existing: existing),
    );
  }
}

// ── Info Chip ────────────────────────────────────────────────────────────────

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final String? tooltip;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: chip);
    }
    return chip;
  }
}

// ── Action Button ────────────────────────────────────────────────────────────

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Ad Form Sheet ────────────────────────────────────────────────────────────

class AdFormSheet extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? existing;

  const AdFormSheet({super.key, this.docId, this.existing});

  @override
  State<AdFormSheet> createState() => _AdFormSheetState();
}

class _AdFormSheetState extends State<AdFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  final _picker = ImagePicker();

  bool _active = true;
  bool _isSaving = false;
  String? _imageBase64;
  String _targetAudience = 'all';

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _titleCtrl.text = e['title'] ?? '';
      _descCtrl.text = e['description'] ?? '';
      _linkCtrl.text = e['link'] ?? '';
      _active = e['active'] ?? true;
      _imageBase64 = e['imageBase64'];
      _targetAudience = e['targetAudience'] ?? 'all';
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 800,
      maxHeight: 400,
    );
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    setState(() => _imageBase64 = base64Encode(bytes));
  }

  void _removeImage() {
    setState(() => _imageBase64 = null);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final data = {
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'link': _linkCtrl.text.trim(),
        'active': _active,
        'targetAudience': _targetAudience,
        if (_imageBase64 != null) 'imageBase64': _imageBase64,
      };

      // If image was removed from an existing ad, explicitly null it out
      if (widget.docId != null && _imageBase64 == null) {
        data['imageBase64'] = FieldValue.delete();
      }

      if (widget.docId != null) {
        await FirebaseFirestore.instance
            .collection('ads')
            .doc(widget.docId!)
            .update(data);
      } else {
        await FirebaseFirestore.instance.collection('ads').add({
          ...data,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.docId != null
                  ? 'Ad updated successfully!'
                  : 'Ad published successfully!',
            ),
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
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.docId != null;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Handle + Header ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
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
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isEditing ? Icons.edit_note : Icons.add_circle_outline,
                        color: AppTheme.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing ? 'Edit Ad' : 'Create New Ad',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            isEditing
                                ? 'Update your promotional content'
                                : 'Set up a new promotional banner for users',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
              ],
            ),
          ),

          // ── Scrollable Form ─────────────────────────────────────────────
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Section: Banner Image ────────────────────────────────
                    const _SectionLabel(
                      icon: Icons.image_outlined,
                      label: 'Banner Image',
                      hint: 'Recommended: 800x400px',
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        width: double.infinity,
                        height: 150,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.primary.withOpacity(0.15),
                            width: 1.5,
                          ),
                        ),
                        child: _imageBase64 != null
                            ? Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(13),
                                    child: Image.memory(
                                      base64Decode(_imageBase64!),
                                      width: double.infinity,
                                      height: 150,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Row(
                                      children: [
                                        _ImageActionBtn(
                                          icon: Icons.swap_horiz,
                                          onTap: _pickImage,
                                          tooltip: 'Replace',
                                        ),
                                        const SizedBox(width: 6),
                                        _ImageActionBtn(
                                          icon: Icons.close,
                                          onTap: _removeImage,
                                          tooltip: 'Remove',
                                          isDestructive: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 36,
                                    color: AppTheme.primary.withOpacity(0.4),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tap to upload banner image',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primary.withOpacity(0.5),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'PNG, JPG up to 800x400',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textMuted.withOpacity(
                                        0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Section: Content ─────────────────────────────────────
                    const _SectionLabel(
                      icon: Icons.text_fields,
                      label: 'Ad Content',
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _titleCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Ad Title *',
                        prefixIcon: Icon(Icons.title_outlined),
                        hintText: 'e.g. Summer Farming Discount',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Title is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      maxLength: 200,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        prefixIcon: Icon(Icons.notes_outlined),
                        hintText: 'What is this ad about?',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _linkCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Destination Link (optional)',
                        prefixIcon: Icon(Icons.link_outlined),
                        hintText: 'https://example.com/offer',
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Section: Targeting ────────────────────────────────────
                    const _SectionLabel(
                      icon: Icons.track_changes,
                      label: 'Targeting & Visibility',
                    ),
                    const SizedBox(height: 8),

                    // Target audience chips
                    const Text(
                      'Who should see this ad?',
                      style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _AudienceOption(
                          icon: Icons.groups_outlined,
                          label: 'Everyone',
                          selected: _targetAudience == 'all',
                          onTap: () => setState(() => _targetAudience = 'all'),
                          color: Colors.blue,
                        ),
                        const SizedBox(width: 8),
                        _AudienceOption(
                          icon: Icons.agriculture_outlined,
                          label: 'Farmers',
                          selected: _targetAudience == 'farmer',
                          onTap: () =>
                              setState(() => _targetAudience = 'farmer'),
                          color: Colors.teal,
                        ),
                        const SizedBox(width: 8),
                        _AudienceOption(
                          icon: Icons.medical_services_outlined,
                          label: 'Doctors',
                          selected: _targetAudience == 'doctor',
                          onTap: () =>
                              setState(() => _targetAudience = 'doctor'),
                          color: Colors.purple,
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Active toggle
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _active
                            ? Colors.green.withValues(alpha: 0.16)
                            : AppTheme.cardAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _active
                              ? Colors.green.withValues(alpha: 0.28)
                              : AppTheme.cardAlt,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _active
                                ? Icons.visibility
                                : Icons.visibility_off_outlined,
                            color: _active ? Colors.green : AppTheme.textMuted,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _active ? 'Ad is Live' : 'Ad is Paused',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _active
                                        ? Colors.green.shade800
                                        : AppTheme.textMuted,
                                  ),
                                ),
                                Text(
                                  _active
                                      ? 'Visible to selected audience right now'
                                      : 'Hidden from all users until activated',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _active,
                            onChanged: (v) => setState(() => _active = v),
                            activeColor: AppTheme.accent,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Save Button ───────────────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _save,
                        icon: _isSaving
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(isEditing ? Icons.save : Icons.publish),
                        label: Text(
                          _isSaving
                              ? 'Saving...'
                              : isEditing
                              ? 'Save Changes'
                              : 'Publish Ad',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section Label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? hint;

  const _SectionLabel({required this.icon, required this.label, this.hint});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primary),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.textDark,
          ),
        ),
        if (hint != null) ...[
          const Spacer(),
          Text(
            hint!,
            style: TextStyle(
              fontSize: 10,
              color: AppTheme.textMuted.withOpacity(0.6),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Audience Option Button ───────────────────────────────────────────────────

class _AudienceOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;

  const _AudienceOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? color.withOpacity(0.1) : AppTheme.cardAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? color : AppTheme.cardAlt,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? color : AppTheme.textMuted,
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? color : AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Image Action Button ──────────────────────────────────────────────────────

class _ImageActionBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool isDestructive;

  const _ImageActionBtn({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isDestructive
                ? Colors.red.withOpacity(0.85)
                : Colors.black.withOpacity(0.5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: Colors.white),
        ),
      ),
    );
  }
}
