import 'hospital_models.dart';

/// Where hospital staff look for donors.
///
/// With none given, [HospitalProvider] uses its pretend donors (tests,
/// offline). `FirestoreDonorDirectory` is the real one.
abstract class DonorDirectory {
  /// Every active donor now, and again each time one changes.
  Stream<List<DonorCandidate>> watch();
}
