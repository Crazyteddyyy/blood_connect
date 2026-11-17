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

/// The hospitals allowed to post emergencies. Hospital staff can't sign up
/// themselves: the admin makes the account here.
class AdminHospitalsPage extends StatelessWidget {
  const AdminHospitalsPage({super.key});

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
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 820),
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Hospital')),
                  DataColumn(label: Text('Login email')),
                  DataColumn(label: Text('Staff'), numeric: true),
                  DataColumn(label: Text('Open requests'), numeric: true),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('')),
                ],
                rows: [
                  for (final h in hospitals)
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
                        DataCell(_StatusPill(h.isActive)),
                        DataCell(
                          h.isActive
                              ? OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                  ),
                                  onPressed: () => _toggle(context, h),
                                  child: const Text('Disable'),
                                )
                              : FilledButton(
                                  onPressed: () => _toggle(context, h),
                                  child: const Text('Enable'),
                                ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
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

class _StatusPill extends StatelessWidget {
  final bool active;
  const _StatusPill(this.active);

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.success : AppColors.textSecondary;
    final bg = active ? AppColors.successLight : AppColors.background;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        active ? 'Active' : 'Disabled',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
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
