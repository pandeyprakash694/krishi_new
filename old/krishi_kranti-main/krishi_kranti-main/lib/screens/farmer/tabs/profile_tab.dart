import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';

class FarmerProfileTab extends StatefulWidget {
  const FarmerProfileTab({super.key});

  @override
  State<FarmerProfileTab> createState() => _FarmerProfileTabState();
}

class _FarmerProfileTabState extends State<FarmerProfileTab> {
  final _uid = FirebaseAuth.instance.currentUser!.uid;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _picker = ImagePicker();

  bool _isEditing = false;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  bool _isLoadingProfile = true;
  Map<String, dynamic> _profileData = {};

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoadingProfile = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .get(const GetOptions(source: Source.serverAndCache));

      if (!mounted) return;
      final data = snap.data() ?? <String, dynamic>{};
      setState(() {
        _profileData = data;
        _nameController.text = data['name'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _emailController.text = data['email'] ?? '';
        _addressController.text = data['address'] ?? '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _profileData = {};
      });
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  String _profileTagText(Map<String, dynamic> data) {
    final farmerType = (data['farmerType'] ?? 'farmer')
        .toString()
        .toLowerCase();
    if (farmerType == 'technician') {
      return 'Farmer/Technician (Technician)';
    }
    return 'Farmer/Technician (Farmer)';
  }

  // ── Photo upload ─────────────────────────────────────────────────────────────

  Future<void> _pickAndUploadPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 400,
      maxHeight: 400,
    );
    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await File(picked.path).readAsBytes();
      final base64Photo = base64Encode(bytes);

      await FirebaseFirestore.instance.collection('users').doc(_uid).update({
        'photoBase64': base64Photo,
      });
      await _loadProfile();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile photo updated!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Photo upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Photo'),
        content: const Text('Remove your profile photo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).update({
        'photoBase64': FieldValue.delete(),
      });
      await _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ── Save fields ──────────────────────────────────────────────────────────────

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
      });
      await _loadProfile();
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

  // ── Avatar with camera button ─────────────────────────────────────────────────

  Widget _buildAvatar(Map<String, dynamic> data) {
    final photoBase64 = data['photoBase64'] as String?;
    final initial = (data['name'] ?? 'F').substring(0, 1).toUpperCase();

    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppTheme.primary.withOpacity(0.3),
              width: 3,
            ),
          ),
          child: ClipOval(
            child: photoBase64 != null
                ? Image.memory(
                    base64Decode(photoBase64),
                    fit: BoxFit.cover,
                    width: 96,
                    height: 96,
                  )
                : Container(
                    color: AppTheme.primary.withOpacity(0.12),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
          ),
        ),
        GestureDetector(
          onTap: _isUploadingPhoto ? null : _pickAndUploadPhoto,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: _isUploadingPhoto
                ? const Padding(
                    padding: EdgeInsets.all(6),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(
                    Icons.camera_alt_outlined,
                    color: Colors.white,
                    size: 16,
                  ),
          ),
        ),
      ],
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile) {
      return const Center(child: CircularProgressIndicator());
    }

    final data = _profileData;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 12),

          _buildAvatar(data),

          if (data['photoBase64'] != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _removePhoto,
              icon: const Icon(
                Icons.delete_outline,
                size: 14,
                color: Colors.red,
              ),
              label: const Text(
                'Remove photo',
                style: TextStyle(fontSize: 12, color: Colors.red),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              ),
            ),
          ],

          const SizedBox(height: 10),
          Text(
            data['name'] ?? 'Farmer/Technician',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _profileTagText(data),
              style: TextStyle(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),

          const SizedBox(height: 28),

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
                      IconButton(
                        onPressed: _loadProfile,
                        icon: const Icon(Icons.refresh_outlined, size: 18),
                        tooltip: 'Refresh profile data',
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
                    'Email Address',
                    _emailController,
                    Icons.email_outlined,
                    false,
                  ),
                  _profileField(
                    'Village / District',
                    _addressController,
                    Icons.location_on_outlined,
                    _isEditing,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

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
                  await AuthService().logout();
                }
              },
              icon: const Icon(Icons.logout, color: Colors.red),
              label: const Text('Logout', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red),
              ),
            ),
          ),
        ],
      ),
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
          prefixIcon: Icon(
            icon,
            color: editable ? AppTheme.primary : AppTheme.textMuted,
          ),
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
}
