import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 🔹 Get current user
  User? get currentUser => _auth.currentUser;

  // 🔹 Auth state changes stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // 🔹 Register user
  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user!;

    final userModel = UserModel(
      uid: user.uid,
      name: name,
      email: email,
      role: role,
      isVerified: role == UserRole.doctor ? false : true,
    );

    await _firestore.collection('users').doc(user.uid).set(userModel.toMap());
  }

  // 🔹 Login
  Future<void> login({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  // 🔹 Logout
  Future<void> logout() async {
    await _auth.signOut();
  }
}
