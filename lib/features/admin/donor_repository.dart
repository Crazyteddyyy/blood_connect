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

  /// Saves a donation: adds one to the donor's count, and records when and what
  /// kind. Adding is done by the server, so two admins at once cannot lose a
  /// count. With [appointmentId], the booking is marked completed in the same
  /// step, and nothing is added if it was already completed.
  Future<void> recordDonation(
    String donorId, {
    required DateTime at,
    required DonationType type,
    String? appointmentId,
  });
}
