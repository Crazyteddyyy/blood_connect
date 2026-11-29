import 'admin_models.dart';

/// Where the list of hospital accounts is kept.
///
/// With none given, [AdminProvider] uses its pretend list (tests, offline).
/// [FirestoreHospitalRepository] is the real one.
abstract class HospitalRepository {
  /// The list now, and again each time it changes (on any device).
  Stream<List<HospitalAccount>> watch();

  /// A new id that no other hospital has.
  String newId();

  Future<void> add(HospitalAccount hospital);

  /// Switches the hospital, and the logins of its staff, on or off.
  Future<void> setActive(String id, bool active);

  /// Deletes the hospital and the profiles of its staff.
  Future<void> remove(String id);
}
