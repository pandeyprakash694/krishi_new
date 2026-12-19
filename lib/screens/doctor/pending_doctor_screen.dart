import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:krishi_kranti/screens/farmer/tabs/doctors_list_tab.dart';

class PendingDoctorScreen extends StatelessWidget {
  const PendingDoctorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Embed the verified doctors directory. It provides its own Scaffold/AppBar.
          const Expanded(child: DoctorsListTab()),

          // Bottom persistent banner explaining pending status and providing logout
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.16),
              border: Border(top: BorderSide(color: Colors.orange.withValues(alpha: 0.28))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: Colors.deepOrange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Account pending approval. Browse our team meanwhile.',
                      style: TextStyle(
                        color: Colors.deepOrange,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.2,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Logout'),
                          content: const Text(
                            'Are you sure you want to logout?',
                          ),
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
                    icon: const Icon(
                      Icons.logout,
                      color: Colors.deepOrange,
                      size: 18,
                    ),
                    label: const Text(
                      'Logout',
                      style: TextStyle(
                        color: Colors.deepOrange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
