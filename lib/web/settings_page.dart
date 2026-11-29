import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/validators.dart';
import '../core/widgets/confirmation_dialog.dart';
import '../core/widgets/theme_mode_picker.dart';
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

  Future<void> _changePassword(BuildContext context) async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (done == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Password changed.')));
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
                leading: const Icon(Icons.lock_outline),
                title: const Text('Change password'),
                subtitle: const Text('Use 10 or more letters, with a capital, '
                    'a number and a symbol.'),
                onTap: () => _changePassword(context),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.dark_mode_outlined),
                title: Text('Appearance'),
                subtitle: Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ThemeModePicker(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.logout, color: AppColors.error),
                title: Text(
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

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    final ok = await auth.changePassword(
      currentPassword: _current.text,
      newPassword: _new.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = auth.errorMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Type your current password'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _new,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password',
                  border: OutlineInputBorder(),
                ),
                validator: Validators.staffPassword,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _again,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password again',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => Validators.confirmPassword(v, _new.text),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!,
                      style: TextStyle(color: AppColors.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
