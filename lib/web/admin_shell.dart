import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/admin/admin_provider.dart';
import '../features/auth/auth_provider.dart';
import '../features/map/centre_model.dart';
import 'admin/admin_appointments_page.dart';
import 'admin/admin_campaigns_page.dart';
import 'admin/admin_donors_page.dart';
import 'admin/admin_hospitals_page.dart';
import 'admin/admin_reports_page.dart';
import 'admin/admin_requests_page.dart';
import 'settings_page.dart';
import 'widgets/staff_rail.dart';

/// The blood bank this admin works at. Fake for now.
/// TODO(firebase): comes from the admin's user record.
const bloodBankCentreId = 'pdn';

/// The pages in the admin side menu, in order.
enum AdminPage {
  dashboard,
  donors,
  campaigns,
  appointments,
  requests,
  reports,
  hospitals,
  settings,
}

extension AdminPageInfo on AdminPage {
  String get label => switch (this) {
        AdminPage.dashboard => 'Dashboard',
        AdminPage.donors => 'Donors',
        AdminPage.campaigns => 'Campaigns',
        AdminPage.appointments => 'Appointments',
        AdminPage.requests => 'Requests',
        AdminPage.reports => 'Reports',
        AdminPage.hospitals => 'Hospitals',
        AdminPage.settings => 'Settings',
      };

  IconData get icon => switch (this) {
        AdminPage.dashboard => Icons.dashboard_outlined,
        AdminPage.donors => Icons.people_outline,
        AdminPage.campaigns => Icons.campaign_outlined,
        AdminPage.appointments => Icons.event_outlined,
        AdminPage.requests => Icons.emergency_outlined,
        AdminPage.reports => Icons.bar_chart,
        AdminPage.hospitals => Icons.local_hospital_outlined,
        AdminPage.settings => Icons.settings_outlined,
      };
}

/// Side menu on the left, the chosen page on the right.
/// Only a logged-in Blood Bank Admin ever sees this.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  /// Switches page from anywhere inside the shell.
  /// Returns false outside the shell.
  static bool goTo(BuildContext context, AdminPage page) {
    final s = context.findAncestorStateOfType<_AdminShellState>();
    if (s == null) return false;
    s._select(page);
    return true;
  }

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminPage _page = AdminPage.dashboard;

  void _select(AdminPage p) => setState(() => _page = p);

  @override
  Widget build(BuildContext context) {
    final asking = context.watch<AdminProvider>().activeRequestCount;
    return Scaffold(
      body: Row(
        children: [
          StaffRail(
            roleLabel: 'Blood Bank Admin',
            selectedIndex: _page.index,
            onSelected: (i) => _select(AdminPage.values[i]),
            items: [
              for (final p in AdminPage.values)
                RailItem(p.label, p.icon,
                    badge: p == AdminPage.requests ? asking : 0),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final bank = CentreModel.byId(bloodBankCentreId)?.name ?? bloodBankCentreId;
    return switch (_page) {
      AdminPage.dashboard => _Welcome(bank: bank),
      AdminPage.donors => const AdminDonorsPage(),
      AdminPage.campaigns => const AdminCampaignsPage(),
      AdminPage.appointments => const AdminAppointmentsPage(),
      AdminPage.requests => const AdminRequestsPage(),
      AdminPage.reports => const AdminReportsPage(),
      AdminPage.hospitals => const AdminHospitalsPage(),
      AdminPage.settings => SettingsPage(
          workplace: bank,
          roleLabel: 'Blood Bank Admin',
          workplaceIcon: Icons.bloodtype_outlined,
        ),
    };
  }
}

/// Stand-in Dashboard until the numbers exist (Part 2 onwards).
class _Welcome extends StatelessWidget {
  final String bank;
  const _Welcome({required this.bank});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Hello, ${user?.name ?? ''}',
            style: Theme.of(context).textTheme.headlineSmall),
        Text(bank),
        const SizedBox(height: 16),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Your pages are in the menu on the left. '
                'They fill in over the next parts.'),
          ),
        ),
      ],
    );
  }
}
