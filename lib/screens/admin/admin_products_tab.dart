import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/widgets/firestore_load_state.dart';
import 'package:krishi_kranti/services/firestore_stream_timeout.dart';

// ── Categories ────────────────────────────────────────────────────────────────

const List<Map<String, dynamic>> kProductCategories = [
  {
    'name': 'Vegetables',
    'icon': Icons.eco_outlined,
    'color': Color(0xFF16A34A),
  },
  {'name': 'Fruits', 'icon': Icons.apple_outlined, 'color': Color(0xFFDC2626)},
  {
    'name': 'Grains & Rice',
    'icon': Icons.grain_outlined,
    'color': Color(0xFFD97706),
  },
  {
    'name': 'Dairy & Eggs',
    'icon': Icons.egg_outlined,
    'color': Color(0xFFF59E0B),
  },
  {'name': 'Spices', 'icon': Icons.spa_outlined, 'color': Color(0xFF7C3AED)},
  {
    'name': 'Pulses',
    'icon': Icons.local_dining_outlined,
    'color': Color(0xFF92400E),
  },
  {'name': 'Herbs', 'icon': Icons.grass_outlined, 'color': Color(0xFF065F46)},
  {
    'name': 'Other',
    'icon': Icons.category_outlined,
    'color': Color(0xFF6B7280),
  },
];

const List<String> kUnits = [
  'kg',
  'g',
  'litre',
  'piece',
  'dozen',
  'bundle',
  'quintal',
];

// ── Admin Products Tab ────────────────────────────────────────────────────────

class AdminProductsTab extends StatefulWidget {
  const AdminProductsTab({super.key});

  @override
  State<AdminProductsTab> createState() => _AdminProductsTabState();
}

