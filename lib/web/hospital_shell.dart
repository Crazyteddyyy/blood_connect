import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/auth/auth_provider.dart';
import '../features/hospital/hospital_provider.dart';
import '../features/map/centre_model.dart';
import 'bank_page.dart';
import 'dashboard_page.dart';
import 'donors_page.dart';
import 'new_request_dialog.dart';
import 'requests_page.dart';
import 'settings_page.dart';
import 'widgets/staff_rail.dart';

/// The pages in the side menu, in order.
enum HospitalPage { dashboard, requests, donors, bank, settings }

extension HospitalPageInfo on HospitalPage {
  String get label => switch (this) {
        HospitalPage.dashboard => 'Dashboard',
        HospitalPage.requests => 'Requests',
        HospitalPage.donors => 'Find Donors',
        HospitalPage.bank => 'Blood Bank',
        HospitalPage.settings => 'Settings',
      };

  IconData get icon => switch (this) {
        HospitalPage.dashboard => Icons.dashboard_outlined,
        HospitalPage.requests => Icons.list_alt,
        HospitalPage.donors => Icons.group_outlined,
        HospitalPage.bank => Icons.account_balance_outlined,
        HospitalPage.settings => Icons.settings_outlined,
      };
}

/// Side menu on the left, the chosen page on the right.
class HospitalShell extends StatefulWidget {
  const HospitalShell({super.key});

  /// Switches page from anywhere inside the shell, e.g. a Dashboard
  /// button that opens Requests. Returns false outside the shell.
  static bool goTo(BuildContext context, HospitalPage page) {
    final s = context.findAncestorStateOfType<_HospitalShellState>();
    if (s == null) return false;
    s._select(page);
    return true;
  }

  /// Opens Requests with one request highlighted.
  static void openRequest(BuildContext context, String requestId) {
    context.findAncestorStateOfType<_HospitalShellState>()?._open(requestId);
  }

  /// Shows the New Request form. After posting, jumps to the new request.
  static Future<void> newRequest(BuildContext context) async {
    final posted = await showNewRequestDialog(context);
    if (posted == null || !context.mounted) return;
    final n = posted.alertedDonorIds.length;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(n == 0
            ? 'Posted. No matching donors nearby to alert.'
            : 'Posted. $n ${n == 1 ? 'donor' : 'donors'} alerted.'),
      ));
    openRequest(context, posted.id);
  }

  @override
  State<HospitalShell> createState() => _HospitalShellState();
}

class _HospitalShellState extends State<HospitalShell> {
  HospitalPage _page = HospitalPage.dashboard;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    // Start reading this hospital's requests now that staff are in.
    context
        .read<HospitalProvider>()
        .connect(
          forHospital: context.read<AuthProvider>().user?.hospitalId,
          hospitalName: context.read<AuthProvider>().user?.hospitalName,
        );
  }

  void _select(HospitalPage p) => setState(() => _page = p);

  void _open(String id) => setState(() {
        _page = HospitalPage.requests;
        _selectedId = id;
      });

  @override
  Widget build(BuildContext context) {
    final open = context.watch<HospitalProvider>().openCount;

    return Scaffold(
      body: Row(
        children: [
          StaffRail(
            roleLabel: 'Healthcare Provider',
            selectedIndex: _page.index,
            onSelected: (i) => _select(HospitalPage.values[i]),
            items: [
              for (final p in HospitalPage.values)
                RailItem(p.label, p.icon,
                    badge: p == HospitalPage.requests ? open : 0),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() => switch (_page) {
        HospitalPage.dashboard => const DashboardPage(),
        HospitalPage.requests => RequestsPage(
            selectedId: _selectedId,
            onSelect: (id) => setState(() => _selectedId = id),
          ),
        HospitalPage.donors => const DonorsPage(),
        HospitalPage.bank => const BankPage(),
        HospitalPage.settings => SettingsPage(
            workplace: CentreModel.byId(
                        context.read<HospitalProvider>().hospitalId)
                    ?.name ??
                '',
            roleLabel: 'Healthcare Provider',
          ),
      };
}
