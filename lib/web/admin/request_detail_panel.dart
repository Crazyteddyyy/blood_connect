import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/hospital/hospital_models.dart';
import '../widgets/panel_header.dart';
import '../widgets/request_widgets.dart';
import '../widgets/side_panel.dart';

/// Opens one request in a panel on the right.
Future<void> showRequestPanel(BuildContext context, String requestId) =>
    showSidePanel(context, AdminRequestPanel(requestId: requestId));

/// A request, seen by the admin: who asked, who is answering. The hospital
/// runs the donors; the admin watches, and can close a request.
class AdminRequestPanel extends StatelessWidget {
  final String requestId;
  const AdminRequestPanel({super.key, required this.requestId});

  Future<void> _close(BuildContext context, HospitalRequest r) async {
    final waiting = r.onTheWay;
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Close this request?',
      message: waiting == 0
          ? 'No more donors will be asked.'
          : '$waiting ${waiting == 1 ? 'donor is' : 'donors are'} on the way. '
              'They will be told they are no longer needed.',
      confirmLabel: 'Close request',
      isDestructive: true,
    );
    if (ok != true || !context.mounted) return;
    try {
      context.read<AdminProvider>().closeRequest(r.id,
          by: context.read<AuthProvider>().user?.name ?? 'Admin');
    } on StateError catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final r = admin.requestById(requestId);
    if (r == null) {
      return const Center(child: Text('This request no longer exists.'));
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PanelHeader(
          child: Row(
            children: [
              BloodTypeTag(r.bloodGroup),
              const SizedBox(width: 12),
              Expanded(
                child: Text(admin.sourceName(r.hospitalId),
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: StatusPill(r.status)),
        const SizedBox(height: 16),
        _Fact('Donors needed', '${r.donorsNeeded}'),
        _Fact('Donated', '${r.donated}'),
        _Fact('Urgency', r.urgency.label),
        _Fact('Posted', timeAgo(r.postedAt)),
        _Fact('Donors alerted', '${r.alertedDonorIds.length}'),
        if (r.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(r.note),
          ),
        ],
        const SizedBox(height: 20),
        Text('Donors who answered (${r.responses.length})',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        if (r.responses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No one has answered yet.'),
          ),
        for (final x in r.responses)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: AppColors.background,
              child: Text(x.donorName[0]),
            ),
            title: Text('${x.donorName} · ${x.bloodGroup}'),
            subtitle: Text('answered ${timeAgo(x.respondedAt)}'),
            trailing: _ResponseChip(x.status),
          ),
        if (r.isActive) ...[
          const Divider(height: 32),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () => _close(context, r),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Close request'),
            ),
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
              width: 120,
              child: Text(label,
                  style: const TextStyle(color: AppColors.textSecondary))),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _ResponseChip extends StatelessWidget {
  final ResponseStatus status;
  const _ResponseChip(this.status);

  @override
  Widget build(BuildContext context) {
    final (text, fg, bg) = switch (status) {
      ResponseStatus.onTheWay => (
          'On the way',
          AppColors.info,
          AppColors.infoLight
        ),
      ResponseStatus.arrived => (
          'At the hospital',
          AppColors.warning,
          AppColors.warningLight
        ),
      ResponseStatus.donated => (
          'Donated',
          AppColors.success,
          AppColors.successLight
        ),
      ResponseStatus.cancelled => (
          'Cancelled',
          AppColors.textSecondary,
          AppColors.background
        ),
    };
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