class _AdminProductsTabState extends State<AdminProductsTab> {
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Category filter strip
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              _filterChip('All'),
              ...kProductCategories.map(
                (c) => _filterChip(c['name'] as String),
              ),
            ],
          ),
        ),

        // Product list
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            // No orderBy — avoids composite index requirement
            // Sorted in Dart below instead
            stream: _selectedCategory == 'All'
                ? firestoreStreamWithTimeout(
                    FirebaseFirestore.instance
                        .collection('products')
                        .snapshots(),
                  )
                : firestoreStreamWithTimeout(
                    FirebaseFirestore.instance
                        .collection('products')
                        .where('category', isEqualTo: _selectedCategory)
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
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.storefront_outlined,
                        size: 64,
                        color: AppTheme.textMuted.withOpacity(0.4),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No products yet',
                        style: TextStyle(
                          fontSize: 16,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tap + to add your first product',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Sort newest first in Dart
              final sorted = docs.toList()
                ..sort((a, b) {
                  final aTime = (a.data() as Map)['createdAt'] as Timestamp?;
                  final bTime = (b.data() as Map)['createdAt'] as Timestamp?;
                  if (aTime == null && bTime == null) return 0;
                  if (aTime == null) return 1;
                  if (bTime == null) return -1;
                  return bTime.compareTo(aTime);
                });

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: sorted.length,
                itemBuilder: (context, i) {
                  final data = sorted[i].data() as Map<String, dynamic>;
                  return _productCard(data, sorted[i].id);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label) {
    final selected = _selectedCategory == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: selected ? Colors.white : AppTheme.textDark,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        selected: selected,
        onSelected: (_) => setState(() => _selectedCategory = label),
        selectedColor: AppTheme.primary,
        backgroundColor: AppTheme.card,
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> data, String docId) {
    final category = data['category'] ?? 'Other';
    final catData = kProductCategories.firstWhere(
      (c) => c['name'] == category,
      orElse: () => kProductCategories.last,
    );
    final color = catData['color'] as Color;
    final isAvailable = data['available'] ?? true;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product image or icon
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: (data['imageBase64'] as String?) != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        base64Decode(data['imageBase64'] as String),
                        fit: BoxFit.cover,
                      ),
                    )
                  : Icon(catData['icon'] as IconData, color: color, size: 30),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          data['name'] ?? '',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isAvailable
                              ? Colors.green.withValues(alpha: 0.16)
                              : Colors.red.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isAvailable ? 'Available' : 'Out of Stock',
                          style: TextStyle(
                            fontSize: 11,
                            color: isAvailable
                                ? Colors.green.shade700
                                : Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    category,
                    style: TextStyle(
                      fontSize: 12,
                      color: color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        'Rs. ${data['price'] ?? 0}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                      Text(
                        ' / ${data['unit'] ?? 'kg'}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  if ((data['description'] ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        data['description'],
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),

            // Actions
            Column(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                  onPressed: () =>
                      _showProductDialog(docId: docId, existing: data),
                  tooltip: 'Edit',
                ),
                IconButton(
                  icon: Icon(
                    isAvailable
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                  onPressed: () => _toggleAvailability(docId, isAvailable),
                  tooltip: isAvailable ? 'Mark unavailable' : 'Mark available',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  onPressed: () => _deleteProduct(docId, data['name'] ?? ''),
                  tooltip: 'Delete',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Actions ──────────────────────────────────────────────────────────────────

  Future<void> _toggleAvailability(String docId, bool current) async {
    await FirebaseFirestore.instance.collection('products').doc(docId).update({
      'available': !current,
    });
  }

  Future<void> _deleteProduct(String docId, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Delete "$name"? This cannot be undone.'),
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
    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('products')
          .doc(docId)
          .delete();
    }
  }

  void _showProductDialog({String? docId, Map<String, dynamic>? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductFormSheet(docId: docId, existing: existing),
    );
  }
}

// ── Product Form Sheet ────────────────────────────────────────────────────────

class ProductFormSheet extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? existing;

  const ProductFormSheet({super.key, this.docId, this.existing});

  @override
  State<ProductFormSheet> createState() => ProductFormSheetState();
}

class ProductFormSheetState extends State<ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _selectedCategory = 'Vegetables';
  String _selectedUnit = 'kg';
  bool _available = true;
  bool _isSaving = false;
  String? _imageBase64;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _nameCtrl.text = e['name'] ?? '';
      _priceCtrl.text = e['price']?.toString() ?? '';
      _descCtrl.text = e['description'] ?? '';
      _selectedCategory = e['category'] ?? 'Vegetables';
      _selectedUnit = e['unit'] ?? 'kg';
      _available = e['available'] ?? true;
      _imageBase64 = e['imageBase64'];
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 600,
      maxHeight: 600,
    );
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    setState(() => _imageBase64 = base64Encode(bytes));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final data = {
        'name': _nameCtrl.text.trim(),
        'category': _selectedCategory,
        'price': double.tryParse(_priceCtrl.text.trim()) ?? 0,
        'unit': _selectedUnit,
        'description': _descCtrl.text.trim(),
        'available': _available,
        if (_imageBase64 != null) 'imageBase64': _imageBase64,
      };

      if (widget.docId != null) {
        await FirebaseFirestore.instance
            .collection('products')
            .doc(widget.docId!)
            .update(data);
      } else {
        await FirebaseFirestore.instance.collection('products').add({
          ...data,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      if (mounted) Navigator.pop(context);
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
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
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
                widget.docId == null ? 'Add Product' : 'Edit Product',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),

              // Image picker
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  width: double.infinity,
                  height: 140,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primary.withOpacity(0.2),
                    ),
                  ),
                  child: _imageBase64 != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            base64Decode(_imageBase64!),
                            fit: BoxFit.cover,
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 36,
                              color: AppTheme.primary.withOpacity(0.5),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap to add product photo',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.primary.withOpacity(0.6),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // Name
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Product Name *',
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 14),

              // Category
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category *',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: kProductCategories
                    .map(
                      (c) => DropdownMenuItem(
                        value: c['name'] as String,
                        child: Row(
                          children: [
                            Icon(
                              c['icon'] as IconData,
                              size: 18,
                              color: c['color'] as Color,
                            ),
                            const SizedBox(width: 8),
                            Text(c['name'] as String),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedCategory = v!),
              ),
              const SizedBox(height: 14),

              // Price + Unit
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price (Rs.) *',
                        prefixIcon: Icon(Icons.currency_rupee_outlined),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Price required';
                        }
                        if (double.tryParse(v.trim()) == null) {
                          return 'Enter valid number';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedUnit,
                      decoration: const InputDecoration(labelText: 'Unit'),
                      items: kUnits
                          .map(
                            (u) => DropdownMenuItem(value: u, child: Text(u)),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _selectedUnit = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Description
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 14),

              // Available toggle
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Mark as Available',
                    style: TextStyle(fontSize: 14),
                  ),
                  const Spacer(),
                  Switch(
                    value: _available,
                    onChanged: (v) => setState(() => _available = v),
                    activeColor: AppTheme.accent,
                  ),
                ],
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.docId == null ? 'Add Product' : 'Save Changes',
                          style: const TextStyle(fontSize: 16),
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
