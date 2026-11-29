import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/admin/staff_account_creator.dart';
import '../../features/auth/auth_backend.dart';
import '../../features/auth/auth_provider.dart';
import '../widgets/page_banner.dart';
import '../widgets/section_card.dart';

/// The hospitals allowed to post emergencies. Hospital staff can't sign up
/// themselves: the admin makes the account here.
class AdminHospitalsPage extends StatefulWidget {
  const AdminHospitalsPage({super.key});

  @override
  State<AdminHospitalsPage> createState() => _AdminHospitalsPageState();
}

class _AdminHospitalsPageState extends State<AdminHospitalsPage> {
  /// true = the Active section, false = the Disabled one. Active starts open.
  final _open = <bool>{true};

  String _admin(BuildContext context) =>
      context.read<AuthProvider>().user?.name ?? 'Admin';

  void _say(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _add(BuildContext context) async {
    final h = await showDialog<HospitalAccount>(
      context: context,
      builder: (_) => const _AddHospitalDialog(),
    );
    if (h != null && context.mounted) {
      setState(() => _open.add(true)); // so the new one is on screen
      _say(context, 'Account created for ${h.name}.');
    }
  }

  Future<void> _toggle(BuildContext context, HospitalAccount h) async {
    final admin = context.read<AdminProvider>();
    final by = _admin(context);
    if (h.isActive) {
      final open = admin.openRequestsOf(h.id);
      final ok = await ConfirmationDialog.show(
        context,
        title: 'Disable ${h.name}?',
        message:
            'Their staff will not be able to log in.'
            '${open == 0 ? '' : ' Their $open open ${open == 1 ? 'request stays' : 'requests stay'} open until you close ${open == 1 ? 'it' : 'them'}.'}',
        confirmLabel: 'Disable account',
        isDestructive: true,
      );
      if (ok != true || !context.mounted) return;
    }
    admin.setHospitalActive(h.id, !h.isActive, by: by);
    if (context.mounted) {
      _say(context, h.isActive ? '${h.name} disabled.' : '${h.name} enabled.');
    }
  }

  Future<void> _delete(BuildContext context, HospitalAccount h) async {
    final admin = context.read<AdminProvider>();
    final by = _admin(context);
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Delete ${h.name}?',
      message:
          'This deletes the hospital and its staff profiles for good. Its '
          'past requests stay in the records.',
      confirmLabel: 'Delete hospital',
      isDestructive: true,
    );
    if (ok != true || !context.mounted) return;
    admin.removeHospital(h.id, by: by);
    if (context.mounted) _say(context, '${h.name} deleted.');
  }

  /// The Active or the Disabled hospitals, with their table.
  Widget _section(
    BuildContext context,
    AdminProvider admin, {
    required bool active,
  }) {
    final list = [
      for (final h in admin.hospitals)
        if (h.isActive == active) h,
    ];
    final open = _open.contains(active);
    return SectionCard(
      title: active ? 'Active' : 'Disabled',
      count: list.length,
      icon: active ? Icons.check_circle_outline : Icons.block,
      color: active ? AppColors.success : AppColors.textSecondary,
      background: active ? AppColors.successLight : AppColors.background,
      open: open,
      onToggle: () =>
          setState(() => open ? _open.remove(active) : _open.add(active)),
      builder: () => SectionTable(
        minWidth: 720,
        table: DataTable(
          columns: const [
            DataColumn(label: Text('Hospital')),
            DataColumn(label: Text('Login email')),
            DataColumn(label: Text('Staff'), numeric: true),
            DataColumn(label: Text('Open requests'), numeric: true),
            DataColumn(label: Text('')),
          ],
          rows: [
            for (final h in list)
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      h.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(h.email)),
                  DataCell(Text('${h.staffCount}')),
                  DataCell(Text('${admin.openRequestsOf(h.id)}')),
                  DataCell(
                    h.isActive
                        ? OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                            ),
                            onPressed: () => _toggle(context, h),
                            child: const Text('Disable'),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FilledButton(
                                onPressed: () => _toggle(context, h),
                                child: const Text('Enable'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                ),
                                onPressed: () => _delete(context, h),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                  ),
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
    final hospitals = admin.hospitals;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageBanner(
          icon: Icons.local_hospital,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Hospital Accounts',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              FilledButton.icon(
                onPressed: () => _add(context),
                icon: const Icon(Icons.add),
                label: const Text('Add Hospital'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (admin.hospitalError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              admin.hospitalError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        Text(
          '${admin.activeHospitalCount} of ${hospitals.length} active',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        _section(context, admin, active: true),
        _section(context, admin, active: false),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
            'Hospital staff cannot sign up on their own. You create the '
            'account here, so only real hospitals can post emergencies.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _AddHospitalDialog extends StatefulWidget {
  const _AddHospitalDialog();

  @override
  State<_AddHospitalDialog> createState() => _AddHospitalDialogState();
}

class _AddHospitalDialogState extends State<_AddHospitalDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final admin = context.read<AdminProvider>();
    final problem = admin.validateHospital(
      name: _name.text,
      email: _email.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final creator = context.read<StaffAccountCreator>();
    final hospitalId = admin.newHospitalId();
    final by = context.read<AuthProvider>().user?.name ?? 'Admin';
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await creator.createHospitalStaff(
        name: _name.text,
        email: _email.text,
        hospitalId: hospitalId,
      );
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
      return;
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not create the account. Please try again.';
          _busy = false;
        });
      }
      return;
    }
    if (!mounted) return;
    final h = admin.createHospital(
      name: _name.text,
      email: _email.text,
      by: by,
      id: hospitalId,
    );
    Navigator.pop(context, h);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Hospital'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              maxLength: AdminProvider.maxHospitalNameLength,
              decoration: const InputDecoration(
                labelText: 'Hospital name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Login email for the first staff member',
                helperText: 'They get an email to set their own password.',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _create,
          child: Text(_busy ? 'Creating...' : 'Create account'),
        ),
      ],
    );
  }
}
