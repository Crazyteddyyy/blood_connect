import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/auth/auth_provider.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';
import '../features/map/centre_model.dart';
import 'hospital_shell.dart';
import 'widgets/request_widgets.dart';

/// The first page: key numbers, and the requests that need attention.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final hospital = context.watch<HospitalProvider>();
    final user = context.watch<AuthProvider>().user;
    final name = CentreModel.byId(hospital.hospitalId)?.name ?? '';
    final active = hospital.activeRequests;
    final lowTypes = hospital.bankStock
        .where((s) => s.level != StockLevel.good)
        .length;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hello, ${user?.name ?? ''}',
                      style: Theme.of(context).textTheme.headlineSmall),
                  Text(name),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => HospitalShell.newRequest(context),
              icon: const Icon(Icons.add),
              label: const Text('New Request'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _Kpi(label: 'Open requests', value: '${hospital.openCount}'),
            _Kpi(
                label: 'Donors on the way',
                value: '${hospital.donorsOnTheWay}'),
            _Kpi(
                label: 'Filled this month',
                value: '${hospital.filledThisMonth}'),
            _Kpi(
              label: 'Blood types low at the bank',
              value: '$lowTypes',
              onTap: () => HospitalShell.goTo(context, HospitalPage.bank),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Text('Active requests',
                style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            TextButton(
              onPressed: () =>
                  HospitalShell.goTo(context, HospitalPage.requests),
              child: const Text('Open all'),
            ),
          ],
        ),
        Card(
          child: active.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No active requests. Post one when a patient '
                      'needs blood.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 640),
                    child: DataTable(
                      showCheckboxColumn: false,
                      columns: const [
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('Urgency')),
                        DataColumn(label: Text('Posted')),
                        DataColumn(label: Text('Progress')),
                        DataColumn(label: Text('Status')),
                      ],
                      rows: [
                        for (final r in active)
                          DataRow(
                            onSelectChanged: (_) =>
                                HospitalShell.openRequest(context, r.id),
                            cells: [
                              DataCell(BloodTypeTag(r.bloodGroup)),
                              DataCell(Text(r.urgency.label)),
                              DataCell(Text(timeAgo(r.postedAt))),
                              DataCell(RequestProgress(r)),
                              DataCell(StatusPill(r.status)),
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

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _Kpi({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(label,
                    style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
