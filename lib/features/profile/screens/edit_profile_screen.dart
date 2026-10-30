import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_input_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/auth_provider.dart';

/// Donors may change their name and phone only.
/// Email, IC, date of birth and blood type are identity / medical data,
/// so they are locked here and changed by staff.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final String _originalName;
  late final String _originalPhone;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _originalName = user?.name ?? '';
    _originalPhone = user?.phone ?? '';
    _name = TextEditingController(text: _originalName)..addListener(_refresh);
    _phone = TextEditingController(text: _originalPhone)..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  bool get _changed =>
      _name.text.trim() != _originalName ||
      _phone.text.trim() != _originalPhone;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await context.read<AuthProvider>().updateProfile(
      name: _name.text,
      phone: _phone.text,
    );
    if (!ok) return;
    nav.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const Scaffold(body: SizedBox.shrink());

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Edit Profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            AppInputField(
              label: 'Full Name',
              controller: _name,
              validator: Validators.name,
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: 14),
            AppInputField(
              label: 'Phone Number',
              controller: _phone,
              validator: Validators.phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              prefixIcon: Icons.phone_outlined,
            ),
            const SizedBox(height: 24),
            Text(
              'LOCKED DETAILS',
              style: AppTextStyles.labelSmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _LockedRow(label: 'Email', value: user.email),
                  _LockedRow(label: 'IC Number', value: user.icNumber),
                  _LockedRow(label: 'Date of Birth', value: user.dateOfBirth),
                  _LockedRow(
                    label: 'Blood Type',
                    value: user.bloodGroup,
                    valueColor: AppColors.primary,
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.infoBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Blood type is confirmed by hospital staff after a '
                      'blood test. To change locked details, contact '
                      'your blood bank.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.info,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Save Changes',
              isLoading: auth.isLoading,
              onPressed: _changed ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _LockedRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool last;

  const _LockedRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium.copyWith(color: valueColor),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.lock_outline, size: 14, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
