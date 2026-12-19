import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';

/// Displays news/video posts managed by admin from Firestore `news_videos` collection.
class NewsVideosTab extends StatefulWidget {
  const NewsVideosTab({super.key});

  @override
  State<NewsVideosTab> createState() => _NewsVideosTabState();
}

class _NewsVideosTabState extends State<NewsVideosTab> {
  static const String _cacheKey = 'news_videos_cache_v1';
  static const String _cacheTsKey = 'news_videos_cache_ts_v1';

  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;
  DateTime? _lastUpdated;

  @override
  void initState() {
    super.initState();
    _loadFromCache();
  }

  Future<void> _loadFromCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    final ts = prefs.getInt(_cacheTsKey);

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _items = decoded
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } catch (_) {
        _items = [];
      }
    }

    if (ts != null) {
      _lastUpdated = DateTime.fromMillisecondsSinceEpoch(ts);
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }

    final stale =
        _lastUpdated == null ||
        DateTime.now().difference(_lastUpdated!) > const Duration(hours: 6);
    if (_items.isEmpty || stale) _refreshFromServer();
  }

  List<Map<String, dynamic>> _sanitizeSnapshot(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final list = docs.map((doc) {
      final data = doc.data();
      final createdAt = data['createdAt'] as Timestamp?;
      return {
        'title': (data['title'] ?? '').toString(),
        'description': (data['description'] ?? '').toString(),
        'platform': (data['platform'] ?? '').toString(),
        'link': (data['link'] ?? '').toString(),
        'imageBase64': (data['imageBase64'] ?? '').toString(),
        'imageUrl': (data['imageUrl'] ?? '').toString(),
        'createdAtMs': createdAt?.millisecondsSinceEpoch,
      };
    }).toList();
    // Sorted locally so posts without createdAt are not dropped by a query.
    list.sort(
      (a, b) => ((b['createdAtMs'] as int?) ?? 0).compareTo(
        (a['createdAtMs'] as int?) ?? 0,
      ),
    );
    return list;
  }

  Future<void> _persistAndApply(List<Map<String, dynamic>> sanitized) async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await prefs.setString(_cacheKey, jsonEncode(sanitized));
    await prefs.setInt(_cacheTsKey, nowMs);

    if (!mounted) return;
    setState(() {
      _items = sanitized;
      _lastUpdated = DateTime.fromMillisecondsSinceEpoch(nowMs);
      _isRefreshing = false;
      _error = null;
    });
  }

  Future<void> _refreshFromServer() async {
    setState(() {
      _isRefreshing = true;
      _error = null;
    });

    try {
      final snap = await FirebaseFirestore.instance
          .collection('news_videos')
          .limit(30)
          .get(const GetOptions(source: Source.server));

      final sanitized = _sanitizeSnapshot(snap.docs);
      await _persistAndApply(sanitized);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {}
    if (!opened && !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open link.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }

    if (_items.isEmpty && _error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 44),
              const SizedBox(height: 10),
              Text(
                'Failed to load updates.\n$_error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _refreshFromServer,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.newspaper_rounded,
                size: 56,
                color: Colors.grey.shade300,
              ),
              const SizedBox(height: 16),
              const Text(
                'No cached posts yet',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Waiting for latest agri updates and videos...',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _refreshFromServer,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh now'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: _items.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                const Icon(
                  Icons.newspaper_rounded,
                  color: AppTheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                const Text(
                  'Agri Pulse',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _isRefreshing ? null : _refreshFromServer,
                  icon: _isRefreshing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 16),
                  label: const Text('Refresh'),
                ),
              ],
            ),
          );
        }

        final data = _items[index - 1];
        return _NewsCard(
          data: data,
          onTap: () {
            final link = (data['link'] ?? '').toString();
            if (link.isNotEmpty) _openUrl(context, link);
          },
        );
      },
    );
  }
}

// ── News Card ────────────────────────────────────────────────────────────────

class _NewsCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  const _NewsCard({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final title = (data['title'] ?? '').toString();
    final description = (data['description'] ?? '').toString();
    final platform = (data['platform'] ?? '').toString().toLowerCase();
    final link = (data['link'] ?? '').toString();
    final imageBase64 = data['imageBase64'] as String?;
    final imageUrl = (data['imageUrl'] ?? '').toString();
    final createdAtMs = data['createdAtMs'] as int?;

    final isFb = platform == 'facebook';
    final isTt = platform == 'tiktok';
    final isYt = platform == 'youtube';
    final accent = isFb
        ? const Color(0xFF1877F2)
        : isYt
        ? const Color(0xFFFF0000)
        : isTt
        ? Colors.black87
        : AppTheme.primary;

    final platformIcon = isFb
        ? Icons.facebook_rounded
        : isYt
        ? Icons.play_circle_fill_rounded
        : isTt
        ? Icons.music_note_rounded
        : Icons.link_rounded;
    final platformLabel = isFb
        ? 'Facebook'
        : isYt
        ? 'YouTube'
        : isTt
        ? 'TikTok'
        : 'Link';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(14),
        elevation: 1,
        shadowColor: Colors.black12,
        child: InkWell(
          onTap: link.isNotEmpty ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Image ──
              if (imageUrl.isNotEmpty && (imageBase64 == null || imageBase64.isEmpty))
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(imageUrl, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  ),
                )
              else if (imageBase64 != null && imageBase64.isNotEmpty)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(14),
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.memory(
                      base64Decode(imageBase64),
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Platform badge + time ──
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(platformIcon, size: 13, color: accent),
                              const SizedBox(width: 4),
                              Text(
                                platformLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (createdAtMs != null)
                          Text(
                            _formatTime(
                              DateTime.fromMillisecondsSinceEpoch(createdAtMs),
                            ),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // ── Title ──
                    if (title.isNotEmpty)
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textDark,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                    // ── Description ──
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                          height: 1.4,
                        ),
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],

                    // ── Open link row ──
                    if (link.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(Icons.open_in_new, size: 14, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            'View on $platformLabel',
                            style: TextStyle(
                              fontSize: 12,
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
