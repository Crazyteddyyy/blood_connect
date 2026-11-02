/// Red blood cell compatibility: who can safely give to whom.
///
/// UI and matching hint only. The hospital's lab always cross-matches
/// before a transfusion.
class BloodCompatibility {
  BloodCompatibility._();

  static const types = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  /// Patient type -> donor types that are safe for that patient.
  static const Map<String, List<String>> _canReceiveFrom = {
    'O-': ['O-'],
    'O+': ['O-', 'O+'],
    'A-': ['O-', 'A-'],
    'A+': ['O-', 'O+', 'A-', 'A+'],
    'B-': ['O-', 'B-'],
    'B+': ['O-', 'O+', 'B-', 'B+'],
    'AB-': ['O-', 'A-', 'B-', 'AB-'],
    'AB+': ['O-', 'O+', 'A-', 'A+', 'B-', 'B+', 'AB-', 'AB+'],
  };

  /// "O−" (Unicode minus, as in some mock data), " o- " -> "O-".
  /// Returns null for anything that isn't a real blood type.
  static String? normalize(String? type) {
    if (type == null) return null;
    final t = type.trim().toUpperCase().replaceAll('\u2212', '-');
    return types.contains(t) ? t : null;
  }

  /// Donor types that can give to a patient of [patientType].
  static List<String> safeDonorsFor(String patientType) {
    final p = normalize(patientType);
    if (p == null) throw ArgumentError.value(patientType, 'patientType');
    return _canReceiveFrom[p]!;
  }

  /// Whether a [donorType] donor can give to a [patientType] patient.
  /// Unknown types are never a match.
  static bool canGive(String donorType, String patientType) {
    final d = normalize(donorType);
    final p = normalize(patientType);
    if (d == null || p == null) return false;
    return _canReceiveFrom[p]!.contains(d);
  }
}
