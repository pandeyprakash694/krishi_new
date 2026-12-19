enum UserRole { farmer, doctor, buyer, admin }

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String farmerType; // farmer | technician
  final UserRole role;
  final bool isApproved;
  final bool isOnline;
  final String expertise;
  final String experience;
  final String nmcNumber;
  final List<String> categories; // e.g. ['livestock', 'pet']
  final List<String> subSpecializations; // e.g. ['cattle', 'buffalo', 'dog']

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.address = '',
    this.farmerType = 'farmer',
    required this.role,
    this.isApproved = false,
    this.isOnline = false,
    this.expertise = '',
    this.experience = '',
    this.nmcNumber = '',
    this.categories = const [],
    this.subSpecializations = const [],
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
      farmerType: (data['farmerType'] ?? 'farmer').toString().toLowerCase(),
      role: parsedRole,
      isApproved: data['isApproved'] == true,
      isOnline: data['isOnline'] == true,
      expertise: data['expertise'] ?? '',
      experience: data['experience'] ?? '',
      nmcNumber: (data['nvcNumber'] ?? data['nmcNumber'] ?? '').toString(),
      categories: List<String>.from(data['categories'] ?? []),
      subSpecializations: List<String>.from(data['subSpecializations'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'farmerType': farmerType,
      'role': role.name,
      'isApproved': isApproved,
      'isOnline': isOnline,
      'expertise': expertise,
      'experience': experience,
      'nvcNumber': nmcNumber,
      'nmcNumber': nmcNumber,
      'categories': categories,
      'subSpecializations': subSpecializations,
    };
  }

  UserModel copyWith({
    String? name,
    String? phone,
    String? address,
    String? farmerType,
    bool? isApproved,
    bool? isOnline,
    String? expertise,
    String? experience,
    String? nmcNumber,
    List<String>? categories,
    List<String>? subSpecializations,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      farmerType: farmerType ?? this.farmerType,
      role: role,
      isApproved: isApproved ?? this.isApproved,
      isOnline: isOnline ?? this.isOnline,
      expertise: expertise ?? this.expertise,
      experience: experience ?? this.experience,
      nmcNumber: nmcNumber ?? this.nmcNumber,
      categories: categories ?? this.categories,
      subSpecializations: subSpecializations ?? this.subSpecializations,
    );
  }
}
