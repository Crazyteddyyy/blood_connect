import '../appointments/health_check.dart';
import '../home/donor_progress.dart';

/// One thing that stops a donor today.
class QuizReason {
  final String text;

  /// The day it ends, or null when waiting does not fix it (for example the
  /// age limit, or the weight).
  final DateTime? tryAgainOn;

  const QuizReason(this.text, {this.tryAgainOn});
}

/// What the quiz found.
class QuizResult {
  final List<QuizReason> reasons;
  const QuizResult(this.reasons);

  bool get eligible => reasons.isEmpty;

  /// True when something on the list cannot be fixed by waiting a few days.
  bool get hasLastingReason => reasons.any((r) => r.tryAgainOn == null);

  /// The first day all the waiting is over: the latest of the dates. Null
  /// when eligible, or when something lasting stops the donor.
  DateTime? get tryAgainOn {
    if (eligible || hasLastingReason) return null;
    return reasons
        .map((r) => r.tryAgainOn!)
        .reduce((a, b) => a.isAfter(b) ? a : b);
  }
}

/// The "Am I eligible?" quiz. It works out one answer from what the app
/// already knows (age, last donation) and what the donor types in (weight,
/// the health questions). A first check only: the centre staff always make
/// the final decision.
class EligibilityQuiz {
  EligibilityQuiz._();

  static const minAge = 18;
  static const maxAge = 65;
  static const minWeightKg = 45;

  /// The heaviest weight we accept as typed. It only catches typing mistakes.
  static const maxWeightKg = 300;

  static const _labels = {
    'unwell': 'You are unwell, or had a fever, cold or cough this week',
    'medicine': 'You are taking medicine from a doctor',
    'dental': 'You had dental work in the last 7 days',
    'vaccine': 'You had a vaccine in the last 4 weeks',
    'travel': 'You travelled to a malaria area in the last 3 months',
    'tattoo': 'You had a tattoo, piercing or acupuncture in the last 6 months',
    'pregnant': 'You are pregnant, breastfeeding, or gave birth recently',
  };

  /// Age in whole years on [today], or null if [dateOfBirth] is not a date.
  static int? ageOn(String dateOfBirth, DateTime today) {
    final dob = DateTime.tryParse(dateOfBirth);
    if (dob == null) return null;
    var age = today.year - dob.year;
    final hadBirthday =
        today.month > dob.month ||
        (today.month == dob.month && today.day >= dob.day);
    if (!hadBirthday) age--;
    return age;
  }

  /// The words to show under the weight box, or null if it is fine.
  static String? weightProblem(String text) {
    final w = double.tryParse(text.trim().replaceAll(',', '.'));
    if (text.trim().isEmpty) return 'Type your weight in kg.';
    if (w == null) return 'Type a number, like 62.';
    if (w < 20 || w > maxWeightKg) {
      return 'Type your weight in kg, between 20 and $maxWeightKg.';
    }
    return null;
  }

  static double? parseWeight(String text) => weightProblem(text) == null
      ? double.parse(text.trim().replaceAll(',', '.'))
      : null;

  /// Puts everything together. [weightKg] is what the donor typed. A null
  /// [dateOfBirth] problem (not a date) is left out: nothing is guessed.
  static QuizResult evaluate({
    required String dateOfBirth,
    required double weightKg,
    required EligibilityStatus rest,
    required Set<String> yes,
    required DateTime today,
  }) {
    final day = DateTime(today.year, today.month, today.day);
    final reasons = <QuizReason>[];

    final age = ageOn(dateOfBirth, day);
    if (age != null && age < minAge) {
      final dob = DateTime.parse(dateOfBirth);
      final turns18 = DateTime(dob.year + minAge, dob.month, dob.day);
      reasons.add(
        QuizReason(
          'You must be at least $minAge years old. You turn $minAge on '
          '${shortDate(turns18)} ${turns18.year}.',
          tryAgainOn: turns18,
        ),
      );
    } else if (age != null && age > maxAge) {
      reasons.add(
        const QuizReason('The upper age limit for donating is $maxAge.'),
      );
    }

    if (weightKg < minWeightKg) {
      reasons.add(
        const QuizReason(
          'You must weigh at least $minWeightKg kg to donate safely.',
        ),
      );
    }

    if (!rest.canDonate) {
      final next = rest.nextDate!;
      reasons.add(
        QuizReason(
          'You are still resting after your last donation. '
          'You can give again on ${shortDate(next)} ${next.year}.',
          tryAgainOn: next,
        ),
      );
    }

    final health = HealthCheck.evaluate(yes, day);
    for (final q in health.reasons) {
      reasons.add(
        QuizReason(
          '${_labels[q.id] ?? q.text}. ${q.hint}',
          tryAgainOn: DateTime(day.year, day.month, day.day + q.waitDays),
        ),
      );
    }
    return QuizResult(reasons);
  }
}
