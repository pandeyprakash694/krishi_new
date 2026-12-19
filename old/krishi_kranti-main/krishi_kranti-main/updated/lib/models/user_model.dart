enum UserRole { farmer, doctor, buyer, admin }

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String address;
  final UserRole role;
  final bool isApproved;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.address = '',
    required this.role,
    this.isApproved = false,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    UserRole parsedRole = UserRole.farmer;
    try {
      parsedRole = UserRole.values.firstWhere(
        (e) => e.name == (data['role'] ?? 'farmer').toString().toLowerCase(),
      );
    } catch (_) {}

    return UserModel(
      uid: data['uid'] ?? '',
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      phone: data['phone'] ?? '',
      address: data['address'] ?? '',
      role: parsedRole,
      isApproved: data['isApproved'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'role': role.name,
      'isApproved': isApproved,
    };
  }

  UserModel copyWith({
    String? name,
    String? phone,
    String? address,
    bool? isApproved,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      role: role,
      isApproved: isApproved ?? this.isApproved,
    );
  }
}
