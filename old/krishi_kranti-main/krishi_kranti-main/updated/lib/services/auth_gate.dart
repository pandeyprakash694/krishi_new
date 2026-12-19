import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../lib_old/screens/auth/login_screen.dart';
import '../../../lib_old/screens/farmer/farmer_home_screen.dart';
import '../../../lib_old/screens/doctor/doctor_home_screen.dart';
import '../../../lib_old/screens/customer/customer_home_screen.dart';
import '../../../lib_old/screens/admin/admin_home_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const _SplashScreen();
        }

        if (!authSnapshot.hasData) {
          return const LoginScreen();
        }

        final user = authSnapshot.data!;

        return FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get(),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const _SplashScreen();
            }

            // If user doc is missing, force logout
            if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
              FirebaseAuth.instance.signOut();
              return const LoginScreen();
            }

            final data = userSnapshot.data!.data() as Map<String, dynamic>;
            final role = (data['role'] ?? 'farmer').toString().toLowerCase();

            // FIX: was incorrectly checking data['isVerified'] — now correctly checks isApproved
            final bool isApproved = data['isApproved'] == true;

            switch (role) {
              case 'farmer':
                return const FarmerHomeScreen();
              case 'doctor':
                if (!isApproved) {
                  // Doctor pending approval → show customer screen with banner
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
          },
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.agriculture, size: 72, color: Color(0xFF9B111E)),
            SizedBox(height: 16),
            Text(
              'Krishi Kranti',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Color(0xFF9B111E),
                letterSpacing: 1,
              ),
            ),
            SizedBox(height: 32),
            CircularProgressIndicator(color: Color(0xFF9B111E)),
          ],
        ),
      ),
    );
  }
}
