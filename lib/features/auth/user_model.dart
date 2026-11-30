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

  /// Hospital staff only: which hospital they work for (`hospitals/{id}`).
  final String? hospitalId;
  final String? hospitalName;

  bool get isDonor => role == 'donor';
  bool get isHealthcare => role == 'healthcare';
  bool get isAdmin => role == 'admin';

  /// Profile picture. A web address once the server stores photos.
  /// For now, the path of a photo picked on this phone.
  final String? photoUrl;

  /// The donor's two Profile switches, kept in their profile online.
  /// Alerts off hides the red count on the bell. Reminders off turns off the
  /// reminder note on a booking.
  final bool alertsOn;
  final bool remindersOn;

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
    this.photoUrl,
    this.hospitalId,
    this.hospitalName,
    this.alertsOn = true,
    this.remindersOn = true,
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
      photoUrl: json['photoUrl'] as String?,
      hospitalId: json['hospitalId'] as String?,
      hospitalName: json['hospitalName'] as String?,
      alertsOn: json['alertsOn'] as bool? ?? true,
      remindersOn: json['remindersOn'] as bool? ?? true,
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
    'photoUrl': photoUrl,
    'hospitalId': hospitalId,
    'hospitalName': hospitalName,
    'alertsOn': alertsOn,
    'remindersOn': remindersOn,
  };

  /// [removePhoto] clears [photoUrl], since passing null keeps the old one.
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
    String? photoUrl,
    bool removePhoto = false,
    bool? alertsOn,
    bool? remindersOn,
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
      photoUrl: removePhoto ? null : (photoUrl ?? this.photoUrl),
      hospitalId: hospitalId,
      hospitalName: hospitalName,
      alertsOn: alertsOn ?? this.alertsOn,
      remindersOn: remindersOn ?? this.remindersOn,
    );
  }
}
