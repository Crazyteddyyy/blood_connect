import 'package:cloud_firestore/cloud_firestore.dart';

/// The small public record of a donor that hospitals can search.
///
/// Hospitals must not see a donor's IC number or phone, so this is a separate
/// document in `donorDirectory/{uid}`: a short name, blood type, whether the
/// account is on, and the last donation. Nothing else.
class DonorDirectoryEntry {
  static const collection = 'donorDirectory';

  /// What a donor writes about themselves at sign-up.
  static const signUpFields = ['name', 'bloodGroup', 'isActive'];

  /// "Jayson Wong" -> "Jayson W." Hospitals do not need the full name.
  static String shortName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length < 2 || parts.first.isEmpty) return name.trim();
    return '${parts.first} ${parts.last[0].toUpperCase()}.';
  }

  /// What the donor may write: no donation details.
  static Map<String, dynamic> forSignUp(Map<String, dynamic> user) => {
        'name': shortName(user['name'] as String? ?? ''),
        'bloodGroup': user['bloodGroup'] as String? ?? '',
        'isActive': user['isActive'] as bool? ?? true,
      };

  /// What an admin keeps in step with the donor's own profile.
  static Map<String, dynamic> forAdmin(Map<String, dynamic> user) => {
        ...forSignUp(user),
        if (user['lastDonation'] is Timestamp)
          'lastDonation': user['lastDonation'],
        if (user['lastDonationType'] is String)
          'lastDonationType': user['lastDonationType'],
      };
}
