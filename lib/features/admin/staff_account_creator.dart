import '../auth/auth_backend.dart';

/// Makes the login for a new hospital's first staff member.
/// Only an admin can do this; the Firestore rules check that too.
abstract class StaffAccountCreator {
  /// Throws [AuthFailure] with a readable message if it does not work.
  Future<void> createHospitalStaff({
    required String name,
    required String email,
    required String hospitalId,
  });
}

/// Does nothing. Used by tests and offline work, where the pretend
/// hospital list is the only thing that changes.
class NoStaffAccountCreator implements StaffAccountCreator {
  const NoStaffAccountCreator();

  @override
  Future<void> createHospitalStaff({
    required String name,
    required String email,
    required String hospitalId,
  }) async {}
}
