/// One yes/no question asked before a donor books.
///
/// Answering "yes" means the donor should wait [waitDays] days before
/// donating. This is a first check to help the donor. The staff at the
/// centre always make the final decision.
class HealthQuestion {
  final String id;
  final String text;

  /// A short help line under the question.
  final String hint;

  /// How many days to wait after a "yes".
  final int waitDays;

  const HealthQuestion({
    required this.id,
    required this.text,
    required this.hint,
    required this.waitDays,
  });
}

/// What the answers mean.
class HealthResult {
  /// The questions answered "yes", longest wait first.
  final List<HealthQuestion> reasons;

  /// The earliest day to try again, or null when all is fine.
  final DateTime? tryAgainOn;

  const HealthResult(this.reasons, this.tryAgainOn);

  bool get ok => reasons.isEmpty;
}

class HealthCheck {
  HealthCheck._();

  static const questions = [
    HealthQuestion(
      id: 'unwell',
      text:
          'Do you feel unwell today, or have you had a fever, cold or '
          'cough in the last 7 days?',
      hint: 'Come back when you are fully well.',
      waitDays: 7,
    ),
    HealthQuestion(
      id: 'medicine',
      text: 'Are you taking antibiotics or other medicine from a doctor?',
      hint: 'Wait until the course is finished.',
      waitDays: 7,
    ),
    HealthQuestion(
      id: 'dental',
      text:
          'Did you have a tooth taken out or other dental work in the '
          'last 7 days?',
      hint: 'A simple clean or check-up does not count.',
      waitDays: 7,
    ),
    HealthQuestion(
      id: 'vaccine',
      text: 'Did you have a vaccine in the last 4 weeks?',
      hint: 'Flu, COVID-19 and other jabs all count.',
      waitDays: 28,
    ),
    HealthQuestion(
      id: 'travel',
      text: 'Did you travel to a place with malaria in the last 3 months?',
      hint: 'Ask the centre if you are not sure.',
      waitDays: 90,
    ),
    HealthQuestion(
      id: 'tattoo',
      text:
          'Did you get a tattoo, piercing or acupuncture in the last '
          '6 months?',
      hint: 'This protects patients from infection.',
      waitDays: 180,
    ),
    HealthQuestion(
      id: 'pregnant',
      text:
          'Are you pregnant, breastfeeding, or did you give birth in the '
          'last 6 months?',
      hint: 'Answer "No" if this does not apply to you.',
      waitDays: 180,
    ),
  ];

  /// Works out the result for the questions answered "yes".
  static HealthResult evaluate(Set<String> yes, DateTime today) {
    final reasons = [
      for (final q in questions)
        if (yes.contains(q.id)) q,
    ]..sort((a, b) => b.waitDays.compareTo(a.waitDays));
    if (reasons.isEmpty) return const HealthResult([], null);
    final day = DateTime(today.year, today.month, today.day);
    return HealthResult(
      reasons,
      DateTime(day.year, day.month, day.day + reasons.first.waitDays),
    );
  }
}
