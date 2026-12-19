import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/widgets/firestore_load_state.dart';
import 'package:krishi_kranti/services/firestore_stream_timeout.dart';

// ── Admin News & Videos Tab ──────────────────────────────────────────────────

class AdminNewsTab extends StatelessWidget {
  const AdminNewsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: firestoreStreamWithTimeout(
        FirebaseFirestore.instance
            .collection('news_videos')
            .orderBy('createdAt', descending: true)
            .snapshots(),
      ),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const FirestoreLoadState();
        }
        if (snap.hasError || !snap.hasData) {
          return FirestoreLoadState(error: snap.error);
        }

        final docs = snap.data!.docs;

        if (docs.isEmpty) {
          return Center(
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
                  'No posts yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tap + to add a Facebook post or TikTok video.',
                  style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data()! as Map<String, dynamic>;
            return _AdminNewsCard(
              docId: doc.id,
              data: data,
              onEdit: () => _showForm(context, docId: doc.id, existing: data),
              onDelete: () => _confirmDelete(context, doc.id, data['title']),
            );
          },
        );
      },
    );
  }

  static void showCreateForm(BuildContext context) {
    _showForm(context);
  }

  static void _showForm(
    BuildContext context, {
    String? docId,
    Map<String, dynamic>? existing,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NewsFormSheet(docId: docId, existing: existing),
    );
  }

  static Future<void> _confirmDelete(
    BuildContext context,
    String docId,
    dynamic title,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Post'),
        content: Text(
          'Delete "${title ?? 'this post'}"?\nThis action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await FirebaseFirestore.instance
          .collection('news_videos')
          .doc(docId)
          .delete();
    }
  }
}

// ── Admin News Card ──────────────────────────────────────────────────────────

