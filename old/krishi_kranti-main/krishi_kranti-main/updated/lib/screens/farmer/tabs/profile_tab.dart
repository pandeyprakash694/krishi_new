import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../../lib_old/core/theme/app_theme.dart';

class FarmerProfileTab extends StatefulWidget {
  const FarmerProfileTab({super.key});

  @override
  State<FarmerProfileTab> createState() => _FarmerProfileTabState();
}

class _FarmerProfileTabState extends State<FarmerProfileTab> {
  final _uid = FirebaseAuth.instance.currentUser!.uid;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  bool _isEditing = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
      });
      setState(() => _isEditing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated!'),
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
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snap.data!.data() as Map<String, dynamic>? ?? {};

        // Pre-fill controllers when not editing
        if (!_isEditing) {
          _nameController.text = data['name'] ?? '';
          _phoneController.text = data['phone'] ?? '';
          _addressController.text = data['address'] ?? '';
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // ── Avatar ────────────────────────────────────────
              const SizedBox(height: 12),
              CircleAvatar(
                radius: 44,
                backgroundColor: AppTheme.primary.withOpacity(0.15),
                child: Text(
                  (data['name'] ?? 'F').substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                data['name'] ?? 'Farmer',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Farmer',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // ── Profile Card ──────────────────────────────────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Profile Details',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              if (_isEditing) {
                                _saveChanges();
                              } else {
                                setState(() => _isEditing = true);
                              }
                            },
                            icon: Icon(
                              _isEditing
                                  ? Icons.save_outlined
                                  : Icons.edit_outlined,
                              size: 16,
                            ),
                            label: Text(_isEditing ? 'Save' : 'Edit'),
                          ),
                        ],
                      ),
                      const Divider(),
                      const SizedBox(height: 8),

                      _profileField(
                        'Full Name',
                        _nameController,
                        Icons.person_outline,
                        _isEditing,
                      ),
                      _profileField(
                        'Phone Number',
                        _phoneController,
                        Icons.phone_outlined,
                        _isEditing,
                      ),
                      _profileField(
                        'Address / Village',
                        _addressController,
                        Icons.location_on_outlined,
                        _isEditing,
                      ),

                      // Read-only email
                      _readOnlyField(
                        'Email',
                        data['email'] ?? '—',
                        Icons.email_outlined,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ── Logout ────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Logout'),
                        content: const Text('Are you sure you want to logout?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Logout'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await FirebaseAuth.instance.signOut();
                    }
                  },
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text(
                    'Logout',
                    style: TextStyle(color: Colors.red),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _profileField(
    String label,
    TextEditingController controller,
    IconData icon,
    bool editable,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        readOnly: !editable,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          filled: editable,
          fillColor: editable ? Colors.white : Colors.transparent,
          border: editable ? const OutlineInputBorder() : InputBorder.none,
          enabledBorder: editable
              ? const OutlineInputBorder()
              : InputBorder.none,
        ),
        style: TextStyle(
          color: editable ? AppTheme.textDark : AppTheme.textMuted,
        ),
      ),
    );
  }

  Widget _readOnlyField(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        leading: Icon(icon, color: AppTheme.primary),
        title: Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            color: AppTheme.textDark,
            fontWeight: FontWeight.w500,
          ),
        ),
        contentPadding: EdgeInsets.zero,
        dense: true,
      ),
    );
  }
}
