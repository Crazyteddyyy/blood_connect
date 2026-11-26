import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/hospital/hospital_models.dart';
import '../widgets/request_widgets.dart';
import 'publish_request_dialog.dart';
import 'request_detail_panel.dart';
import '../widgets/page_banner.dart';
import '../widgets/section_card.dart';

/// Every emergency request from every hospital and the blood bank.
/// Watch who is answering, publish one directly, or close one.
class AdminRequestsPage extends StatefulWidget {
  const AdminRequestsPage({super.key});

  @override
  State<AdminRequestsPage> createState() => _AdminRequestsPageState();
}

class _AdminRequestsPageState extends State<AdminRequestsPage> {
  /// The sections that are open. Requests still asking start open.
  final _open = <RequestStatus>{RequestStatus.open, RequestStatus.partlyFilled};

  Future<void> _publish() async {
    final r = await publishAndAnnounce(context);
    if (r != null && mounted) {
      // A new request is Open: make sure that section shows it.
      setState(() => _open.add(RequestStatus.open));
    }
  }

  Widget _section(AdminProvider admin, RequestStatus status) {
    final list = admin.requests(status: status);
    final (fg, bg, icon) = switch (status) {
      RequestStatus.open => (
        AppColors.error,
        AppColors.errorLight,
        Icons.emergency,
      ),
      RequestStatus.partlyFilled => (
        AppColors.warning,
        AppColors.warningLight,
        Icons.hourglass_bottom,
      ),
      RequestStatus.fulfilled => (
        AppColors.success,
        AppColors.successLight,
        Icons.check_circle_outline,
      ),
      RequestStatus.closed => (
        AppColors.textSecondary,
        AppColors.background,
        Icons.lock_outline,
      ),
    };
    final open = _open.contains(status);
    return SectionCard(
      title: status.label,
      count: list.length,
      icon: icon,
      color: fg,
      background: bg,
      open: open,
      onToggle: () =>
          setState(() => open ? _open.remove(status) : _open.add(status)),
      builder: () => SectionTable(
        minWidth: 800,
        table: DataTable(
          showCheckboxColumn: false,
          columns: const [
            DataColumn(label: Text('From')),
            DataColumn(label: Text('Type')),
            DataColumn(label: Text('Needed'), numeric: true),
            DataColumn(label: Text('Progress')),
            DataColumn(label: Text('On the way'), numeric: true),
            DataColumn(label: Text('Urgency')),
            DataColumn(label: Text('Posted')),
          ],
          rows: [
            for (final r in list)
              DataRow(
                onSelectChanged: (_) => showRequestPanel(context, r.id),
                cells: [
                  DataCell(
                    Text(
                      admin.sourceName(r.hospitalId),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(BloodTypeTag(r.bloodGroup)),
                  DataCell(Text('${r.donorsNeeded}')),
                  DataCell(RequestProgress(r)),
                  DataCell(Text('${r.onTheWay}')),
                  DataCell(Text(r.urgency.label)),
                  DataCell(Text(timeAgo(r.postedAt))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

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
        Text(
          '${admin.totalRequests} requests',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final s in RequestStatus.values) _section(admin, s),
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
