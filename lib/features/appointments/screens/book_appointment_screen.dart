import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../app/routes.dart';
import '../../auth/auth_provider.dart';
import '../../eligibility/quiz_memory.dart';
import '../../home/donor_progress.dart';

import 'package:provider/provider.dart';

import '../../map/centre_model.dart';
import '../appointment_feed.dart';
import '../appointment_model.dart';
import '../appointment_repository.dart';
import '../widgets/slot_time_picker.dart';
import 'health_check_dialog.dart';

class BookAppointmentScreen extends StatefulWidget {
  const BookAppointmentScreen({super.key});

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  static const _centres = [
    'Pusat Darah Negara',
    'Hospital Kuala Lumpur',
    'Hospital Selayang',
  ];

  String _centre = _centres.first;
  DonationType _donationType = DonationType.wholeBlood;
  DateTime _date = DateTime.now().add(const Duration(days: 7));
  String _time = '10:00 AM';
  bool _busy = false;

  /// True when every time on the picked day is full.
  bool _dayFull = false;

  String get _centreId =>
      CentreModel.mock.firstWhere((c) => c.name == _centre).id;

  /// The times still ahead on [day]. Today only has the later slots.
  List<String> _slots(DateTime day) => bookableTimes(day, DateTime.now());

  /// The picked day and time as one moment.
  DateTime get _at => atTime(_date, _time);

  bool _startDayChosen = false;

  /// What the donor's last eligibility quiz said, if they took it.
  QuizMemory? _quiz;

  /// The day before which the quiz says not to book, or null.
  DateTime? get _quizHold => _quiz?.holdUntil(DateTime.now());

  Future<void> _loadQuiz() async {
    String? id;
    try {
      id = Provider.of<AuthProvider>(context, listen: false).user?.id;
    } on ProviderNotFoundException {
      return;
    }
    if (id == null) return;
    final m = await QuizMemory.recall(id);
    if (!mounted || m == null) return;
    setState(() {
      _quiz = m;
      final hold = m.holdUntil(DateTime.now());
      if (hold != null) {
        final day = DateTime(hold.year, hold.month, hold.day);
        if (_date.isBefore(day)) _date = day;
        final slots = _slots(_date);
        if (slots.isNotEmpty && !slots.contains(_time)) _time = slots.first;
      }
    });
  }

