enum UserRole { farmer, doctor, buyer, admin }

class UserModel {
  final String uid;
  final String name;
  final String email;
  final UserRole role;
  final bool isVerified;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.isVerified = false,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid'],
      name: data['name'],
      email: data['email'],
      role: UserRole.values.firstWhere((e) => e.name == data['role']),
      isVerified: data['isVerified'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role.name,
      'isVerified': isVerified,
    };
  }
}
