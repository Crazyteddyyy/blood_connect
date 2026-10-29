class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String icNumber;
  final String bloodGroup;
  final String dateOfBirth;
  final String role; // 'donor' | 'admin' | 'healthcare'
  final bool isEligible; // computed server-side only

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.icNumber,
    required this.bloodGroup,
    required this.dateOfBirth,
    required this.role,
    this.isEligible = false,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      icNumber: json['icNumber'] as String? ?? '',
      bloodGroup: json['bloodGroup'] as String? ?? '',
      dateOfBirth: json['dateOfBirth'] as String? ?? '',
      role: json['role'] as String? ?? 'donor',
      isEligible: json['isEligible'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'icNumber': icNumber,
        'bloodGroup': bloodGroup,
        'dateOfBirth': dateOfBirth,
        'role': role,
        'isEligible': isEligible,
      };

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? icNumber,
    String? bloodGroup,
    String? dateOfBirth,
    String? role,
    bool? isEligible,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      icNumber: icNumber ?? this.icNumber,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      role: role ?? this.role,
      isEligible: isEligible ?? this.isEligible,
    );
  }
}
