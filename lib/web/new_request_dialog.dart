import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/hospital/blood_compatibility.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';

/// Opens the New Emergency Request form. Returns the posted request,
/// or null if the user cancelled.
Future<HospitalRequest?> showNewRequestDialog(BuildContext context) =>
    showDialog<HospitalRequest>(
      context: context,
      builder: (_) => const NewRequestDialog(),
    );

class NewRequestDialog extends StatefulWidget {
  const NewRequestDialog({super.key});

  @override
  State<NewRequestDialog> createState() => _NewRequestDialogState();
}

class _NewRequestDialogState extends State<NewRequestDialog> {
  String? _type; // no default: a wrong guess here could be dangerous
  int _needed = 3;
  Urgency _urgency = Urgency.critical;
  final _note = TextEditingController();
  bool _showTypeError = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _post() {
    if (_type == null) {
      setState(() => _showTypeError = true);
      return;
    }
    final request = context.read<HospitalProvider>().postRequest(
          bloodGroup: _type!,
          donorsNeeded: _needed,
          urgency: _urgency,
          note: _note.text,
        );
    Navigator.pop(context, request);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<HospitalProvider>();
    final reach = _type == null ? null : provider.reachCount(_type!);

    return AlertDialog(
      title: const Text('New Emergency Request'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Matching donors nearby get an alert as soon as you post.'),
              const SizedBox(height: 16),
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
                      onSelected: (_) => setState(() {
                        _type = t;
                        _showTypeError = false;
                      }),
                    ),
                ],
              ),
              if (_showTypeError)
                Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Pick the blood type first.',
                      style: TextStyle(color: AppColors.error)),
                ),
              const SizedBox(height: 16),
              Text('Donors needed',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: 'Fewer donors',
                    onPressed: _needed > 1
                        ? () => setState(() => _needed--)
                        : null,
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
                    onPressed: _needed < HospitalProvider.maxDonorsPerRequest
                        ? () => setState(() => _needed++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('How urgent',
                  style: Theme.of(context).textTheme.labelLarge),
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
                onSelectionChanged: (s) =>
                    setState(() => _urgency = s.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                maxLength: HospitalProvider.maxNoteLength,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note for donors (optional)',
                  hintText: 'e.g. Road accident patient in surgery',
                  border: OutlineInputBorder(),
                ),
              ),
              if (reach != null) _ReachNote(type: _type!, count: reach),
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
          onPressed: _post,
          child: const Text('Post and Alert Donors'),
        ),
      ],
    );
  }
}

class _ReachNote extends StatelessWidget {
  final String type;
  final int count;
  const _ReachNote({required this.type, required this.count});

  @override
  Widget build(BuildContext context) {
    final none = count == 0;
    final near = context.read<HospitalProvider>().hasDistances;
    final within = near
        ? ' within ${HospitalProvider.defaultMaxKm.round()} km'
        : '';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: none ? AppColors.warningLight : AppColors.infoLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            none ? Icons.warning_amber_rounded : Icons.notifications_active,
            size: 18,
            color: none ? AppColors.warning : AppColors.info,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              none
                  ? 'No donors$within can give to $type right now. You can '
                      'still post, and ask the blood bank for stock.'
                  : '$count ${count == 1 ? 'donor' : 'donors'}$within can '
                      'give to $type. They get an alert right away.',
            ),
          ),
        ],
      ),
    );
  }
}
