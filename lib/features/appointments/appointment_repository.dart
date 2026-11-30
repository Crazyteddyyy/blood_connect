import '../admin/admin_models.dart';
import 'appointment_model.dart';

/// The time slot is full. Nothing was saved.
class SlotFull implements Exception {
  const SlotFull();

  @override
  String toString() => 'SlotFull';
}

/// The donor already has a booking still to come. Nothing was saved.
class AlreadyBooked implements Exception {
  const AlreadyBooked();

  @override
  String toString() => 'AlreadyBooked';
}

/// One time slot is one centre at one time. Each slot holds a few donors, so
/// no centre is swamped at 10:00.
class AppointmentSlots {
  AppointmentSlots._();

  /// Most donors in one slot. The Firestore rules use the same number.
  static const capacity = 5;

  /// The id of the slot a booking sits in.
  static String idFor(String centreId, DateTime at) =>
      '${centreId}_${at.millisecondsSinceEpoch}';
}

/// Where appointments are kept.
///
/// With none given, the admin uses its pretend list and the phone uses the
/// fixed list (tests, offline). `FirestoreAppointmentRepository` is real.
abstract class AppointmentRepository {
  /// Every appointment (admin).
  Stream<List<AdminAppointment>> watchAll();

  /// One donor's own appointments.
  Stream<List<AdminAppointment>> watchForDonor(String donorId);

  /// How many donors are booked in each time slot of [day] at [centreId], as
  /// slot start (milliseconds since 1970) to count. A time missing from the
  /// map has nobody booked. Changes live as others book.
  Stream<Map<int, int>> watchSlots(String centreId, DateTime day);

  /// A new id no other appointment has.
  String newId();

  /// Saves a new booking. Throws [AlreadyBooked] if the donor has another one
  /// still to come, and [SlotFull] if the time is taken. Nothing is saved then.
  Future<void> book(AdminAppointment appointment);

  /// Moves a booking to another day or time. Throws [SlotFull] if the new
  /// time is taken.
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
