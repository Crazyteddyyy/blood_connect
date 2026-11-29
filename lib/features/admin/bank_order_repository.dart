import '../hospital/hospital_models.dart';

/// Where hospitals' asks for blood units are kept, and the admin's answers.
///
/// With none given, the hospital page answers at once from the stock (tests,
/// offline). `FirestoreBankOrderRepository` is the real one.
/// The ask or the stock changed while the admin was answering (for example,
/// another admin answered first). Nothing was saved.
class OrderConflict implements Exception {
  final String message;
  const OrderConflict(this.message);

  @override
  String toString() => 'OrderConflict: $message';
}

abstract class BankOrderRepository {
  /// The orders now, and again each time one changes. Pass [hospitalId] to
  /// get one hospital's orders only (hospital staff). Leave it out for all
  /// of them (admin).
  Stream<List<BankOrder>> watch({String? hospitalId});

  /// A new id no other order has.
  String newId();

  /// A hospital asks. The order starts as waiting.
  Future<void> add(BankOrder order);

  /// The admin sends [sent] units. The stock of that type goes down by [sent]
  /// in the same step. The real repository checks the ask and the stock again
  /// on the server and throws [OrderConflict] if they changed. [newStock] is
  /// what this device expects, for repositories that keep it in memory.
  Future<void> send(BankOrder order, {required int sent, required int newStock});

  Future<void> decline(BankOrder order);
}
