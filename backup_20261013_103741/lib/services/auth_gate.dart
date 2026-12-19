import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// 🔹 Import your screens using package import (recommended)
import 'package:krishi_kranti/screens/auth/login_screen.dart';
import 'package:krishi_kranti/screens/farmer/farmer_home_screen.dart';
import 'package:krishi_kranti/screens/doctor/doctor_home_screen.dart';
import 'package:krishi_kranti/screens/customer/customer_home_screen.dart';
import 'package:krishi_kranti/screens/admin/admin_home_screen.dart';

class AuthGate extends StatelessWidget {
  AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        // 🔄 Waiting for Firebase auth state
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // ❌ Not logged in → Go to Login
        if (!authSnapshot.hasData) {
          return LoginScreen();
        }

        final user = authSnapshot.data!;

        // ✅ Logged in → Fetch user role from Firestore
        return FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get(),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            // ❌ If Firestore user doc missing → Force logout
            if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
              FirebaseAuth.instance.signOut();
              return LoginScreen();
            }

            final data = userSnapshot.data!.data() as Map<String, dynamic>;

            final role = (data['role'] ?? "customer").toString().toLowerCase();

            final bool isVerified =
                data.containsKey('isVerified') &&
                data['isVerified'] == true; // STRICT boolean check

            switch (role) {
              case "farmer":
                return FarmerHomeScreen();

              case "doctor":
                if (!isVerified) {
                  return CustomerHomeScreen();
                }
                return DoctorHomeScreen();

              case "admin":
                return AdminHomeScreen();

              case "customer":
              default:
                return CustomerHomeScreen();
            }
          },
        );
      },
    );
  }
}
