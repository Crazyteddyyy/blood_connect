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

/// The blood drives the blood bank runs: publish a new one, close one early.
class AdminCampaignsPage extends StatefulWidget {
  const AdminCampaignsPage({super.key});

  @override
  State<AdminCampaignsPage> createState() => _AdminCampaignsPageState();
}

class _AdminCampaignsPageState extends State<AdminCampaignsPage> {
  CampaignPhase? _phase;

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _new() async {
    final c = await showNewCampaignDialog(context);
    if (c == null || !mounted) return;
    setState(() => _phase = null); // so the new one is on screen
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
    final shown = admin.campaigns(phase: _phase);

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
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('All (${admin.totalCampaigns})'),
              selected: _phase == null,
              onSelected: (_) => setState(() => _phase = null),
            ),
            for (final p in CampaignPhase.values.reversed)
              ChoiceChip(
                label: Text('${p.label} (${admin.countPhase(p)})'),
                selected: _phase == p,
                onSelected: (_) => setState(() => _phase = p),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: shown.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No campaigns here.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 820),
                    child: DataTable(
                      dataRowMinHeight: 56,
                      dataRowMaxHeight: 72,
                      columns: const [
                        DataColumn(label: Text('Campaign')),
                        DataColumn(label: Text('Dates')),
                        DataColumn(label: Text('Needs')),
                        DataColumn(label: Text('Joined'), numeric: true),
                        DataColumn(label: Text('Status')),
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
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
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
                                  constraints: const BoxConstraints(
                                    maxWidth: 200,
                                  ),
                                  child: c.asksForAnyType
                                      ? const Text('Any type')
                                      : Wrap(
                                          spacing: 4,
                                          runSpacing: 4,
                                          children: [
                                            for (final g in c.bloodGroups)
                                              BloodTypeTag(g),
                                          ],
                                        ),
                                ),
                              ),
                              DataCell(Text('${c.joinedCount}')),
                              DataCell(_PhasePill(admin.phaseOf(c))),
                              DataCell(switch (admin.phaseOf(c)) {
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
                ),
        ),
      ],
    );
  }
}

class _PhasePill extends StatelessWidget {
  final CampaignPhase phase;
  const _PhasePill(this.phase);

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (phase) {
      CampaignPhase.active => (AppColors.success, AppColors.successLight),
      CampaignPhase.upcoming => (AppColors.info, AppColors.infoLight),
      CampaignPhase.ended => (AppColors.textSecondary, AppColors.background),
      CampaignPhase.closed => (AppColors.error, AppColors.errorLight),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        phase.label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
