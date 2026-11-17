import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/confirmation_dialog.dart';
import '../features/auth/auth_provider.dart';
import 'widgets/page_banner.dart';

/// Who is logged in, where they work, and Log Out.
/// Shared by the hospital and admin websites.
class SettingsPage extends StatelessWidget {
  /// "Hospital Kuala Lumpur", "Pusat Darah Negara"
  final String workplace;

  /// "Healthcare Provider", "Blood Bank Admin"
  final String roleLabel;
  final IconData workplaceIcon;

  const SettingsPage({
    super.key,
    required this.workplace,
    required this.roleLabel,
    this.workplaceIcon = Icons.local_hospital_outlined,
  });

  Future<void> _logout(BuildContext context) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Log out?',
      message: 'You will need to log in again to continue.',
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

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageBanner(
          icon: Icons.settings,
          child: Text(
            'Settings',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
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
                leading: Icon(workplaceIcon),
                title: Text(workplace),
                subtitle: Text(roleLabel),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.error),
                title: const Text(
                  'Log Out',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () => _logout(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
