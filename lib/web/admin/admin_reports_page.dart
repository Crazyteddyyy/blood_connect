import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/home/donor_progress.dart';
import '../widgets/page_banner.dart';
import 'report_charts.dart';

/// The numbers, counted from the data right now.
class AdminReportsPage extends StatelessWidget {
  const AdminReportsPage({super.key});

  Future<void> _copy(BuildContext context, AdminReport report) async {
    await Clipboard.setData(ClipboardData(text: report.toCsv()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Report copied. Paste it into Excel or Google Sheets.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    // Watching rebuilds the numbers whenever the data changes.
    final report = context.watch<AdminProvider>().buildReport();
    final d = report.generatedAt;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageBanner(
          icon: Icons.bar_chart,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Reports',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _copy(context, report),
                icon: const Icon(Icons.copy),
                label: const Text('Copy as CSV'),
              ),
            ],
          ),
        ),
        Text(
          'As of ${weekdayDate(d)} ${d.year}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        _Charts(admin: context.watch<AdminProvider>()),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final section in report.sections)
              SizedBox(
                width: 420,
                child: _SectionCard(
                  title: section,
                  rows: report.inSection(section),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// The three charts at the top of the Reports page.
class _Charts extends StatelessWidget {
  final AdminProvider admin;
  const _Charts({required this.admin});

  @override
  Widget build(BuildContext context) {
    final byType = admin.donorsByBloodType;
    final byMonth = admin.donationsByMonth();
    final statusColors = {
      AppointmentOutcome.confirmed: AppColors.info,
      AppointmentOutcome.completed: AppColors.success,
      AppointmentOutcome.noShow: AppColors.warning,
      AppointmentOutcome.cancelled: AppColors.error,
    };

    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        ChartCard(
          title: 'Donors by blood type',
          child: BarChart(
            key: const Key('bloodTypeChart'),
            items: [
              for (final e in byType.entries)
                ChartItem(e.key, e.value, AppColors.primary),
            ],
          ),
        ),
        ChartCard(
          title: 'Donations per month',
          child: BarChart(
            key: const Key('monthlyChart'),
            items: [
              for (final e in byMonth.entries)
                ChartItem(_months[e.key.month - 1], e.value, AppColors.success),
            ],
          ),
        ),
        ChartCard(
          title: 'Appointments',
          child: DonutChart(
            key: const Key('appointmentChart'),
            items: [
              for (final s in AppointmentOutcome.values)
                ChartItem(
                  s.label,
                  admin.countAppointments(s),
                  statusColors[s]!,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<ReportRow> rows;
  const _SectionCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(child: Text(r.item)),
                    if (r.share != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: SizedBox(
                          width: 90,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: r.share,
                              minHeight: 6,
                              backgroundColor: AppColors.divider,
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Text(
                      r.value,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
