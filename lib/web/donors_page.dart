import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/appointments/appointment_model.dart';
import '../features/hospital/blood_compatibility.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';
import 'widgets/request_widgets.dart';
import 'widgets/page_banner.dart';
import 'widgets/section_card.dart';

/// Search registered donors who can safely give to a patient.
/// Hospitals see name, blood type, distance and rest period only.
/// Phone numbers and IC numbers are never shown.
class DonorsPage extends StatefulWidget {
  const DonorsPage({super.key});

  @override
  State<DonorsPage> createState() => _DonorsPageState();
}

class _DonorsPageState extends State<DonorsPage> {
  String? _type; // no default: pick the patient's type on purpose
  bool _canNow = true;
  bool _sameOnly = false;
  double _km = HospitalProvider.defaultMaxKm;
  final _search = TextEditingController();

  /// true = Ready to donate, false = Resting. Both start open.
  final _open = <bool>{true, false};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _alert(HospitalRequest r, DonorCandidate d) {
    try {
      context.read<HospitalProvider>().alertDonor(r.id, d.id);
      _say('${d.name} alerted for the ${r.bloodGroup} request.');
    } on StateError catch (e) {
      _say(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HospitalProvider>();
    final donors = _type == null
        ? const <DonorCandidate>[]
        : h
              .matchingDonors(
                _type!,
                maxKm: _km,
                canDonateNowOnly: _canNow,
                query: _search.text,
              )
              .where((d) => !_sameOnly || d.bloodGroup == _type)
              .toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageBanner(
          icon: Icons.group,
          child: Text(
            'Find Donors',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const Text(
          'Donors whose blood is safe for the patient are shown. '
          'That includes other types, such as O- for any patient.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Patient's blood type",
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in BloodCompatibility.types)
                      ChoiceChip(
                        label: Text(t),
                        selected: _type == t,
                        labelStyle: TextStyle(
                          color: _type == t
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                          color: Theme.of(context)
                              .colorScheme
                              .outline
                              .withValues(alpha: 0.7),
                        ),
                        onSelected: (_) => setState(() => _type = t),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: const Text('Same blood type only'),
                      selected: _sameOnly,
                      onSelected: (v) => setState(() => _sameOnly = v),
                    ),
                    FilterChip(
                      label: const Text('Can donate now'),
                      selected: _canNow,
                      onSelected: (v) => setState(() => _canNow = v),
                    ),
                    if (h.hasDistances)
                      SegmentedButton<double>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 5, label: Text('5 km')),
                          ButtonSegment(value: 10, label: Text('10 km')),
                          ButtonSegment(value: 20, label: Text('20 km')),
                        ],
                        selected: {_km},
                        onSelectionChanged: (s) =>
                            setState(() => _km = s.first),
                      ),
                    SizedBox(
                      width: 240,
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Search by name',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_type == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                "Pick the patient's blood type to see donors "
                'who can safely give.',
              ),
            ),
          )
        else ...[
          Text(
            '${donors.length} matching ${donors.length == 1 ? 'donor' : 'donors'}'
            ' · safe types: ${BloodCompatibility.safeDonorsFor(_type!).join(', ')}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          if (donors.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No one matches. Try a wider distance, or '
                  'turn off "Can donate now".',
                ),
              ),
            )
          else ...[
            _section(h, [
              for (final d in donors)
                if (h.restDaysLeft(d) == 0) d,
            ], ready: true),
            // Only there when someone is resting (the filter is off).
            if (donors.any((d) => h.restDaysLeft(d) > 0))
              _section(h, [
                for (final d in donors)
                  if (h.restDaysLeft(d) > 0) d,
              ], ready: false),
          ],
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Phone numbers stay hidden. You contact donors through the app.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ],
    );
  }

  /// Donors who can give now, or those still resting, with their table. The
  /// resting section only has people when "Can donate now" is turned off.
  Widget _section(
    HospitalProvider h,
    List<DonorCandidate> list, {
    required bool ready,
  }) {
    final open = _open.contains(ready);
    return SectionCard(
      title: ready ? 'Ready to donate' : 'Resting',
      count: list.length,
      icon: ready ? Icons.check_circle_outline : Icons.hourglass_bottom,
      color: ready ? AppColors.success : AppColors.warning,
      background: ready ? AppColors.successLight : AppColors.warningLight,
      open: open,
      emptyText: ready ? 'No one is ready to donate.' : 'No one is resting.',
      onToggle: () =>
          setState(() => open ? _open.remove(ready) : _open.add(ready)),
      builder: () => SectionTable(
        minWidth: 760,
        table: DataTable(
          columns: [
            const DataColumn(label: Text('Donor')),
            const DataColumn(label: Text('Type')),
            if (h.hasDistances)
              const DataColumn(label: Text('Distance'), numeric: true),
            const DataColumn(label: Text('Last donation')),
            const DataColumn(label: Text('Status')),
            const DataColumn(label: Text('')),
          ],
          rows: [
            for (final d in list)
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      d.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(BloodTypeTag(d.bloodGroup)),
                  if (h.hasDistances)
                    DataCell(
                      Text(d.distanceKm > 0 ? '${d.distanceKm} km' : '-'),
                    ),
                  DataCell(Text(_lastDonation(h, d))),
                  DataCell(_status(h, d)),
                  DataCell(
                    _AlertCell(donor: d, patientType: _type!, onAlert: _alert),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _lastDonation(HospitalProvider h, DonorCandidate d) {
    final days = h.daysSinceLastDonation(d);
    if (days == null) return 'Never';
    final kind = d.lastDonationType?.label ?? '';
    return '$days days ago · $kind';
  }

  Widget _status(HospitalProvider h, DonorCandidate d) {
    final left = h.restDaysLeft(d);
    if (left == 0) {
      return _Tag(
        'Can donate',
        AppColors.success,
        AppColors.successLight,
      );
    }
    return _Tag(
      'Rest $left more ${left == 1 ? 'day' : 'days'}',
      AppColors.warning,
      AppColors.warningLight,
    );
  }
}

/// The last column: Alert / Alerted / Responded / why not.
class _AlertCell extends StatelessWidget {
  final DonorCandidate donor;
  final String patientType;
  final void Function(HospitalRequest, DonorCandidate) onAlert;

  const _AlertCell({
    required this.donor,
    required this.patientType,
    required this.onAlert,
  });

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HospitalProvider>();
    if (!h.canDonateNow(donor)) return const SizedBox.shrink();

    final requests = h.activeRequestsFor(patientType);
    if (requests.isEmpty) {
      return Tooltip(
        message: 'Post a $patientType request first, then alert donors.',
        child: Text(
          'No open request',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    // Requests this donor has not been asked about or answered yet.
    final answered = requests.where(
      (r) => r.responses.any((x) => x.donorId == donor.id),
    );
    final todo = requests
        .where(
          (r) =>
              !r.alertedDonorIds.contains(donor.id) &&
              !r.responses.any((x) => x.donorId == donor.id),
        )
        .toList();

    if (todo.isEmpty) {
      return answered.isNotEmpty
          ? _Tag('Responded', AppColors.info, AppColors.infoLight)
          : _Tag('Alerted', AppColors.success, AppColors.successLight);
    }
    if (todo.length == 1) {
      return OutlinedButton(
        onPressed: () => onAlert(todo.first, donor),
        child: const Text('Alert'),
      );
    }
    return PopupMenuButton<HospitalRequest>(
      tooltip: 'Alert for which request?',
      onSelected: (r) => onAlert(r, donor),
      itemBuilder: (_) => [
        for (final r in todo)
          PopupMenuItem(
            value: r,
            child: Text(
              '${r.bloodGroup} · ${r.donorsNeeded} donors · '
              '${timeAgo(r.postedAt)}',
            ),
          ),
      ],
      child: const Chip(label: Text('Alert for…')),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  const _Tag(this.text, this.fg, this.bg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
