import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/appointments/appointment_model.dart';
import '../../features/hospital/blood_compatibility.dart';
import '../widgets/request_widgets.dart';
import 'demo_data_menu.dart';
import 'donor_detail_panel.dart';
import '../widgets/page_banner.dart';
import '../widgets/section_card.dart';

/// Every registered donor. Search, filter, and open one to check
/// eligibility or switch the account off.
class AdminDonorsPage extends StatefulWidget {
  const AdminDonorsPage({super.key});

  @override
  State<AdminDonorsPage> createState() => _AdminDonorsPageState();
}

class _AdminDonorsPageState extends State<AdminDonorsPage> {
  final _search = TextEditingController();
  String? _type;

  /// The sections that are open. Donors who can give, and those resting,
  /// start open.
  final _open = <DonorStatus>{DonorStatus.eligible, DonorStatus.resting};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// True while a name or blood type is being looked for.
  bool get _filtering => _search.text.trim().isNotEmpty || _type != null;

  Widget _section(AdminProvider admin, DonorStatus status) {
    final list = admin.donors(
      query: _search.text,
      bloodGroup: _type,
      status: status,
    );
    final (fg, bg, icon) = switch (status) {
      DonorStatus.eligible => (
        AppColors.success,
        AppColors.successLight,
        Icons.check_circle_outline,
      ),
      DonorStatus.resting => (
        AppColors.warning,
        AppColors.warningLight,
        Icons.hourglass_bottom,
      ),
      DonorStatus.ageOut => (
        AppColors.warning,
        AppColors.warningLight,
        Icons.cake_outlined,
      ),
      DonorStatus.disabled => (
        AppColors.textSecondary,
        AppColors.background,
        Icons.block,
      ),
    };
    // While looking for someone, every section with a match is open, so the
    // match is never hidden.
    final forced = _filtering && list.isNotEmpty;
    final open = forced || _open.contains(status);
    return SectionCard(
      title: status.label,
      count: list.length,
      icon: icon,
      color: fg,
      background: bg,
      open: open,
      onToggle: () {
        if (forced) return;
        setState(() => open ? _open.remove(status) : _open.add(status));
      },
      builder: () => SectionTable(
        minWidth: 620,
        table: DataTable(
          showCheckboxColumn: false,
          columns: const [
            DataColumn(label: Text('Donor')),
            DataColumn(label: Text('Type')),
            DataColumn(label: Text('Donations'), numeric: true),
            DataColumn(label: Text('Last donation')),
          ],
          rows: [
            for (final d in list)
              DataRow(
                onSelectChanged: (_) => showDonorPanel(context, d.id),
                cells: [
                  DataCell(
                    Text(
                      d.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(BloodTypeTag(d.bloodGroup)),
                  DataCell(Text('${d.donationCount}')),
                  DataCell(Text(_last(admin, d))),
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
    final shown = admin.donors(query: _search.text, bloodGroup: _type);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (admin.donorError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              admin.donorError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        PageBanner(
          icon: Icons.favorite,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Donors',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Text(
                '${shown.length} of ${admin.totalDonors}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(width: 12),
              const DemoDataMenu(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 240,
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Search by name',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    DropdownButton<String?>(
                      value: _type,
                      hint: const Text('Blood type'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All blood types'),
                        ),
                        for (final t in BloodCompatibility.types)
                          DropdownMenuItem<String?>(value: t, child: Text(t)),
                      ],
                      onChanged: (v) => setState(() => _type = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_filtering && shown.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No donors match.'),
            ),
          ),
        for (final s in DonorStatus.values.reversed) _section(admin, s),
      ],
    );
  }

  static String _last(AdminProvider admin, DonorRecord d) {
    final days = admin.daysSinceLastDonation(d);
    if (days == null) return 'Never';
    return '$days days ago · ${d.lastDonationType?.label ?? ''}';
  }
}
