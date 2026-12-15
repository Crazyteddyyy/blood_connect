import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/hospital/blood_compatibility.dart';
import '../../features/hospital/hospital_models.dart';

/// Opens the Publish Request form. Returns the request, or null if cancelled.
Future<HospitalRequest?> showPublishRequestDialog(BuildContext context) =>
    showDialog<HospitalRequest>(
      context: context,
      builder: (_) => const PublishRequestDialog(),
    );

/// Shows the form, and if a request is published, says how many donors
/// were alerted. Returns the request, or null if cancelled.
Future<HospitalRequest?> publishAndAnnounce(BuildContext context) async {
  final r = await showPublishRequestDialog(context);
  if (r == null || !context.mounted) return r;
  final n = r.alertedDonorIds.length;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(n == 0
          ? 'Published. No eligible donors can give to ${r.bloodGroup} right now.'
          : 'Published. $n ${n == 1 ? 'donor' : 'donors'} alerted.'),
    ));
  return r;
}
class PublishRequestDialog extends StatefulWidget {
  const PublishRequestDialog({super.key});

  @override
  State<PublishRequestDialog> createState() => _PublishRequestDialogState();
}

class _PublishRequestDialogState extends State<PublishRequestDialog> {
  // Nothing is pre-picked: a wrong guess here could be dangerous.
  String? _source;
  String? _type;
  int _needed = 3;
  Urgency _urgency = Urgency.critical;
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _publish() {
    final admin = context.read<AdminProvider>();
    final problem = admin.validateRequest(
      sourceId: _source,
      bloodGroup: _type,
      donorsNeeded: _needed,
      note: _note.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final request = admin.publishRequest(
      sourceId: _source!,
      bloodGroup: _type!,
      donorsNeeded: _needed,
      urgency: _urgency,
      note: _note.text,
      by: context.read<AuthProvider>().user?.name ?? 'Admin',
    );
    Navigator.pop(context, request);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.read<AdminProvider>();
    final reach = _type == null ? null : admin.reachCount(_type!);
    final sources = <MapEntry<String, String>>[
      MapEntry(AdminProvider.bloodBankId, admin.sourceName(AdminProvider.bloodBankId)),
      for (final h in admin.hospitals.where((h) => h.isActive))
        MapEntry(h.id, h.name),
    ];

    return AlertDialog(
      title: const Text('Publish Emergency Request'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('From', style: Theme.of(context).textTheme.labelLarge),
              DropdownButton<String>(
                isExpanded: true,
                value: _source,
                hint: const Text('Choose who it is from'),
                items: [
                  for (final s in sources)
                    DropdownMenuItem(value: s.key, child: Text(s.value)),
                ],
                onChanged: (v) => setState(() => _source = v),
              ),
              const SizedBox(height: 12),
              Text('Blood type the patient needs',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in BloodCompatibility.types)
                    ChoiceChip(
                      label: Text(t),
                      selected: _type == t,
                      labelStyle: TextStyle(
                        color: _type == t
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(
                        color: Theme.of(context)
                            .colorScheme
                            .outline
                            .withValues(alpha: 0.7),
                      ),
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Donors needed',
                  style: Theme.of(context).textTheme.labelLarge),
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: 'Fewer donors',
                    onPressed:
                        _needed > 1 ? () => setState(() => _needed--) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text('$_needed',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  IconButton.outlined(
                    tooltip: 'More donors',
                    onPressed: _needed < AdminProvider.maxDonorsPerRequest
                        ? () => setState(() => _needed++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('How urgent', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<Urgency>(
                showSelectedIcon: false,
                segments: [
                  for (final u in Urgency.values)
                    ButtonSegment(
                      value: u,
                      label: Text(switch (u) {
                        Urgency.critical => 'Critical · 2 h',
                        Urgency.high => 'High · 6 h',
                        Urgency.today => 'Today',
                      }),
                    ),
                ],
                selected: {_urgency},
                onSelectionChanged: (s) => setState(() => _urgency = s.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                maxLength: AdminProvider.maxNoteLength,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note for donors (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (reach != null)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                        reach == 0 ? AppColors.warningLight : AppColors.infoLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(reach == 0
                      ? 'No eligible donor can give to $_type right now. '
                          'You can still publish it.'
                      : '$reach eligible ${reach == 1 ? 'donor' : 'donors'} '
                          'can give to $_type. They get an alert right away.'),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!,
                      style: TextStyle(color: AppColors.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _publish,
          child: const Text('Publish and Alert Donors'),
        ),
      ],
    );
  }
}
