import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/appointments/appointment_model.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/home/donor_progress.dart';
import '../../features/map/centre_model.dart';
import '../widgets/page_banner.dart';
import '../widgets/section_card.dart';

/// Bookings across all centres. Mark who came, who did not, or cancel.
class AdminAppointmentsPage extends StatefulWidget {
  const AdminAppointmentsPage({super.key});

  @override
  State<AdminAppointmentsPage> createState() => _AdminAppointmentsPageState();
}

class _AdminAppointmentsPageState extends State<AdminAppointmentsPage> {
  String? _centreId;

  /// The sections that are open. Confirmed starts open.
  final _open = <AppointmentOutcome>{AppointmentOutcome.confirmed};

  static const _sections = [
    AppointmentOutcome.confirmed,
    AppointmentOutcome.completed,
    AppointmentOutcome.noShow,
    AppointmentOutcome.cancelled,
  ];

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  String get _admin => context.read<AuthProvider>().user?.name ?? 'Admin';

  /// Asks, then runs [change]. Shows [done] after, or the problem if the
  /// data moved on in the meantime.
  Future<void> _act({
    required String title,
    required String message,
    required String action,
    required void Function(AdminProvider) change,
    required String done,
    String cancelLabel = 'Cancel',
    bool destructive = false,
  }) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: title,
      message: message,
      confirmLabel: action,
      cancelLabel: cancelLabel,
      isDestructive: destructive,
    );
    if (ok != true || !mounted) return;
    try {
      change(context.read<AdminProvider>());
      _say(done);
    } on StateError catch (e) {
      _say(e.message);
    }
  }

  void _complete(AdminProvider admin, AdminAppointment a, String name) {
    final warning = admin.appointmentWarning(a.id);
    _act(
      title: "Record $name's donation?",
      message:
          'This adds one donation to their record and starts their '
          'rest period.'
          '${warning == null ? '' : '\n\nHeads-up: $warning'}',
      action: 'Record donation',
      change: (p) => p.completeAppointment(a.id, by: _admin),
      done: '$name: donation recorded. Rest period started.',
    );
  }

  /// Asks for the donor's code. A right code goes on to record the donation.
  Future<void> _checkIn(
    AdminProvider admin,
    AdminAppointment a,
    String name,
  ) async {
    final typed = await showDialog<String>(
      context: context,
      builder: (_) => _CodeDialog(name: name),
    );
    if (typed == null || !mounted) return;
    if (!checkInCodeMatches(a.id, typed)) {
      _say('That code is not right. Ask $name to check the app.');
      return;
    }
    _complete(admin, a, name);
  }

  void _noShow(AdminAppointment a, String name) => _act(
    title: 'Mark $name as a no-show?',
    message: 'They did not come to this appointment.',
    action: 'Mark no-show',
    change: (p) => p.markNoShow(a.id, by: _admin),
    done: '$name marked as a no-show.',
  );

  void _cancel(AdminAppointment a, String name) => _act(
    title: 'Cancel this appointment?',
    message: "$name's booking will be cancelled.",
    action: 'Cancel appointment',
    cancelLabel: 'Keep it',
    destructive: true,
    change: (p) => p.cancelAppointment(a.id, by: _admin),
    done: 'Appointment cancelled.',
  );

  /// "Today, 9:30 AM", "Tomorrow, 10:00 AM", "Yesterday, ...", "Sat, 7 Nov, ..."
  static String _when(AdminProvider admin, DateTime t) {
    final day = DateTime(t.year, t.month, t.day);
    final diff = day.difference(admin.today).inDays;
    final word = switch (diff) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => weekdayDate(t),
    };
    return '$word, ${timeLabel(t)}';
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (context.watch<AdminProvider>().appointmentError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.watch<AdminProvider>().appointmentError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        PageBanner(
          icon: Icons.event,
          child: Text(
            'Appointments',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${admin.totalAppointments} appointments',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(width: 8),
            DropdownButton<String?>(
              value: _centreId,
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All centres'),
                ),
                for (final id in admin.appointmentCentreIds)
                  DropdownMenuItem<String?>(
                    value: id,
                    child: Text(CentreModel.byId(id)?.name ?? id),
                  ),
              ],
              onChanged: (v) => setState(() => _centreId = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // One section for each result. Confirmed is open, because that is
        // where the work is. The rest open with a tap.
        for (final s in _sections)
          _section(
            admin,
            s,
            admin.appointments(centreId: _centreId, status: s),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
            'Completed adds a donation to the donor and starts their rest '
            'period. You can mark Completed or No-show only on the day.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  /// One result's section: a header with the count, and the table below it.
  Widget _section(
    AdminProvider admin,
    AppointmentOutcome status,
    List<AdminAppointment> list,
  ) {
    final open = _open.contains(status);
    final confirmed = status == AppointmentOutcome.confirmed;
    // Confirmed: the soonest first. The rest: the latest first.
    final rows = confirmed ? list : list.reversed.toList();
    final (fg, bg) = switch (status) {
      AppointmentOutcome.confirmed => (AppColors.info, AppColors.infoLight),
      AppointmentOutcome.completed => (
        AppColors.success,
        AppColors.successLight,
      ),
      AppointmentOutcome.noShow => (AppColors.warning, AppColors.warningLight),
      AppointmentOutcome.cancelled => (
        AppColors.textSecondary,
        AppColors.background,
      ),
    };
    final icon = switch (status) {
      AppointmentOutcome.confirmed => Icons.event_available,
      AppointmentOutcome.completed => Icons.check_circle_outline,
      AppointmentOutcome.noShow => Icons.person_off_outlined,
      AppointmentOutcome.cancelled => Icons.cancel_outlined,
    };

    return SectionCard(
      title: status.label,
      count: rows.length,
      icon: icon,
      color: fg,
      background: bg,
      open: open,
      onToggle: () =>
          setState(() => open ? _open.remove(status) : _open.add(status)),
      builder: () => SectionTable(
        minWidth: confirmed ? 980 : 700,
        table: DataTable(
          columns: [
            const DataColumn(label: Text('When')),
            const DataColumn(label: Text('Donor')),
            const DataColumn(label: Text('Donation')),
            const DataColumn(label: Text('Centre')),
            if (confirmed) const DataColumn(label: Text('')),
          ],
          rows: [for (final a in rows) _row(admin, a)],
        ),
      ),
    );
  }

  DataRow _row(AdminProvider admin, AdminAppointment a) {
    final name = admin.donorById(a.donorId)?.name ?? a.donorId;
    final confirmed = a.status == AppointmentOutcome.confirmed;
    final warning = confirmed ? admin.appointmentWarning(a.id) : null;
    final started = admin.hasStarted(a);

    return DataRow(
      cells: [
        DataCell(Text(_when(admin, a.dateTime))),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (a.healthChecked)
                const Tooltip(
                  message: 'The donor answered the health questions',
                  child: Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.fact_check_outlined,
                      size: 18,
                      color: AppColors.success,
                    ),
                  ),
                ),
              if (warning != null)
                Tooltip(
                  message: warning,
                  child: const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: AppColors.warning,
                    ),
                  ),
                ),
            ],
          ),
        ),
        DataCell(Text(a.type.label)),
        DataCell(Text(CentreModel.byId(a.centreId)?.name ?? a.centreId)),
        if (confirmed)
          DataCell(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: started ? '' : 'Only on the day',
                  child: FilledButton(
                    onPressed: started ? () => _complete(admin, a, name) : null,
                    child: const Text('Completed'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: started
                      ? 'Check in with the donor\'s code'
                      : 'Only on the day',
                  onPressed: started ? () => _checkIn(admin, a, name) : null,
                  icon: const Icon(Icons.how_to_reg),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: started ? '' : 'Only on the day',
                  child: OutlinedButton(
                    onPressed: started ? () => _noShow(a, name) : null,
                    child: const Text('No-show'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => _cancel(a, name),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Asks staff to type the code the donor shows. Pops the typed text.
class _CodeDialog extends StatefulWidget {
  final String name;
  const _CodeDialog({required this.name});

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Check in ${widget.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Type the code on the donor\'s phone.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('checkInField'),
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Check-in code'),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Check in'),
        ),
      ],
    );
  }
}