class _AdminNewsCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AdminNewsCard({
    required this.docId,
    required this.data,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final title = (data['title'] ?? '').toString();
    final platform = (data['platform'] ?? '').toString().toLowerCase();
    final link = (data['link'] ?? '').toString();
    final imageBase64 = data['imageBase64'] as String?;
    final createdAt = data['createdAt'] as Timestamp?;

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
    final platformLabel = isFb
        ? 'Facebook'
        : isYt
        ? 'YouTube'
        : isTt
        ? 'TikTok'
        : 'Other';
    final platformIcon = isFb
        ? Icons.facebook_rounded
        : isYt
        ? Icons.play_circle_fill_rounded
        : isTt
        ? Icons.music_note_rounded
        : Icons.link_rounded;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Thumbnail ──
          if (imageBase64 != null && imageBase64.isNotEmpty)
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
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Platform badge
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
                    // Edit
                    IconButton(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Edit',
                    ),
                    // Delete
                    IconButton(
                      onPressed: onDelete,
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Delete',
                    ),
                  ],
                ),
                if (title.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (link.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    link,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (createdAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(createdAt),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(Timestamp ts) {
    final dt = ts.toDate();
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

// ── News Form Sheet (Create / Edit) ─────────────────────────────────────────

class NewsFormSheet extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? existing;

  const NewsFormSheet({super.key, this.docId, this.existing});

  @override
  State<NewsFormSheet> createState() => _NewsFormSheetState();
}

class _NewsFormSheetState extends State<NewsFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _linkCtrl;

  String _platform = 'facebook';
  File? _selectedImage;
  String? _existingImageBase64;
  bool _isSaving = false;

  bool get _isEdit => widget.docId != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?['title'] ?? '');
    _descCtrl = TextEditingController(text: e?['description'] ?? '');
    _linkCtrl = TextEditingController(text: e?['link'] ?? '');
    _platform = (e?['platform'] ?? 'facebook').toString().toLowerCase();
    _existingImageBase64 = e?['imageBase64'];
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 600,
      imageQuality: 70,
    );
    if (picked != null) {
      setState(() => _selectedImage = File(picked.path));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      String? imageBase64 = _existingImageBase64;
      if (_selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        imageBase64 = base64Encode(bytes);
      }

      final Map<String, dynamic> doc = {
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'link': _linkCtrl.text.trim(),
        'platform': _platform,
        'imageBase64': imageBase64 ?? '',
      };

      if (_isEdit) {
        await FirebaseFirestore.instance
            .collection('news_videos')
            .doc(widget.docId)
            .update(doc);
      } else {
        doc['createdAt'] = FieldValue.serverTimestamp();
        await FirebaseFirestore.instance.collection('news_videos').add(doc);

        // Broadcast Android push when admin publishes a new post.
        final title = _titleCtrl.text.trim();
        final body = title.isEmpty
            ? (_descCtrl.text.trim().isEmpty
                  ? 'A new post is available. Tap to view.'
                  : _descCtrl.text.trim())
            : title;
        await OneSignalService.instance.sendToAll(
          title: title.isEmpty ? 'New update from Krishi Kranti' : title,
          body: body,
          data: {
            'type': 'news_posted',
            'platform': _platform,
            'link': _linkCtrl.text.trim(),
          },
        );
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Handle ──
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
              Text(
                _isEdit ? 'Edit Post' : 'New Post',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 20),

              // ── Platform selector ──
              const Text(
                'Platform',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _PlatformChip(
                    label: 'Facebook',
                    icon: Icons.facebook_rounded,
                    color: const Color(0xFF1877F2),
                    selected: _platform == 'facebook',
                    onTap: () => setState(() => _platform = 'facebook'),
                  ),
                  const SizedBox(width: 8),
                  _PlatformChip(
                    label: 'TikTok',
                    icon: Icons.music_note_rounded,
                    color: Colors.black87,
                    selected: _platform == 'tiktok',
                    onTap: () => setState(() => _platform = 'tiktok'),
                  ),
                  const SizedBox(width: 8),
                  _PlatformChip(
                    label: 'YouTube',
                    icon: Icons.play_circle_fill_rounded,
                    color: const Color(0xFFFF0000),
                    selected: _platform == 'youtube',
                    onTap: () => setState(() => _platform = 'youtube'),
                  ),
                  const SizedBox(width: 8),
                  _PlatformChip(
                    label: 'Other',
                    icon: Icons.link_rounded,
                    color: AppTheme.primary,
                    selected: _platform == 'other',
                    onTap: () => setState(() => _platform = 'other'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Title ──
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Title *',
                  hintText: 'e.g. New farming tips video',
                  prefixIcon: Icon(Icons.title),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Title required' : null,
              ),
              const SizedBox(height: 12),

              // ── Description ──
              TextFormField(
                controller: _descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'Brief description of the post',
                  prefixIcon: Icon(Icons.description_outlined),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),

              // ── Link ──
              TextFormField(
                controller: _linkCtrl,
                decoration: InputDecoration(
                  labelText: 'Post Link *',
                  hintText: _platform == 'facebook'
                      ? 'https://www.facebook.com/agrovetkranti/posts/...'
                      : _platform == 'youtube'
                      ? 'https://www.youtube.com/watch?v=...'
                      : _platform == 'tiktok'
                      ? 'https://www.tiktok.com/@krishi.kranti_dr.bhat/video/...'
                      : 'https://...',
                  prefixIcon: const Icon(Icons.link),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Link required';
                  if (!v.trim().startsWith('http')) return 'Enter a valid URL';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Image ──
              const Text(
                'Cover Image (optional)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: AppTheme.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _selectedImage != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            _selectedImage!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                          ),
                        )
                      : _existingImageBase64 != null &&
                            _existingImageBase64!.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            base64Decode(_existingImageBase64!),
                            fit: BoxFit.cover,
                            width: double.infinity,
                          ),
                        )
                      : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 32,
                              color: AppTheme.textMuted,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Tap to add image',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Save button ──
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _isEdit ? 'Update Post' : 'Publish Post',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Platform Chip ────────────────────────────────────────────────────────────

class _PlatformChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _PlatformChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.1) : AppTheme.cardAlt,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: selected ? color : Colors.grey),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? color : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
