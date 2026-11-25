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
import 'donor_status_pill.dart';
import '../widgets/page_banner.dart';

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
  DonorStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final shown = admin.donors(
      query: _search.text,
      bloodGroup: _type,
      status: _status,
    );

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
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('All (${admin.totalDonors})'),
                      selected: _status == null,
                      onSelected: (_) => setState(() => _status = null),
                    ),
                    for (final s in DonorStatus.values.reversed)
                      ChoiceChip(
                        label: Text('${s.label} (${admin.countWhere(s)})'),
                        selected: _status == s,
                        onSelected: (_) => setState(() => _status = s),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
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
        Card(
          child: shown.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No donors match.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 720),
                    child: DataTable(
                      showCheckboxColumn: false,
                      columns: const [
                        DataColumn(label: Text('Donor')),
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('Donations'), numeric: true),
                        DataColumn(label: Text('Last donation')),
                        DataColumn(label: Text('Status')),
                      ],
                      rows: [
                        for (final d in shown)
                          DataRow(
                            onSelectChanged: (_) =>
                                showDonorPanel(context, d.id),
                            cells: [
                              DataCell(
                                Text(
                                  d.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(BloodTypeTag(d.bloodGroup)),
                              DataCell(Text('${d.donationCount}')),
                              DataCell(Text(_last(admin, d))),
                              DataCell(DonorStatusPill(admin.statusOf(d))),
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

  static String _last(AdminProvider admin, DonorRecord d) {
    final days = admin.daysSinceLastDonation(d);
    if (days == null) return 'Never';
    return '$days days ago · ${d.lastDonationType?.label ?? ''}';
  }
}
