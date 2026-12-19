import 'package:flutter/material.dart';

/// Temporary placeholder — OTP flow now redirects via AuthGate.
/// This file is kept only for build compatibility.
class PlaceholderHomeScreen extends StatelessWidget {
  const PlaceholderHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
