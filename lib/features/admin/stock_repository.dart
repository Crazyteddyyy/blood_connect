/// Where the blood bank's stock is kept: units of each blood type.
///
/// With none given, the providers use their pretend numbers (tests,
/// offline). `FirestoreStockRepository` is the real one.
abstract class StockRepository {
  /// Units per blood type now, and again each time they change.
  Stream<Map<String, int>> watch();

  /// Sets one blood type's units. Only an admin may do this.
  Future<void> set(String bloodGroup, int units);

  /// Adds [change] units (a negative number takes some away). The server does
  /// the adding, so two admins pressing + at once both count.
  Future<void> adjust(String bloodGroup, int change);
}
