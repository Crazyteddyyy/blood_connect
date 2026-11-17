import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/hospital/hospital_models.dart';
import '../widgets/request_widgets.dart';
import 'publish_request_dialog.dart';
import 'request_detail_panel.dart';
import '../widgets/page_banner.dart';

/// Every emergency request from every hospital and the blood bank.
/// Watch who is answering, publish one directly, or close one.
class AdminRequestsPage extends StatefulWidget {
  const AdminRequestsPage({super.key});

  @override
  State<AdminRequestsPage> createState() => _AdminRequestsPageState();
}

class _AdminRequestsPageState extends State<AdminRequestsPage> {
  RequestStatus? _status;

  Future<void> _publish() async {
    final r = await publishAndAnnounce(context);
    if (r != null && mounted) {
      setState(() => _status = null); // so the new one is on screen
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final shown = admin.requests(status: _status);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (context.watch<AdminProvider>().requestError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.watch<AdminProvider>().requestError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        PageBanner(
          icon: Icons.emergency,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Emergency Requests',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              FilledButton.icon(
                onPressed: _publish,
                icon: const Icon(Icons.add),
                label: const Text('Publish Request'),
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
              label: Text('All (${admin.totalRequests})'),
              selected: _status == null,
              onSelected: (_) => setState(() => _status = null),
            ),
            for (final s in RequestStatus.values)
              ChoiceChip(
                label: Text('${s.label} (${admin.countRequests(s)})'),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: shown.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No requests here.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 900),
                    child: DataTable(
                      showCheckboxColumn: false,
                      columns: const [
                        DataColumn(label: Text('From')),
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('Needed'), numeric: true),
                        DataColumn(label: Text('Progress')),
                        DataColumn(label: Text('On the way'), numeric: true),
                        DataColumn(label: Text('Urgency')),
                        DataColumn(label: Text('Posted')),
                        DataColumn(label: Text('Status')),
                      ],
                      rows: [
                        for (final r in shown)
                          DataRow(
                            onSelectChanged: (_) =>
                                showRequestPanel(context, r.id),
                            cells: [
                              DataCell(
                                Text(
                                  admin.sourceName(r.hospitalId),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(BloodTypeTag(r.bloodGroup)),
                              DataCell(Text('${r.donorsNeeded}')),
                              DataCell(RequestProgress(r)),
                              DataCell(Text('${r.onTheWay}')),
                              DataCell(Text(r.urgency.label)),
                              DataCell(Text(timeAgo(r.postedAt))),
                              DataCell(StatusPill(r.status)),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
            'Click a request to see who is answering.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}