  /// Starts on the day the donor asked for (the "Book for ..." button on
  /// Home sends it), and never on a day before the rest period ends.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startDayChosen) return;
    _startDayChosen = true;
    _loadQuiz();
    final asked = ModalRoute.of(context)?.settings.arguments;
    final readyOn = EligibilityStatus(donationsOf(context, listen: false))
        .nextDate;
    var day = asked is DateTime ? asked : _date;
    if (readyOn != null && day.isBefore(readyOn)) day = readyOn;
    final start = DateTime(day.year, day.month, day.day);
    if (start == DateTime(_date.year, _date.month, _date.day)) return;
    _date = start;
    final slots = _slots(_date);
    if (slots.isNotEmpty && !slots.contains(_time)) _time = slots.first;
  }

  Future<void> _confirm() async {
    final rest = EligibilityStatus(donationsOf(context, listen: false));
    final readyOn = rest.nextDate;
    if (!rest.canDonate && readyOn != null && _at.isBefore(readyOn)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'You are still resting. Pick ${shortDate(readyOn)} '
            'or a later day.',
          ),
        ),
      );
      return;
    }
    // The quiz already said to wait: no need to ask the questions again.
    final hold = _quizHold;
    if (hold != null && (_quiz?.tryAgainOn == null || _at.isBefore(hold))) {
      final lasting = _quiz?.tryAgainOn == null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            lasting
                ? 'Your quiz says you cannot donate right now. Take the quiz '
                      'again if something has changed.'
                : 'Your quiz says to wait. Pick ${shortDate(hold)} or a later day.',
          ),
        ),
      );
      return;
    }
    // A few yes/no questions first, unless the donor just took the quiz
    // (it asked the same ones). A donor who should wait goes no further.
    final answered = _quiz?.answeredRecently(DateTime.now()) ?? false;
    if (!answered && (!await showHealthCheck(context) || !mounted)) return;
    final feed = appointmentFeedOf(context);
    final centreId = CentreModel.mock.firstWhere((c) => c.name == _centre).id;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    AppointmentModel? booked;
    if (feed == null) {
      // Offline: show the booking without saving it anywhere.
      booked = AppointmentModel(
        id: 'appt-new',
        centreId: centreId,
        centreName: _centre,
        centreAddress: '',
        dateTime: _at,
        donationType: _donationType,
        status: AppointmentStatus.confirmed,
        bloodGroup: AppointmentModel.mockUpcoming.first.bloodGroup,
      );
    } else {
      setState(() => _busy = true);
      booked = await feed.book(
        BookingRequest(
          centreId: centreId,
          type: _donationType,
          at: _at,
          healthChecked: true,
        ),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      if (booked == null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(feed.error ?? 'Could not book. Please try again.'),
          ),
        );
        return;
      }
    }
    // Swap this form for the detail page. Back then returns to the Appointments
    // tab. (The tab is not a named route, so removing routes until one
    // matched used to empty the whole stack and leave a black screen.)
    nav.pushReplacementNamed(
      AppRoutes.appointmentDetail,
      arguments: {'appt': booked, 'from': 'appointments'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final rest = EligibilityStatus(donationsOf(context));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Book Appointment')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Eligibility notice: the quiz first, then the last donation.
            if (_quizHold case final hold?)
              _NoticeCard(
                icon: Icons.hourglass_bottom_rounded,
                color: AppColors.warning,
                bg: AppColors.warningLight,
                border: AppColors.warning,
                title: 'Your quiz says to wait',
                body: _quiz?.tryAgainOn == null
                    ? 'You cannot donate right now. Take the quiz again if '
                          'something has changed.'
                    : 'You can try again on ${shortDate(hold)} '
                          '${hold.year}. Pick that day or later.',
              )
            else if (rest.canDonate)
              _NoticeCard(
                icon: Icons.check_circle_outline_rounded,
                color: AppColors.success,
                bg: AppColors.successLight,
                border: AppColors.successBorder,
                title: 'You are eligible to donate',
                body: rest.last == null
                    ? 'No donation on record yet.'
                    : 'Last donation ${shortDate(rest.last!.dateTime)} '
                          '${rest.last!.dateTime.year}. '
                          'Your ${rest.totalDays}-day rest is over.',
              )
            else
              _NoticeCard(
                icon: Icons.hourglass_bottom_rounded,
                color: AppColors.warning,
                bg: AppColors.warningLight,
                border: AppColors.warning,
                title: 'You are still resting',
                body:
                    'You can donate again on ${shortDate(rest.nextDate!)} '
                    '${rest.nextDate!.year}. Pick that day or later.',
              ),
            const SizedBox(height: 16),
            // Centre
            _FormLabel('SELECT CENTRE'),
            DropdownButtonFormField<String>(
              initialValue: _centre,
              decoration: _inputDecoration(),
              items: _centres
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _centre = v!),
            ),
            const SizedBox(height: 14),

            // Donation type
            _FormLabel('DONATION TYPE'),
            DropdownButtonFormField<DonationType>(
              initialValue: _donationType,
              decoration: _inputDecoration(),
              items: DonationType.values
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                  .toList(),
              onChanged: (v) => setState(() => _donationType = v!),
            ),
            const SizedBox(height: 14),

            // Date
            _FormLabel('PREFERRED DATE'),
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_date.day} ${_monthFull(_date.month)} ${_date.year}',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                    Icon(
                      Icons.calendar_today_outlined,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Time
            _FormLabel('PREFERRED TIME'),
            SlotTimePicker(
              centreId: _centreId,
              day: _date,
              times: _slots(_date),
              value: _time,
              decoration: _inputDecoration(),
              onChanged: (v) => setState(() => _time = v),
              onDayFull: (full) => setState(() => _dayFull = full),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: (_busy || _dayFull) ? null : _confirm,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
              child: const Text('Confirm Booking'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    // Today counts while it still has a later slot, so a same-day booking is
    // possible (the admin can record the donation that day).
    final now = DateTime.now();
    final soonest = _slots(now).isNotEmpty
        ? now
        : now.add(const Duration(days: 1));
    var readyOn = EligibilityStatus(donationsOf(context, listen: false))
        .nextDate;
    // The quiz may say to wait longer than the rest period does.
    if (_quizHold case final hold? when _quiz?.tryAgainOn != null) {
      if (readyOn == null || hold.isAfter(readyOn)) readyOn = hold;
    }
    final first = (readyOn != null && readyOn.isAfter(soonest))
        ? readyOn
        : soonest;
    final last = DateTime.now().add(const Duration(days: 90));
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : _date,
      firstDate: first,
      lastDate: last.isBefore(first) ? first : last,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      final slots = _slots(picked);
      if (slots.isNotEmpty && !slots.contains(_time)) _time = slots.first;
    });
  }

  InputDecoration _inputDecoration() => InputDecoration(
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.primary, width: 1.5),
    ),
  );

  static String _monthFull(int m) => [
    '',
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ][m];
}

class _FormLabel extends StatelessWidget {
  final String text;
  const _FormLabel(this.text);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          letterSpacing: 0.3,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final IconData icon;
  final Color color, bg, border;
  final String title, body;
  const _NoticeCard({
    required this.icon,
    required this.color,
    required this.bg,
    required this.border,
    required this.title,
    required this.body,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
