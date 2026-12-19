import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/models/user_model.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _nmcController = TextEditingController();

  UserRole _selectedRole = UserRole.farmer;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _nmcController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final uid = user.uid;
      final email = user.email ?? '';

      bool isApproved = _selectedRole == UserRole.doctor ? false : true;
      String role = _selectedRole.name;

      if (email.isNotEmpty) {
        final invSnap = await FirebaseFirestore.instance
            .collection('doctor_invitations')
            .where('email', isEqualTo: email.toLowerCase())
            .where('isUsed', isEqualTo: false)
            .limit(1)
            .get();

        if (invSnap.docs.isNotEmpty) {
          isApproved = true;
          role = 'doctor';

          await FirebaseFirestore.instance
              .collection('doctor_invitations')
              .doc(invSnap.docs.first.id)
              .update({'isUsed': true, 'registeredUid': uid});
        }
      }

      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'name': _nameController.text.trim(),
        'phone': user.phoneNumber ?? '',
        'email': email,
        'address': _addressController.text.trim(),
        'nvcNumber': _selectedRole == UserRole.doctor
            ? _nmcController.text.trim()
            : '',
        'nmcNumber': _selectedRole == UserRole.doctor
            ? _nmcController.text.trim()
            : '',
        'role': role,
        'isApproved': isApproved,
        'isBanned': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      // AuthGate will now route to the correct screen
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _roleOption(UserRole role, String label, IconData icon) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primary : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppTheme.primary : Colors.grey.shade300,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.white : AppTheme.textMuted,
                size: 26,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppTheme.textDark,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complete Your Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Almost there! Tell us about yourself.',
                style: TextStyle(fontSize: 16, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 24),

              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),

              const SizedBox(height: 14),

              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Village / District (optional)',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'I am a...',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _roleOption(UserRole.farmer, 'Farmer', Icons.agriculture),
                  const SizedBox(width: 8),
                  _roleOption(
                    UserRole.doctor,
                    'Doctor',
                    Icons.medical_services_outlined,
                  ),
                  const SizedBox(width: 8),
                  _roleOption(
                    UserRole.buyer,
                    'Buyer',
                    Icons.shopping_bag_outlined,
                  ),
                ],
              ),

              if (_selectedRole == UserRole.doctor) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nmcController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'NVC Number *',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (v) {
                    if (_selectedRole != UserRole.doctor) return null;
                    if (v == null || v.trim().isEmpty) {
                      return 'NVC number is required for doctor registration';
                    }
                    return null;
                  },
                ),
              ],

              const SizedBox(height: 36),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: _saveProfile,
                        child: const Text(
                          'Save & Continue',
                          style: TextStyle(fontSize: 16),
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
