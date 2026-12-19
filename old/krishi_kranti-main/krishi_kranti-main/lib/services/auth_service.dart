import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import 'onesignal_service.dart';
import 'package:flutter/material.dart';
import 'package:krishi_kranti/core/navigation.dart';
import 'package:krishi_kranti/services/auth_gate.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Register a new user.
  /// [email] is the Firebase Auth login credential — always phone-derived.
  /// [contactEmail] is an optional real email stored in Firestore for contact.
  Future<void> register({
    required String name,
    required String phone,
    required String address,
    required String email,
    required String password,
    required UserRole role,
    String farmerType = 'farmer',
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final uid = credential.user!.uid;

    final userModel = UserModel(
      uid: uid,
      name: name,
      email: email,
      phone: phone,
      address: address,
      farmerType: farmerType,
      role: role,
      isApproved: role == UserRole.doctor ? false : true,
    );

    await _db.collection('users').doc(uid).set({
      ...userModel.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    await OneSignalService.instance.setExternalUserId(uid);
  }

  /// Login — authenticates using the real email or fetching it via phone.
  Future<void> login({
    required String loginId, // Phone or Email
    required String password,
  }) async {
    String loginEmail = loginId;

    // Normalize phone-like inputs: strip non-digits and treat as phone when
    // there are 6+ digits (handles +91, spaces, dashes etc.). Try both the
    // original value and the digits-only form when querying Firestore.
    final digitsOnly = loginId.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length >= 6) {
      try {
        var query = await _db
            .collection('users')
            .where('phone', isEqualTo: loginId)
            .limit(1)
            .get();
        if (query.docs.isEmpty && digitsOnly != loginId) {
          query = await _db
              .collection('users')
              .where('phone', isEqualTo: digitsOnly)
              .limit(1)
              .get();
        }
        if (query.docs.isEmpty)
          throw FirebaseAuthException(code: 'user-not-found');
        loginEmail = (query.docs.first.data()['email'] ?? '').toString();
        if (loginEmail.isEmpty)
          throw FirebaseAuthException(code: 'user-not-found');
      } on FirebaseAuthException {
        rethrow;
      } on FirebaseException catch (e) {
        if (e.code == 'unavailable' || e.message?.contains('network') == true) {
          throw FirebaseAuthException(
            code: 'network-request-failed',
            message: e.message,
          );
        }
        throw FirebaseAuthException(code: 'user-not-found', message: e.message);
      }
    }

    final credential = await _auth.signInWithEmailAndPassword(
      email: loginEmail,
      password: password,
    );
    await OneSignalService.instance.setExternalUserId(credential.user!.uid);
  }

  /// Logout — clears OneSignal device link.
  Future<void> logout() async {
    await OneSignalService.instance.clearExternalUserId();
    await _auth.signOut();

    // Navigate to AuthGate (not LoginScreen directly) so the auth state
    // StreamBuilder stays in the widget tree for the next login attempt.
    try {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
    } catch (_) {
      // If navigator is not ready, ignore — AuthGate will show LoginScreen via auth state.
    }
  }

  /// Fetch UserModel for the current user.
  Future<UserModel?> fetchCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _db.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromMap(doc.data()!);
  }

  /// Triggers a standard Firebase password reset email using Email or Phone.
  Future<void> sendPasswordReset(String loginId) async {
    String resetEmail = loginId;

    // If phone-like input, try resolving to stored email (accepts +, spaces)
    final digitsOnly = loginId.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length >= 6) {
      try {
        var query = await _db
            .collection('users')
            .where('phone', isEqualTo: loginId)
            .limit(1)
            .get();
        if (query.docs.isEmpty && digitsOnly != loginId) {
          query = await _db
              .collection('users')
              .where('phone', isEqualTo: digitsOnly)
              .limit(1)
              .get();
        }
        if (query.docs.isEmpty)
          throw Exception('No account found for this number.');
        resetEmail = (query.docs.first.data()['email'] ?? '').toString().trim();
      } on FirebaseException catch (_) {
        throw Exception('No internet connection. Please try again later.');
      }
    }

    if (resetEmail.isEmpty ||
        resetEmail.endsWith('@krishi.app') ||
        !resetEmail.contains('@')) {
      throw Exception(
        'This account lacks a valid email. Please register properly.',
      );
    }
    await _auth.sendPasswordResetEmail(email: resetEmail);
  }

  /// Gets the real email dynamically to show in the success box
  Future<String?> getRealEmailForDialog(String loginId) async {
    if (loginId.contains('@')) return loginId;
    final digitsOnly = loginId.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length >= 6) {
      try {
        var query = await _db
            .collection('users')
            .where('phone', isEqualTo: loginId)
            .limit(1)
            .get();
        if (query.docs.isEmpty && digitsOnly != loginId) {
          query = await _db
              .collection('users')
              .where('phone', isEqualTo: digitsOnly)
              .limit(1)
              .get();
        }
        if (query.docs.isEmpty) return null;
        return (query.docs.first.data()['email'] ?? '').toString().trim();
      } on FirebaseException catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Update Firestore user fields.
  Future<void> updateProfile({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    await _db.collection('users').doc(uid).update(data);
  }
}
