import '../admin/admin_models.dart';
import 'appointment_model.dart';

/// Where appointments are kept.
///
/// With none given, the admin uses its pretend list and the phone uses the
/// fixed list (tests, offline). `FirestoreAppointmentRepository` is real.
abstract class AppointmentRepository {
  /// Every appointment (admin).
  Stream<List<AdminAppointment>> watchAll();

  /// One donor's own appointments.
  Stream<List<AdminAppointment>> watchForDonor(String donorId);

  /// A new id no other appointment has.
  String newId();

  Future<void> book(AdminAppointment appointment);

  /// Moves a booking to another day or time.
  Future<void> reschedule(String id, DateTime to);

  Future<void> setStatus(String id, AppointmentOutcome status);
}

/// What the donor types into the Book form.
class BookingRequest {
  final String centreId;
  final DonationType type;
  final DateTime at;

  /// True once the donor has answered the health questions.
  final bool healthChecked;
  const BookingRequest({
    required this.centreId,
    required this.type,
    required this.at,
    this.healthChecked = false,
  });
}
