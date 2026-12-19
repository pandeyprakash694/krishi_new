import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/screens/admin/admin_products_tab.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';

class FarmerMarketTab extends StatefulWidget {
  const FarmerMarketTab({super.key});

  @override
  State<FarmerMarketTab> createState() => _FarmerMarketTabState();
}

class _FarmerMarketTabState extends State<FarmerMarketTab> {
  // null = show dashboard, non-null = show filtered marketplace
  String? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    if (_selectedCategory == null) {
      // ── Dashboard view ──────────────────────────────────────────────────────
      return CustomerDashboardWidget(
        onCategoryTap: (cat) => setState(() => _selectedCategory = cat),
      );
    }

    // ── Filtered marketplace view ─────────────────────────────────────────────
    return _FilteredMarketplace(
      initialCategory: _selectedCategory!,
      onBack: () => setState(() => _selectedCategory = null),
    );
  }
}

// ── Filtered Marketplace ──────────────────────────────────────────────────────

class _FilteredMarketplace extends StatefulWidget {
  final String initialCategory;
  final VoidCallback onBack;

  const _FilteredMarketplace({
    required this.initialCategory,
    required this.onBack,
  });

  @override
  State<_FilteredMarketplace> createState() => _FilteredMarketplaceState();
}

class _FilteredMarketplaceState extends State<_FilteredMarketplace> {
  late String _selectedCategory;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _searchQuery = value.toLowerCase());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Top bar with back button ──────────────────────────────────────────
        Container(
          color: AppTheme.primary,
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 4,
            bottom: 8,
            left: 4,
            right: 12,
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: widget.onBack,
              ),
              Expanded(
                child: Text(
                  _selectedCategory,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),

        // ── Search ─────────────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search in $_selectedCategory...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        // ── Category chips ──────────────────────────────────────────────────
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            children: [
              _chip('All'),
              ...kProductCategories.map((c) => _chip(c['name'] as String)),
            ],
          ),
        ),

        // ── Product grid ────────────────────────────────────────────────────
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _selectedCategory == 'All'
                ? FirebaseFirestore.instance
                      .collection('products')
                      .where('available', isEqualTo: true)
                      .snapshots()
                : FirebaseFirestore.instance
                      .collection('products')
                      .where('available', isEqualTo: true)
                      .where('category', isEqualTo: _selectedCategory)
                      .snapshots(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              var products = snap.data?.docs ?? [];
              if (_searchQuery.isNotEmpty) {
                products = products.where((d) {
                  final data = d.data() as Map<String, dynamic>;
                  return (data['name'] ?? '').toString().toLowerCase().contains(
                    _searchQuery,
                  );
                }).toList();
              }

              if (products.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off_outlined,
                        size: 64,
                        color: AppTheme.textMuted.withOpacity(0.4),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _searchQuery.isNotEmpty
                            ? 'No results for "$_searchQuery"'
                            : 'No products in this category yet',
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                );
              }

              return GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.82,
                ),
                itemCount: products.length,
                itemBuilder: (ctx, i) {
                  final d = products[i].data() as Map<String, dynamic>;
                  return _productCard(ctx, d);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _chip(String label) {
    final selected = _selectedCategory == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _selectedCategory = label),
        selectedColor: AppTheme.primary,
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppTheme.textMuted,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          fontSize: 12,
        ),
        backgroundColor: Colors.grey.shade100,
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
    );
  }

  Widget _productCard(BuildContext context, Map<String, dynamic> data) {
    final catData = kProductCategories.firstWhere(
      (c) => c['name'] == data['category'],
      orElse: () => kProductCategories.last,
    );
    final color = catData['color'] as Color;

    return GestureDetector(
      onTap: () => _showDetail(context, data),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.08),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                ),
                child: (data['imageBase64'] as String?) != null
                    ? ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                        child: Image.memory(
                          base64Decode(data['imageBase64'] as String),
                          fit: BoxFit.cover,
                        ),
                      )
                    : Center(
                        child: Icon(
                          catData['icon'] as IconData,
                          color: color,
                          size: 40,
                        ),
                      ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      data['name'] ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Rs. ${data['price']} / ${data['unit']}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context, Map<String, dynamic> data) {
    final catData = kProductCategories.firstWhere(
      (c) => c['name'] == data['category'],
      orElse: () => kProductCategories.last,
    );
    final color = catData['color'] as Color;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        builder: (_, ctrl) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: ListView(
            controller: ctrl,
            padding: const EdgeInsets.all(20),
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
              if ((data['imageBase64'] as String?) != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    base64Decode(data['imageBase64'] as String),
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                data['name'] ?? '',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Rs. ${data['price']} / ${data['unit']}',
                style: TextStyle(
                  fontSize: 16,
                  color: AppTheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Chip(
                label: Text(data['category'] ?? ''),
                backgroundColor: color.withOpacity(0.1),
                labelStyle: TextStyle(color: color),
              ),
              if ((data['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  data['description'] as String,
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
