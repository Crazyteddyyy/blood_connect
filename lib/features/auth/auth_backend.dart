import 'user_model.dart';

/// Signing in failed, in words a person can read. The login screens show
/// [message] as it is.
class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => 'AuthFailure: $message';
}

/// What a donor types into the Sign up form.
class DonorSignUp {
  final String name;
  final String email;
  final String password;
  final String phone;
  final String icNumber;
  final String bloodGroup;
  final String dateOfBirth;

  const DonorSignUp({
    required this.name,
    required this.email,
    required this.password,
    required this.phone,
    required this.icNumber,
    required this.bloodGroup,
    required this.dateOfBirth,
  });
}

/// Where accounts live. [AuthProvider] decides who may use which app;
/// the backend only signs people in and out.
///
/// - `LocalAuthBackend`: pretend accounts on this device, for tests and
///   working on screens offline.
/// - `FirebaseAuthBackend`: the real thing.
abstract class AuthBackend {
  /// The person who was signed in last time, or null.
  Future<UserModel?> restore();

  /// Throws [AuthFailure] with a readable message if it does not work.
  Future<UserModel> signIn({required String email, required String password});

  /// Donors sign themselves up. Staff accounts are made by an admin.
  Future<UserModel> registerDonor(DonorSignUp data);

  Future<void> sendPasswordReset({required String email});

  /// Saves what a donor may change about themselves: name, phone and photo.
  /// [photoChanged] says whether to save [photo] (a new one, or null to
  /// remove it). Throws [AuthFailure] with a readable message.
  Future<void> saveProfile({
    required String userId,
    required String name,
    required String phone,
    bool photoChanged = false,
    String? photo,
  });

  /// Saves the donor's Profile switches. Throws [AuthFailure] with a readable
  /// message.
  Future<void> savePreferences({
    required String userId,
    required bool alertsOn,
    required bool remindersOn,
  });

  /// Changes the logged-in person's password. Needs the current one, to be
  /// sure it is them. Throws [AuthFailure] with a readable message.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Whether the logged-in person has opened the link we emailed them.
  /// Asks the server again, so it is true soon after they tap the link.
  Future<bool> isEmailVerified();

  /// Emails the logged-in person a link to prove the address is theirs.
  /// Throws [AuthFailure] with a readable message.
  Future<void> sendEmailVerification();

  /// Deletes the logged-in donor's account and their data. Needs the
  /// password, to be sure it is them. Throws [AuthFailure] with a readable
  /// message.
  Future<void> deleteOwnAccount({required String password});

  /// Forgets the sign-in, so the next start asks for a password again.
  Future<void> signOut();
}
