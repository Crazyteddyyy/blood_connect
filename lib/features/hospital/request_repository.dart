import 'hospital_models.dart';

/// Where emergency requests, and the donors' answers to them, are kept.
///
/// With none given, the providers use their pretend lists (tests, offline).
/// `FirestoreRequestRepository` is the real one.
abstract class RequestRepository {
  /// The requests now, and again each time anything changes, each with its
  /// donor responses. Pass [hospitalId] to get one hospital's requests only
  /// (hospital staff). Leave it out for all of them (admin).
  Stream<List<HospitalRequest>> watch({String? hospitalId});

  /// What a donor sees: every request (no personal details in them), plus
  /// only this donor's own answers.
  Stream<List<HospitalRequest>> watchForDonor(String donorId);

  /// A new id no other request has.
  String newId();

  Future<void> post(HospitalRequest request);

  /// Closes the request, and cancels donors still on the way.
  Future<void> close(HospitalRequest request, DateTime at);

  /// Marks the request as filled: enough donors gave blood.
  Future<void> setFilled(String requestId, DateTime at);

  Future<void> setAlerted(String requestId, Set<String> donorIds);

  Future<void> setBank(String requestId, {required int offered});

  Future<void> addResponse(HospitalRequest request, DonorResponse response);

  Future<void> setResponseStatus(
    String requestId,
    String donorId,
    ResponseStatus status,
  );
}
