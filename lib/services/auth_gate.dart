import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krishi_kranti/services/auth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';

import 'package:krishi_kranti/screens/auth/login_screen.dart';
import 'package:krishi_kranti/screens/farmer/farmer_home_screen.dart';
import 'package:krishi_kranti/screens/doctor/doctor_home_screen.dart';
import 'package:krishi_kranti/screens/doctor/pending_doctor_screen.dart';
import 'package:krishi_kranti/screens/admin/admin_home_screen_v2.dart';
import 'package:krishi_kranti/screens/auth/register_screen.dart';
import 'package:krishi_kranti/services/in_app_notification_service.dart';

// ── Simple in-memory role cache ───────────────────────────────────────────────
// Stores the user's role after first fetch so subsequent app opens
// don't wait for Firestore — role is served instantly from memory.

class _UserCache {
  _UserCache._();
  static final _UserCache instance = _UserCache._();

  String? uid;
  String? role;
  bool? isApproved;

  bool? isBanned;

  void set(String uid, String role, bool isApproved, bool isBanned) {
    this.uid = uid;
    this.role = role;
    this.isApproved = isApproved;
    this.isBanned = isBanned;
  }

  bool get isValid => uid != null && role != null;

  void clear() {
    uid = null;
    role = null;
    isApproved = null;
    isBanned = null;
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
          if (cache.isBanned == true) {
            return const _BannedScreen();
          }
          return _buildHome(cache.role!, cache.isApproved ?? false);
        }

        // ── Slow path: fetch role from Firestore (single read, not a stream) ──
        // Uses get() with cache-first strategy so repeat app opens are free.
        return StatefulBuilder(
          builder: (context, retryState) => FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 8)),
            builder: (context, userSnap) {
              // Show splash only on very first load
              if (!userSnap.hasData) {
                if (userSnap.hasError) {
                  return _StartupErrorScreen(onRetry: () => retryState(() {}));
                }
                return const _SplashScreen();
              }

              if (userSnap.hasError || !userSnap.data!.exists) {
                AuthService().logout();
                return const LoginScreen();
              }

              final data = userSnap.data!.data() as Map<String, dynamic>;
              final role = (data['role'] ?? 'farmer').toString().toLowerCase();
              final isApproved = data['isApproved'] == true;
              final isBanned = data['isBanned'] == true;
              final status = (data['status'] ?? '').toString();

              // Doctor was rejected — show rejection screen so they can re-register
              if (role == 'doctor' && status == 'rejected') {
                return const _RejectedDoctorScreen();
              }

              // Cache for next time (fast path will serve from here)
              _UserCache.instance.set(user.uid, role, isApproved, isBanned);

              if (isBanned) {
                return const _BannedScreen();
              }

              return _buildHome(role, isApproved);
            },
          ),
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
          return const PendingDoctorScreen();
        }
        return const DoctorHomeScreen();
      case 'admin':
        return const AdminHomeScreenV2();
      case 'buyer':
      case 'customer':
      default:
        return const FarmerHomeScreen();
    }
  }
}

// ── Customer Coming Soon Screen ───────────────────────────────────────────────
// Zero Firestore reads — fully static screen.

class _CustomerComingSoonScreen extends StatelessWidget {
  const _CustomerComingSoonScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryDark,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                  child: const Icon(
                    Icons.store_outlined,
                    size: 52,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 32),
                const Text(
                  'Krishi Kranti',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade300, width: 1),
                  ),
                  child: const Text(
                    'ग्राहक पोर्टल शीघ्र आउँदैछ',
                    style: TextStyle(
                      color: Colors.amber,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Customer panel coming soon.\nStay tuned for updates!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 48),
                OutlinedButton.icon(
                  onPressed: () async {
                    await AuthService().logout();
                  },
                  icon: const Icon(Icons.logout, color: Colors.white70),
                  label: const Text(
                    'Logout',
                    style: TextStyle(color: Colors.white70),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.3)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Splash Screen ─────────────────────────────────────────────────────────────

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryDark,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.1),
              ),
              child: Image.asset(
                'assets/images/logo.png',
                width: 100,
                height: 100,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Krishi Kranti',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'कृषि क्रान्ति',
              style: TextStyle(
                fontSize: 16,
                color: AppTheme.accent.withOpacity(0.8),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 32),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                color: AppTheme.accent,
                strokeWidth: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const _StartupErrorScreen({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryDark,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: Colors.white,
                size: 56,
              ),
              const SizedBox(height: 20),
              const Text(
                'Connection is taking too long',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Check your internet connection and try again.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Banned Screen ─────────────────────────────────────────────────────────────

class _BannedScreen extends StatelessWidget {
  const _BannedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.card,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.block, color: Colors.red, size: 80),
              const SizedBox(height: 16),
              const Text(
                'Account Banned',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Your account has been restricted by the administrator. '
                'Please contact support if you believe this is a mistake.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: AppTheme.textDark),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () async => await AuthService().logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: AppTheme.onPrimary,
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Rejected Doctor Screen ────────────────────────────────────────────────────

class _RejectedDoctorScreen extends StatelessWidget {
  const _RejectedDoctorScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.card,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.red.withValues(alpha: 0.16),
                ),
                child: Icon(
                  Icons.cancel_outlined,
                  color: Colors.red.shade600,
                  size: 52,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Application Not Approved',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'तपाईंको डाक्टर दर्ता स्वीकृत भएन।\nकृपया सही जानकारी सहित पुनः दर्ता गर्नुहोस्।',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: AppTheme.textDark,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your doctor application was not approved. '
                'Please re-register with correct and complete details.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade500,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 36),
              ElevatedButton.icon(
                onPressed: () async {
                  // Sign out and navigate to register screen
                  await AuthService().logout();
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      (_) => false,
                    );
                  }
                },
                icon: const Icon(Icons.app_registration),
                label: const Text('Re-Register'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: AppTheme.onPrimary,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async => await AuthService().logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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
