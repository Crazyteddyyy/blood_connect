import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../appointments/appointment_feed.dart';
import '../../appointments/health_check.dart';
import '../../auth/auth_provider.dart';
import '../../home/donor_progress.dart';
import '../eligibility_quiz.dart';
import '../quiz_memory.dart';

/// "Am I eligible?": a short quiz that says if the donor can give blood
/// today, and if not, why and from when. The app already knows the age and
/// the last donation, so the donor only types the weight and answers the
/// health questions.
class EligibilityQuizScreen extends StatefulWidget {
  /// Tests set the day. The app uses today.
  final DateTime? now;
  const EligibilityQuizScreen({super.key, this.now});

  @override
  State<EligibilityQuizScreen> createState() => _EligibilityQuizScreenState();
}

class _EligibilityQuizScreenState extends State<EligibilityQuizScreen> {
  final _weight = TextEditingController();
  final _yes = <String>{};
  String? _weightError;
  QuizResult? _result;

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  DateTime get _today => widget.now ?? DateTime.now();

  void _check() {
    final problem = EligibilityQuiz.weightProblem(_weight.text);
    if (problem != null) {
      setState(() => _weightError = problem);
      return;
    }
    final dob = context.read<AuthProvider>().user?.dateOfBirth ?? '';
    final rest = EligibilityStatus(
      donationsOf(context, listen: false),
      now: _today,
    );
    final result = EligibilityQuiz.evaluate(
      dateOfBirth: dob,
      weightKg: EligibilityQuiz.parseWeight(_weight.text)!,
      rest: rest,
      yes: _yes,
      today: _today,
    );
    // The Book screen reads this, so it does not ask the same things again.
    final donorId = context.read<AuthProvider>().user?.id;
    if (donorId != null) {
      QuizMemory.remember(QuizMemory.fromResult(donorId, result, _today));
    }
    setState(() {
      _weightError = null;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Am I eligible?')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: _result == null ? _form(context) : _resultView(_result!),
      ),
    );
  }

  // ── The questions ─────────────────────────────────────────────────────────

  Widget _form(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final age = EligibilityQuiz.ageOn(user?.dateOfBirth ?? '', _today);
    final rest = EligibilityStatus(donationsOf(context), now: _today);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'A quick check, so you know before you book. '
          'The centre staff always make the final decision.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        _Card(
          title: 'We already know',
          children: [
            _Fact(
              icon: Icons.cake_outlined,
              text: age == null ? 'Age: not on your profile' : '$age years old',
            ),
            _Fact(
              icon: Icons.history,
              text: rest.last == null
                  ? 'No donation on record yet'
                  : rest.canDonate
                  ? 'Last donation ${shortDate(rest.last!.dateTime)}. '
                        'Your rest is over.'
                  : 'Last donation ${shortDate(rest.last!.dateTime)}. '
                        '${rest.daysLeft} more '
                        '${rest.daysLeft == 1 ? 'day' : 'days'} of rest.',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Card(
          title: 'Your weight',
          children: [
            TextField(
              key: const Key('quizWeight'),
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Weight (kg)',
                errorText: _weightError,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_weightError != null) setState(() => _weightError = null);
              },
            ),
            const SizedBox(height: 4),
            Text(
              'You must weigh at least ${EligibilityQuiz.minWeightKg} kg.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Card(
          title: 'Your health',
          children: [
            for (final q in HealthCheck.questions)
              SwitchListTile(
                key: Key('quiz_${q.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(q.text, style: const TextStyle(fontSize: 14)),
                subtitle: Text(
                  _yes.contains(q.id) ? 'Yes' : 'No',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _yes.contains(q.id)
                        ? AppColors.error
                        : AppColors.textSecondary,
                  ),
                ),
                value: _yes.contains(q.id),
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.error,
                onChanged: (v) => setState(() {
                  v ? _yes.add(q.id) : _yes.remove(q.id);
                }),
              ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('quizCheck'),
          onPressed: _check,
          child: const Text('Check my eligibility'),
        ),
      ],
    );
  }

  // ── The answer ────────────────────────────────────────────────────────────

  Widget _resultView(QuizResult r) {
    final eligible = r.eligible;
    final again = r.tryAgainOn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('quizVerdict'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: eligible ? AppColors.successLight : AppColors.warningLight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: eligible ? AppColors.successBorder : AppColors.warning,
            ),
          ),
          child: Row(
            children: [
              Icon(
                eligible
                    ? Icons.check_circle_outline_rounded
                    : Icons.hourglass_bottom_rounded,
                size: 36,
                color: eligible ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eligible ? 'You can donate!' : 'Not right now',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      eligible
                          ? 'Nothing stops you today. The centre staff make '
                                'the final decision.'
                          : again != null
                          ? 'You can try again on ${shortDate(again)} '
                                '${again.year}.'
                          : 'Waiting a few days will not change this.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!eligible) ...[
          const SizedBox(height: 12),
          _Card(
            title: 'Why',
            children: [
              for (final reason in r.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(reason.text)),
                    ],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        if (eligible)
          FilledButton(
            key: const Key('quizBook'),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.bookAppointment),
            child: const Text('Book an appointment'),
          )
        else if (again != null)
          FilledButton(
            key: const Key('quizBookLater'),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.bookAppointment,
              arguments: again,
            ),
            child: Text('Book for ${shortDate(again)}'),
          ),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('quizAgain'),
          onPressed: () => setState(() => _result = null),
          child: const Text('Change my answers'),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Card({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    // A Material (not a coloured Container) so the switches inside can paint.
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Fact({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
