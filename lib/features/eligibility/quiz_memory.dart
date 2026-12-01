import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'eligibility_quiz.dart';

/// What the donor's last "Am I eligible?" quiz said. The Book screen reads it,
/// so a donor who was told to wait is not let through, and a donor who passed
/// is not asked the same health questions again.
///
/// Kept in memory and on this device, per donor. If the device cannot save, it
/// still works until the app closes.
class QuizMemory {
  final String donorId;
  final DateTime takenAt;
  final bool eligible;

  /// The first day the waiting is over, or null (eligible, or a lasting reason).
  final DateTime? tryAgainOn;

  /// A reason that waiting a few days cannot fix, like weight or age.
  final bool lasting;

  const QuizMemory({
    required this.donorId,
    required this.takenAt,
    required this.eligible,
    this.tryAgainOn,
    this.lasting = false,
  });

  factory QuizMemory.fromResult(
    String donorId,
    QuizResult result,
    DateTime now,
  ) => QuizMemory(
    donorId: donorId,
    takenAt: now,
    eligible: result.eligible,
    tryAgainOn: result.tryAgainOn,
    lasting: result.hasLastingReason,
  );

  /// How long a "can't, for a lasting reason" answer is believed. Weight can
  /// change, so the donor may take the quiz again after this.
  static const lastingFor = Duration(days: 7);

  /// How long a quiz counts as the health check.
  static const answerValidFor = Duration(days: 2);

  /// The day before which booking is refused, or null when nothing holds the
  /// donor back. A lasting reason holds for [lastingFor].
  DateTime? holdUntil(DateTime now) {
    if (eligible) return null;
    final until = tryAgainOn ?? (lasting ? takenAt.add(lastingFor) : null);
    if (until == null || !until.isAfter(now)) return null;
    return until;
  }

  /// True when the donor took the quiz a moment ago. Its health questions are
  /// the ones the booking would ask again, so the booking skips them. (A donor
  /// who was told to wait is stopped by [holdUntil] before this matters.)
  bool answeredRecently(DateTime now) =>
      now.difference(takenAt) < answerValidFor;

  Map<String, dynamic> toJson() => {
    'donorId': donorId,
    'takenAt': takenAt.toIso8601String(),
    'eligible': eligible,
    'tryAgainOn': tryAgainOn?.toIso8601String(),
    'lasting': lasting,
  };

  static QuizMemory? _fromJson(String donorId, String text) {
    try {
      final m = jsonDecode(text) as Map<String, dynamic>;
      final taken = DateTime.tryParse(m['takenAt'] as String? ?? '');
      if (taken == null || m['donorId'] != donorId) return null;
      return QuizMemory(
        donorId: donorId,
        takenAt: taken,
        eligible: m['eligible'] as bool? ?? false,
        tryAgainOn: DateTime.tryParse(m['tryAgainOn'] as String? ?? ''),
        lasting: m['lasting'] as bool? ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  // -- Memory ---------------------------------------------------------------

  static final Map<String, QuizMemory> _cache = {};
  static const _storage = FlutterSecureStorage();

  static String _key(String donorId) => 'quiz_$donorId';

  /// The last quiz this donor took, or null.
  static Future<QuizMemory?> recall(String donorId) async {
    final cached = _cache[donorId];
    if (cached != null) return cached;
    try {
      final text = await _storage.read(key: _key(donorId));
      if (text == null) return null;
      final m = _fromJson(donorId, text);
      if (m != null) _cache[donorId] = m;
      return m;
    } catch (_) {
      return null; // no storage here (tests): nothing remembered
    }
  }

  /// Keeps this quiz as the donor's latest.
  static Future<void> remember(QuizMemory m) async {
    _cache[m.donorId] = m;
    try {
      await _storage.write(key: _key(m.donorId), value: jsonEncode(m.toJson()));
    } catch (_) {}
  }

  /// Forgets a donor's quiz (tests, and when a donor logs out of this app).
  static Future<void> forget(String donorId) async {
    _cache.remove(donorId);
    try {
      await _storage.delete(key: _key(donorId));
    } catch (_) {}
  }
}
