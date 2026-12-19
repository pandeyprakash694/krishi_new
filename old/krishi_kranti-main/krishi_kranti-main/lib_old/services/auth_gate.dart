import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../screens/auth/login_screen.dart';
import '../screens/farmer/farmer_home_screen.dart';
import '../screens/doctor/doctor_home_screen.dart';
import '../screens/customer/customer_home_screen.dart';
import '../screens/admin/admin_home_screen.dart';
import 'in_app_notification_service.dart';

// ── Simple in-memory role cache ───────────────────────────────────────────────
// Stores the user's role after first fetch so subsequent app opens
// don't wait for Firestore — role is served instantly from memory.

class _UserCache {
  _UserCache._();
  static final _UserCache instance = _UserCache._();

  String? uid;
  String? role;
  bool? isApproved;

  void set(String uid, String role, bool isApproved) {
    this.uid = uid;
    this.role = role;
    this.isApproved = isApproved;
  }

  bool get isValid => uid != null && role != null;

  void clear() {
    uid = null;
    role = null;
    isApproved = null;
  }
}

// ── Auth Gate ─────────────────────────────────────────────────────────────────

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnap) {
        // Still connecting to Firebase Auth
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const _SplashScreen();
        }

        // Logged out
        if (!authSnap.hasData) {
          InAppNotificationService.instance.stop();
          _UserCache.instance.clear();
          return const LoginScreen();
        }

        final user = authSnap.data!;
        final cache = _UserCache.instance;

        // ── Fast path: role already cached ───────────────────
        // Skip Firestore entirely if we already know the role
        if (cache.isValid && cache.uid == user.uid) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            InAppNotificationService.instance.start(context);
          });
          return _buildHome(cache.role!, cache.isApproved ?? false);
        }

        // ── Slow path: fetch role from Firestore ──────────────
        // Uses snapshots() instead of get() so it uses Firestore
        // offline cache when available — much faster on repeat opens
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, userSnap) {
            // Show splash only on very first load
            if (!userSnap.hasData) {
              return const _SplashScreen();
            }

            if (!userSnap.data!.exists) {
              FirebaseAuth.instance.signOut();
              return const LoginScreen();
            }

            final data = userSnap.data!.data() as Map<String, dynamic>;
            final role = (data['role'] ?? 'farmer').toString().toLowerCase();
            final isApproved = data['isApproved'] == true;

            // Cache for next time
            _UserCache.instance.set(user.uid, role, isApproved);

            WidgetsBinding.instance.addPostFrameCallback((_) {
              InAppNotificationService.instance.start(context);
            });

            return _buildHome(role, isApproved);
          },
        );
      },
    );
  }

  Widget _buildHome(String role, bool isApproved) {
    switch (role) {
      case 'farmer':
        return const FarmerHomeScreen();
      case 'doctor':
        if (!isApproved) {
          return const CustomerHomeScreen(showPendingBanner: true);
        }
        return const DoctorHomeScreen();
      case 'admin':
        return const AdminHomeScreen();
      case 'buyer':
      case 'customer':
      default:
        return const CustomerHomeScreen();
    }
  }
}

// ── Splash Screen ─────────────────────────────────────────────────────────────

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/images/logo.png', width: 100, height: 100),
            const SizedBox(height: 16),
            const Text(
              'Krishi Kranti',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Color(0xFF5B2C8D),
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 32),
            const CircularProgressIndicator(color: Color(0xFF5B2C8D)),
          ],
        ),
      ),
    );
  }
}
