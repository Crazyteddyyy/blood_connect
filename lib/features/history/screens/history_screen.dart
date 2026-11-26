import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../auth/auth_provider.dart';
import '../donation_certificate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state.dart';
import '../../appointments/appointment_feed.dart';
import '../../appointments/appointment_model.dart';
import '../donation_record_model.dart';

class HistoryScreen extends StatelessWidget {
  /// Hands the finished certificate to the person. Tests pass their own.
  final CertificateSaver saver;

  const HistoryScreen({super.key, this.saver = shareCertificate});

  /// Makes the certificate PDF for one donation and offers it for saving.
  Future<void> _certificate(BuildContext context, DonationRecord r) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = context.read<AuthProvider>().user?.name ?? '';
    try {
      final fonts = await loadCertificateFonts();
      final bytes = await buildDonationCertificate(
        donorName: name,
        record: r,
        regular: fonts?.regular,
        bold: fonts?.bold,
      );
      await saver(bytes, certificateFileName(r));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not make the certificate. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = donationsOf(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Donation History')),
      body: records.isEmpty
          ? const EmptyState(icon: Icons.history, title: 'No donations yet')
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                _StatsRow(records: records),
                const SizedBox(height: 20),
                ..._buildTimeline(context, records),
              ],
            ),
    );
  }

  /// Timeline grouped by year, newest first.
  List<Widget> _buildTimeline(
    BuildContext context,
    List<DonationRecord> records,
  ) {
    final widgets = <Widget>[];
    int? currentYear;

    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      if (r.dateTime.year != currentYear) {
        currentYear = r.dateTime.year;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(bottom: 8, top: i == 0 ? 0 : 8),
            child: Text(
              '$currentYear',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
        );
      }

      final isLastInYear =
          i == records.length - 1 ||
          records[i + 1].dateTime.year != r.dateTime.year;

      widgets.add(
        _TimelineItem(
          record: r,
          showLine: !isLastInYear,
          onCertificate: () => _certificate(context, r),
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.pastAppointmentDetail,
            arguments: r.toAppointment(),
          ),
        ),
      );
    }
    return widgets;
  }
}

// ── Stats row ────────────────────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final List<DonationRecord> records;
  const _StatsRow({required this.records});

  @override
  Widget build(BuildContext context) {
    final totalMl = records.fold<int>(0, (sum, r) => sum + r.volumeMl);
    final litres = (totalMl / 1000).toStringAsFixed(1);
    // One donation can help up to 3 patients (red cells, plasma, platelets).
    final lives = records.length * 3;

    return Row(
      children: [
        _StatBox(value: '${records.length}', label: 'TOTAL'),
        const SizedBox(width: 10),
        _StatBox(value: '${litres}L', label: 'DONATED'),
        const SizedBox(width: 10),
        _StatBox(value: '$lives', label: 'LIVES'),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value;
  final String label;
  const _StatBox({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTextStyles.displayMedium.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Timeline item ────────────────────────────────────────────────────────────
class _TimelineItem extends StatelessWidget {
  final DonationRecord record;
  final bool showLine;
  final VoidCallback onTap;
  final VoidCallback onCertificate;
  const _TimelineItem({
    required this.record,
    required this.showLine,
    required this.onTap,
    required this.onCertificate,
  });

  Color get _dotColor {
    switch (record.donationType) {
      case DonationType.wholeBlood:
        return AppColors.primary;
      case DonationType.platelets:
        return AppColors.info;
      case DonationType.plasma:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = record.dateTime;
    final dateLabel = '${d.day} ${_monthShort(d.month)} ${d.year}';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dot + connecting line
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 18),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                if (showLine)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: 3),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${record.donationType.label} · ${record.centreName}',
                                style: AppTextStyles.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$dateLabel · ${record.volumeMl} mL',
                                style: AppTextStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Certificate (PDF)',
                          onPressed: onCertificate,
                          icon: const Icon(
                            Icons.workspace_premium_outlined,
                            color: AppColors.primary,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _monthShort(int m) => [
    '',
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
  ][m];
}
