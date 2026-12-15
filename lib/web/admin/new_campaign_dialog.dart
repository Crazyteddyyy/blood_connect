import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/cover_photo_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/cover_photo_view.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/hospital/blood_compatibility.dart';
import '../../features/home/donor_progress.dart';

/// Opens the New Campaign form. Returns the published campaign,
/// or null if the admin cancelled.
Future<AdminCampaign?> showNewCampaignDialog(BuildContext context,
        {CoverPhotoPicker picker = const CoverPhotoPicker()}) =>
    showDialog<AdminCampaign>(
      context: context,
      builder: (_) => NewCampaignDialog(picker: picker),
    );

class NewCampaignDialog extends StatefulWidget {
  /// Tests pass a fake that returns a photo without opening a file window.
  final CoverPhotoPicker picker;

  const NewCampaignDialog(
      {super.key, this.picker = const CoverPhotoPicker()});

  @override
  State<NewCampaignDialog> createState() => _NewCampaignDialogState();
}

class _NewCampaignDialogState extends State<NewCampaignDialog> {
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _about = TextEditingController();
  final _types = <String>{};
  late DateTime _start;
  int _days = 1;
  String? _error;
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    // Tomorrow, so there is time to tell donors.
    final today = context.read<AdminProvider>().today;
    _start = DateTime(today.year, today.month, today.day + 1);
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _about.dispose();
    super.dispose();
  }

  DateTime get _end =>
      DateTime(_start.year, _start.month, _start.day + _days - 1);

  Future<void> _pickStart() async {
    final today = context.read<AdminProvider>().today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
    );
    if (picked != null) setState(() => _start = picked);
  }

  Future<void> _pickPhoto() async {
    try {
      final bytes = await widget.picker.pick();
      if (bytes == null || !mounted) return;
      if (bytes.length > CoverPhotoPicker.maxBytes) {
        setState(() => _error = 'The photo is too big. Pick a smaller one.');
        return;
      }
      setState(() {
        _photo = bytes;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open that photo.');
    }
  }

  void _publish() {
    final admin = context.read<AdminProvider>();
    final coverPhoto = _photo == null ? null : base64Encode(_photo!);
    final problem = admin.validateCampaign(
      title: _title.text,
      location: _place.text,
      startDate: _start,
      endDate: _end,
      description: _about.text,
      bloodGroups: _types.toList(),
      coverPhoto: coverPhoto,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final campaign = admin.createCampaign(
      title: _title.text,
      location: _place.text,
      startDate: _start,
      endDate: _end,
      description: _about.text,
      bloodGroups: _types.toList(),
      coverPhoto: coverPhoto,
      by: context.read<AuthProvider>().user?.name ?? 'Admin',
    );
    Navigator.pop(context, campaign);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Campaign'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _title,
                maxLength: AdminProvider.maxTitleLength,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Sunway Campus Drive',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _place,
                maxLength: AdminProvider.maxPlaceLength,
                decoration: const InputDecoration(
                  labelText: 'Where',
                  hintText: 'e.g. Sunway University',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text('When', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickStart,
                    icon: const Icon(Icons.event),
                    label: Text('Starts ${weekdayDate(_start)}'),
                  ),
                  IconButton.outlined(
                    tooltip: 'Fewer days',
                    onPressed:
                        _days > 1 ? () => setState(() => _days--) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Text('$_days ${_days == 1 ? 'day' : 'days'}'),
                  IconButton.outlined(
                    tooltip: 'More days',
                    onPressed:
                        _days < 30 ? () => setState(() => _days++) : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _days == 1 ? 'One day only.' : 'Ends ${weekdayDate(_end)}.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 16),
              Text('Blood types needed',
                  style: Theme.of(context).textTheme.labelLarge),
              Text('Pick none to ask for any type.',
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in BloodCompatibility.types)
                    FilterChip(
                      label: Text(t),
                      selected: _types.contains(t),
                      labelStyle: TextStyle(
                        color: _types.contains(t)
                            ? Theme.of(context).colorScheme.onSecondaryContainer
                            : Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(
                        color: Theme.of(context)
                            .colorScheme
                            .outline
                            .withValues(alpha: 0.7),
                      ),
                      onSelected: (on) =>
                          setState(() => on ? _types.add(t) : _types.remove(t)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Cover photo (optional)',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              if (_photo != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  // The same 16:9 box and fit as on the donor's phone.
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: CoverPhotoView(bytes: _photo!),
                  ),
                ),
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickPhoto,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(_photo == null ? 'Choose photo' : 'Change photo'),
                  ),
                  if (_photo != null)
                    TextButton(
                      onPressed: () => setState(() => _photo = null),
                      child: const Text('Remove'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _about,
                maxLength: AdminProvider.maxDescriptionLength,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'About (optional)',
                  border: OutlineInputBorder(),
                ),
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
        FilledButton(onPressed: _publish, child: const Text('Publish')),
      ],
    );
  }
}
