import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import 'onesignal_service.dart';

class AuthService {
  final FirebaseAuth      _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db   = FirebaseFirestore.instance;

  User? get currentUser       => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Register a new user.
  /// [email] is the Firebase Auth login credential — always phone-derived.
  /// [contactEmail] is an optional real email stored in Firestore for contact.
  Future<void> register({
    required String   name,
    required String   phone,
    required String   address,
    required String   email,       // always phoneToEmail(phone)
    required String   password,
    required UserRole role,
    String            contactEmail = '', // optional real email, contact only
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email:    email,
      password: password,
    );
    final uid = credential.user!.uid;

    final userModel = UserModel(
      uid:      uid,
      name:     name,
      email:    email,
      phone:    phone,
      address:  address,
      role:     role,
      isApproved: role == UserRole.doctor ? false : true,
    );

    await _db.collection('users').doc(uid).set({
      ...userModel.toMap(),
      // Store contact email separately — never used for login
      if (contactEmail.isNotEmpty) 'contactEmail': contactEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await OneSignalService.instance.setExternalUserId(uid);
  }

  /// Login — always uses phone-derived email internally.
  Future<void> login({
    required String phone,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email:    phoneToEmail(phone),
      password: password,
    );
    await OneSignalService.instance
        .setExternalUserId(credential.user!.uid);
  }

  /// Logout — clears OneSignal device link.
  Future<void> logout() async {
    await OneSignalService.instance.clearExternalUserId();
    await _auth.signOut();
  }

  /// Fetch UserModel for the current user.
  Future<UserModel?> fetchCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _db.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromMap(doc.data()!);
  }

  /// Update Firestore user fields.
  Future<void> updateProfile({
    required String              uid,
    required Map<String, dynamic> data,
  }) async {
    await _db.collection('users').doc(uid).update(data);
  }

  /// Convert phone number to internal Firebase Auth email.
  /// This is the single source of truth — used in both login and register.
  static String phoneToEmail(String phone) => '$phone@krishi.app';
}
