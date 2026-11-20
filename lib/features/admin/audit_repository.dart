import 'admin_models.dart';

/// Where the admin's record of changes ("Recent activity") is kept.
///
/// With none given, the list lives in memory for the session (tests,
/// offline). `FirestoreAuditRepository` keeps it online, add-only: an entry
/// can never be changed or deleted afterwards.
abstract class AuditRepository {
  /// The newest entries now, oldest first, and again when one is added.
  Stream<List<AuditEntry>> watch();

  /// A new id no other entry has.
  String newId();

  Future<void> add(AuditEntry entry);
}
