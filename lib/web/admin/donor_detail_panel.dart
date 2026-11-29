import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/appointments/appointment_model.dart';
import '../widgets/panel_header.dart';
import '../widgets/request_widgets.dart';
import '../widgets/side_panel.dart';
import 'donor_status_pill.dart';

/// Opens one donor's record in a panel on the right.
Future<void> showDonorPanel(BuildContext context, String donorId) =>
    showSidePanel(context, DonorDetailPanel(donorId: donorId), width: 400);

class DonorDetailPanel extends StatefulWidget {
  final String donorId;
  const DonorDetailPanel({super.key, required this.donorId});

  @override
  State<DonorDetailPanel> createState() => _DonorDetailPanelState();
}

class _DonorDetailPanelState extends State<DonorDetailPanel> {
  DonorEligibility? _result;

  void _verify() => setState(
    () => _result = context.read<AdminProvider>().verifyEligibility(
      widget.donorId,
    ),
  );

  Future<void> _toggle(DonorRecord d) async {
    final admin = context.read<AdminProvider>();
    final by = context.read<AuthProvider>().user?.name ?? 'Admin';
    if (d.isActive) {
      final ok = await ConfirmationDialog.show(
        context,
        title: 'Disable ${d.name}?',
        message:
            'They will not be able to log in or get emergency alerts '
            'until you enable the account again.',
        confirmLabel: 'Disable account',
        isDestructive: true,
      );
      if (ok != true || !mounted) return;
    }
    admin.setDonorActive(d.id, !d.isActive, by: by);
    // The old check no longer matches the account.
    setState(() => _result = null);
  }

  Future<void> _delete(DonorRecord d) async {
    final admin = context.read<AdminProvider>();
    final by = context.read<AuthProvider>().user?.name ?? 'Admin';
    final nav = Navigator.of(context);
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Delete ${d.name}?',
      message:
          'This deletes their profile and campaign sign-ups for good. '
          'Past bookings stay in the records. They can sign up again with '
          'the same email. To only stop them logging in, use Disable.',
      confirmLabel: 'Delete account',
      isDestructive: true,
    );
    if (ok != true || !mounted) return;
    admin.removeDonor(d.id, by: by);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final d = admin.donorById(widget.donorId);
    if (d == null) {
      return const Center(child: Text('This donor no longer exists.'));
    }
    final days = admin.daysSinceLastDonation(d);
    final history = admin.auditFor(d.id);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PanelHeader(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  d.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Row(
          children: [
            BloodTypeTag(d.bloodGroup),
            const SizedBox(width: 8),
            DonorStatusPill(admin.statusOf(d)),
          ],
        ),
        const SizedBox(height: 16),
        _Fact('Age', '${admin.ageOf(d)}'),
        _Fact('Donations', '${d.donationCount}'),
        _Fact(
          'Last donation',
          days == null
              ? 'Never'
              : '$days days ago · ${d.lastDonationType?.label ?? ''}',
        ),
        _Fact('Email', d.email),
        // IC and phone are masked on screen on purpose.
        _Fact('IC number', d.maskedIc),
        _Fact('Phone', d.maskedPhone),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'IC and phone are hidden to protect donors.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _verify,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Verify eligibility'),
            ),
            d.isActive
                ? OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    onPressed: () => _toggle(d),
                    icon: const Icon(Icons.block),
                    label: const Text('Disable account'),
                  )
                : FilledButton.icon(
                    onPressed: () => _toggle(d),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Enable account'),
                  ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () => _delete(d),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete account'),
            ),
          ],
        ),
        if (_result != null) _Result(result: _result!),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('History', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final e in history)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(e.message),
              subtitle: Text('by ${e.by} · ${timeAgo(e.at)}'),
            ),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  final String label;
  final String value;
  const _Fact(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final DonorEligibility result;
  const _Result({required this.result});

  @override
  Widget build(BuildContext context) {
    final ok = result.isEligible;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ok ? AppColors.successLight : AppColors.warningLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final i in result.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    i.passed ? Icons.check_circle : Icons.cancel,
                    size: 18,
                    color: i.passed ? AppColors.success : AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i.label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          i.detail,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const Divider(),
          Text(
            ok
                ? 'Eligible. The nurse still screens every donor on the day.'
                : 'Not eligible right now.',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
