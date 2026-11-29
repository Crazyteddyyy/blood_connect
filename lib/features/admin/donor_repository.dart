import '../appointments/appointment_model.dart';
import 'admin_models.dart';

/// Where the admin's donor list is kept.
///
/// With none given, [AdminProvider] uses its pretend donors (tests, offline).
/// `FirestoreDonorRepository` is the real one.
abstract class DonorRepository {
  /// Every donor now, and again each time one changes.
  Stream<List<DonorRecord>> watch();

  /// Switches a donor's login on or off.
  Future<void> setActive(String donorId, bool active);

  /// Deletes the donor's profile, public record and campaign joins.
  Future<void> remove(String donorId);

  /// Saves the result of a donation: how many, when, and what kind.
  Future<void> recordDonation(
    String donorId, {
    required int count,
    required DateTime at,
    required DonationType type,
  });
}
