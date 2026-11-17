import '../hospital/hospital_models.dart';

/// Where hospitals' asks for blood units are kept, and the admin's answers.
///
/// With none given, the hospital page answers at once from the stock (tests,
/// offline). `FirestoreBankOrderRepository` is the real one.
abstract class BankOrderRepository {
  /// The orders now, and again each time one changes. Pass [hospitalId] to
  /// get one hospital's orders only (hospital staff). Leave it out for all
  /// of them (admin).
  Stream<List<BankOrder>> watch({String? hospitalId});

  /// A new id no other order has.
  String newId();

  /// A hospital asks. The order starts as waiting.
  Future<void> add(BankOrder order);

  /// The admin sends [sent] units. The stock of that type becomes
  /// [newStock] in the same step.
  Future<void> send(BankOrder order, {required int sent, required int newStock});

  Future<void> decline(BankOrder order);
}
