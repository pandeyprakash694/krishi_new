import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Register a new user with email/password and save their profile to Firestore.
  Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    required UserRole role,
    String address = '',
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
      role: role,
      // Doctors require admin approval; everyone else is auto-approved.
      isApproved: role == UserRole.doctor ? false : true,
    );

    await _db.collection('users').doc(uid).set({
      ...userModel.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Sign in with email (or phone-derived email) and password.
  Future<void> login({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Sign out the current user.
  Future<void> logout() async {
    await _auth.signOut();
  }

  /// Fetch the UserModel for the currently logged-in user.
  Future<UserModel?> fetchCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await _db.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;

    return UserModel.fromMap(doc.data()!);
  }

  /// Update user profile fields in Firestore.
  Future<void> updateProfile({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    await _db.collection('users').doc(uid).update(data);
  }

  /// Convert a bare phone number to an internal email address.
  static String phoneToEmail(String phone) => '$phone@krishi.app';
}
