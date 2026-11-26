import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/home/donor_progress.dart';
import '../widgets/request_widgets.dart';
import 'new_campaign_dialog.dart';
import '../widgets/page_banner.dart';
import '../widgets/section_card.dart';

/// The blood drives the blood bank runs: publish a new one, close one early.
class AdminCampaignsPage extends StatefulWidget {
  const AdminCampaignsPage({super.key});

  @override
  State<AdminCampaignsPage> createState() => _AdminCampaignsPageState();
}

class _AdminCampaignsPageState extends State<AdminCampaignsPage> {
  /// The sections that are open. Running and coming campaigns start open.
  final _open = <CampaignPhase>{CampaignPhase.active, CampaignPhase.upcoming};

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _new() async {
    final c = await showNewCampaignDialog(context);
    if (c == null || !mounted) return;
    // So the new one is on screen.
    final phase = context.read<AdminProvider>().phaseOf(c);
    setState(() => _open.add(phase));
    _say('"${c.title}" published.');
  }

  Future<void> _close(AdminCampaign c) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Close "${c.title}"?',
      message:
          'Donors will no longer be able to join. '
          'This cannot be undone.',
      confirmLabel: 'Close campaign',
      isDestructive: true,
    );
    if (ok != true || !mounted) return;
    try {
      context.read<AdminProvider>().closeCampaign(
        c.id,
        by: context.read<AuthProvider>().user?.name ?? 'Admin',
      );
      _say('"${c.title}" closed.');
    } on StateError catch (e) {
      _say(e.message);
    }
  }

  Future<void> _remove(AdminCampaign c) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Remove "${c.title}"?',
      message:
          'This deletes the campaign and the ${c.joinedCount} '
          'joins for it. Donors stop seeing it two days after it finishes '
          'anyway. This cannot be undone.',
      confirmLabel: 'Remove campaign',
      isDestructive: true,
    );
    if (ok != true || !mounted) return;
    try {
      context.read<AdminProvider>().removeCampaign(
        c.id,
        by: context.read<AuthProvider>().user?.name ?? 'Admin',
      );
      _say('"${c.title}" removed.');
    } on StateError catch (e) {
      _say(e.message);
    }
  }

  static String _dates(AdminCampaign c) => c.startDate == c.endDate
      ? shortDate(c.startDate)
      : '${shortDate(c.startDate)} → ${shortDate(c.endDate)}';

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (context.watch<AdminProvider>().campaignError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.watch<AdminProvider>().campaignError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        PageBanner(
          icon: Icons.campaign,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Campaigns',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              FilledButton.icon(
                onPressed: _new,
                icon: const Icon(Icons.add),
                label: const Text('New Campaign'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${admin.totalCampaigns} campaigns',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final p in CampaignPhase.values.reversed) _section(admin, p),
      ],
    );
  }

  Widget _section(AdminProvider admin, CampaignPhase phase) {
    final shown = admin.campaigns(phase: phase);
    final (fg, bg, icon) = switch (phase) {
      CampaignPhase.active => (
        AppColors.success,
        AppColors.successLight,
        Icons.campaign,
      ),
      CampaignPhase.upcoming => (
        AppColors.info,
        AppColors.infoLight,
        Icons.event,
      ),
      CampaignPhase.ended => (
        AppColors.textSecondary,
        AppColors.background,
        Icons.event_busy,
      ),
      CampaignPhase.closed => (
        AppColors.error,
        AppColors.errorLight,
        Icons.lock_outline,
      ),
    };
    final open = _open.contains(phase);
    return SectionCard(
      title: phase.label,
      count: shown.length,
      icon: icon,
      color: fg,
      background: bg,
      open: open,
      onToggle: () =>
          setState(() => open ? _open.remove(phase) : _open.add(phase)),
      builder: () => SectionTable(
        minWidth: 720,
        table: DataTable(
          dataRowMinHeight: 56,
          dataRowMaxHeight: 72,
          columns: const [
            DataColumn(label: Text('Campaign')),
            DataColumn(label: Text('Dates')),
            DataColumn(label: Text('Needs')),
            DataColumn(label: Text('Joined'), numeric: true),
            DataColumn(label: Text('')),
          ],
          rows: [
            for (final c in shown)
              DataRow(
                cells: [
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          c.location,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DataCell(Text(_dates(c))),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 200),
                      child: c.asksForAnyType
                          ? const Text('Any type')
                          : Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                for (final g in c.bloodGroups) BloodTypeTag(g),
                              ],
                            ),
                    ),
                  ),
                  DataCell(Text('${c.joinedCount}')),
                  DataCell(switch (phase) {
                    CampaignPhase.active ||
                    CampaignPhase.upcoming => OutlinedButton(
                      onPressed: () => _close(c),
                      child: const Text('Close'),
                    ),
                    CampaignPhase.ended ||
                    CampaignPhase.closed => TextButton.icon(
                      onPressed: () => _remove(c),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                    ),
                  }),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
