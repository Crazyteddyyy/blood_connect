import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/hospital/blood_compatibility.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';
import 'widgets/panel_header.dart';
import 'widgets/request_widgets.dart';

enum _Tab { responses, donors, bank }

/// Everything about one request: who is coming, who else to alert,
/// what the blood bank can send, and a way to close it.
class RequestDetailPanel extends StatefulWidget {
  final String requestId;

  const RequestDetailPanel({super.key, required this.requestId});

  @override
  State<RequestDetailPanel> createState() => _RequestDetailPanelState();
}

class _RequestDetailPanelState extends State<RequestDetailPanel> {
  _Tab _tab = _Tab.responses;

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  /// Runs a change. If the data moved on in the meantime (for example a
  /// closed request), says so instead of crashing.
  void _run(void Function() change) {
    try {
      change();
    } on StateError catch (e) {
      _say(e.message);
    } on ArgumentError catch (e) {
      _say('${e.message ?? 'Could not do that.'}');
    }
  }

  Future<void> _confirmDonated(HospitalRequest r, DonorResponse x) async {
    final ok = await _confirm(
      title: 'Mark ${x.donorName} as donated?',
      message: 'This counts toward the ${r.donorsNeeded} donors you need.',
      action: 'Mark donated',
    );
    if (ok != true || !mounted) return;
    _run(() {
      final h = context.read<HospitalProvider>();
      h.markDonated(r.id, x.donorId);
      if (h.byId(r.id)!.status == RequestStatus.fulfilled) {
        _say('Request fully covered. Thank you!');
      }
    });
  }

  Future<void> _confirmClose(HospitalRequest r) async {
    final waiting = r.onTheWay;
    final ok = await _confirm(
      title: 'Close this request?',
      message: waiting == 0
          ? 'No more donors will be asked.'
          : '$waiting ${waiting == 1 ? 'donor is' : 'donors are'} on the way. '
              'They will be told they are no longer needed.',
      action: 'Close request',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    _run(() {
      context.read<HospitalProvider>().closeRequest(r.id);
      _say('Request closed.');
    });
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String action,
    bool destructive = false,
  }) =>
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                  : null,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HospitalProvider>();
    final r = h.byId(widget.requestId);
    if (r == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('This request no longer exists.'),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PanelHeader(child: _Header(request: r)),
            const SizedBox(height: 16),
            SegmentedButton<_Tab>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: _Tab.responses,
                    label: Text('Responses (${r.responses.length})')),
                const ButtonSegment(
                    value: _Tab.donors, label: Text('Find Donors')),
                const ButtonSegment(
                    value: _Tab.bank, label: Text('Blood Bank')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 12),
            switch (_tab) {
              _Tab.responses => _Responses(
                  request: r,
                  onArrived: (x) => _run(() => context
                      .read<HospitalProvider>()
                      .markArrived(r.id, x.donorId)),
                  onDonated: (x) => _confirmDonated(r, x),
                  // Offline only: online, donors answer from their phones.
                  onSimulate: context.read<HospitalProvider>().isLive
                      ? null
                      : () => _run(() {
                    final p = context.read<HospitalProvider>();
                    final next = p.suggestedDonors(r.id).firstOrNull;
                    if (next == null) {
                      _say('No more matching donors to simulate.');
                    } else {
                      p.addResponse(r.id, next);
                      _say('${next.name} said "I Will Donate".');
                    }
                  }),
                ),
              _Tab.donors => _FindDonors(
                  request: r,
                  onAlert: (d) => _run(() => context
                      .read<HospitalProvider>()
                      .alertDonor(r.id, d.id)),
                ),
              _Tab.bank => _BloodBank(
                  request: r,
                  onAsk: () => _run(
                      () => context.read<HospitalProvider>().askBloodBank(r.id)),
                ),
            },
            if (!r.isClosed) ...[
              const Divider(height: 32),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error),
                  onPressed: () => _confirmClose(r),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Close request'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final HospitalRequest request;
  const _Header({required this.request});

  @override
  Widget build(BuildContext context) {
    final r = request;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            BloodTypeTag(r.bloodGroup),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r.donorsNeeded} ${r.donorsNeeded == 1 ? 'donor' : 'donors'} needed',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Posted ${timeAgo(r.postedAt)} · ${r.urgency.label}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            StatusPill(r.status),
          ],
        ),
        if (r.note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(r.note),
          ),
        ],
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: r.progress,
            minHeight: 8,
            backgroundColor: AppColors.divider,
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${r.donated} of ${r.donorsNeeded} donated · ${r.onTheWay} on the way'
          '${r.isClosed ? '' : ' · ${r.stillNeeded} still needed'}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

// ─── Responses ────────────────────────────────────────────────────────────────

class _Responses extends StatelessWidget {
  final HospitalRequest request;
  final ValueChanged<DonorResponse> onArrived;
  final ValueChanged<DonorResponse> onDonated;
  final VoidCallback? onSimulate;

  const _Responses({
    required this.request,
    required this.onArrived,
    required this.onDonated,
    required this.onSimulate,
  });

