import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/confirmation_dialog.dart';
import '../features/auth/auth_provider.dart';
import '../features/hospital/hospital_provider.dart';
import '../features/map/centre_model.dart';
import 'dashboard_page.dart';
import 'new_request_dialog.dart';
import 'requests_page.dart';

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

  void _select(HospitalPage p) => setState(() => _page = p);

  void _open(String id) => setState(() {
        _page = HospitalPage.requests;
        _selectedId = id;
      });

  @override
  Widget build(BuildContext context) {
    final open = context.watch<HospitalProvider>().openCount;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: wide,
            selectedIndex: _page.index,
            onDestinationSelected: (i) => _select(HospitalPage.values[i]),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bloodtype, color: AppColors.primary),
                  if (wide) ...[
                    const SizedBox(width: 8),
                    const Text('Blood Connect',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ],
              ),
            ),
            destinations: [
              for (final p in HospitalPage.values)
                NavigationRailDestination(
                  icon: p == HospitalPage.requests && open > 0
                      ? Badge(label: Text('$open'), child: Icon(p.icon))
                      : Icon(p.icon),
                  label: Text(p.label),
                ),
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
        HospitalPage.settings => const SettingsPage(),
        // Part 4 fills these in.
        _ => _ComingSoon(page: _page),
      };
}

class _ComingSoon extends StatelessWidget {
  final HospitalPage page;
  const _ComingSoon({required this.page});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(page.icon, size: 40, color: AppColors.textHint),
          const SizedBox(height: 8),
          Text(page.label, style: Theme.of(context).textTheme.titleLarge),
          const Text('Coming in the next part.'),
        ],
      ),
    );
  }
}

/// Who is logged in, for which hospital, and Log Out.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Log out?',
      message: 'You will need to log in again to manage requests.',
      confirmLabel: 'Log Out',
      isDestructive: true,
    );
    if (ok == true && context.mounted) {
      // The gate shows Login by itself.
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final hospitalId = context.read<HospitalProvider>().hospitalId;
    final hospital = CentreModel.byId(hospitalId)?.name ?? hospitalId;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(user?.name ?? ''),
                subtitle: Text(user?.email ?? ''),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.local_hospital_outlined),
                title: Text(hospital),
                subtitle: const Text('Healthcare Provider'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.error),
                title: const Text('Log Out',
                    style: TextStyle(color: AppColors.error)),
                onTap: () => _logout(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