  @override
  Widget build(BuildContext context) {
    final r = request;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (r.responses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No one has responded yet. '
                'Matching donors were alerted.'),
          ),
        for (final x in r.responses)
          _ResponseRow(
            response: x,
            enabled: !r.isClosed,
            onArrived: () => onArrived(x),
            onDonated: () => onDonated(x),
          ),
        if (!r.isClosed && onSimulate != null) ...[
          const SizedBox(height: 8),
          // Dev only: hidden once requests are kept online.
          TextButton.icon(
            onPressed: onSimulate,
            icon: const Icon(Icons.developer_mode, size: 16),
            label: const Text('Dev: simulate a donor saying "I Will Donate"'),
          ),
        ],
      ],
    );
  }
}

class _ResponseRow extends StatelessWidget {
  final DonorResponse response;
  final bool enabled;
  final VoidCallback onArrived;
  final VoidCallback onDonated;

  const _ResponseRow({
    required this.response,
    required this.enabled,
    required this.onArrived,
    required this.onDonated,
  });

  @override
  Widget build(BuildContext context) {
    final x = response;
    final trailing = switch (x.status) {
      ResponseStatus.onTheWay => [
          const _Chip('On the way', AppColors.info, AppColors.infoLight),
          OutlinedButton(
            onPressed: enabled ? onArrived : null,
            child: const Text('Arrived'),
          ),
        ],
      ResponseStatus.arrived => [
          const _Chip(
              'At the hospital', AppColors.warning, AppColors.warningLight),
          FilledButton(
            onPressed: enabled ? onDonated : null,
            child: const Text('Mark donated'),
          ),
        ],
      ResponseStatus.donated => [
          const _Chip('Donated', AppColors.success, AppColors.successLight),
        ],
      ResponseStatus.cancelled => [
          const _Chip('Cancelled', AppColors.textSecondary,
              AppColors.background),
        ],
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.background,
            child: Text(x.donorName[0]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${x.donorName} · ${x.bloodGroup}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  // ignore: prefer_interpolation_to_compose_strings
                  (x.distanceKm > 0
                      ? '${x.distanceKm} km away · about ${x.driveMinutes} min · '
                      : '') +
                      'answered ${timeAgo(x.respondedAt)}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: trailing,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  const _Chip(this.text, this.fg, this.bg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(text,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

// ─── Find donors ──────────────────────────────────────────────────────────────

class _FindDonors extends StatelessWidget {
  final HospitalRequest request;
  final ValueChanged<DonorCandidate> onAlert;

  const _FindDonors({required this.request, required this.onAlert});

  @override
  Widget build(BuildContext context) {
    final r = request;
    if (r.isClosed) return const Text('This request is closed.');
    final h = context.watch<HospitalProvider>();
    final donors = h.suggestedDonors(r.id);
    final safe = BloodCompatibility.safeDonorsFor(r.bloodGroup).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Safe types for ${r.bloodGroup}: $safe',
            style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        if (donors.isEmpty)
          const Text('Every matching donor nearby has been alerted '
              'or has answered.'),
        for (final d in donors)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.background,
                  child: Text(d.name[0]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${d.name} · ${d.bloodGroup}',
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                      Text(d.distanceKm > 0 ? '${d.distanceKm} km away · can donate now' : 'Can donate now',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                if (r.alertedDonorIds.contains(d.id))
                  const _Chip(
                      'Alerted', AppColors.success, AppColors.successLight)
                else
                  OutlinedButton(
                    onPressed: () => onAlert(d),
                    child: const Text('Alert'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        const Text(
          'Phone numbers stay hidden. You contact donors through the app.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

// ─── Blood bank ───────────────────────────────────────────────────────────────

class _BloodBank extends StatelessWidget {
  final HospitalRequest request;
  final VoidCallback onAsk;

  const _BloodBank({required this.request, required this.onAsk});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final h = context.watch<HospitalProvider>();
    final safe = BloodCompatibility.safeDonorsFor(r.bloodGroup);
    final stock = h.bankStock.where((s) => safe.contains(s.bloodGroup));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Stock of types safe for ${r.bloodGroup}:',
            style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in stock)
              _Chip(
                '${s.bloodGroup}: ${s.units} units',
                switch (s.level) {
                  StockLevel.good => AppColors.success,
                  StockLevel.low => AppColors.warning,
                  StockLevel.critical => AppColors.error,
                },
                switch (s.level) {
                  StockLevel.good => AppColors.successLight,
                  StockLevel.low => AppColors.warningLight,
                  StockLevel.critical => AppColors.errorLight,
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (r.bankAsked)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              (r.bankUnitsOffered ?? 0) == 0
                  ? 'Blood bank replied: no matching stock to send right now.'
                  : 'Blood bank replied: ${r.bankUnitsOffered} '
                      '${r.bankUnitsOffered == 1 ? 'unit' : 'units'} '
                      'ready to send.',
            ),
          )
        else if (r.isClosed)
          const Text('This request is closed.')
        else
          OutlinedButton.icon(
            onPressed: onAsk,
            icon: const Icon(Icons.local_shipping_outlined),
            label: const Text('Ask blood bank for stock'),
          ),
      ],
    );
  }
}
