import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/photo_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_input_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/auth_provider.dart';

enum _PhotoChoice { camera, gallery, remove }

/// Donors may change their photo, name and phone only.
/// Email, IC, date of birth and blood type are identity / medical data,
/// so they are locked here and changed by staff.
class EditProfileScreen extends StatefulWidget {
  /// Tests pass a fake. The app uses the phone's camera and photos.
  final PhotoPicker picker;

  const EditProfileScreen({super.key, this.picker = const PhotoPicker()});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final String _originalName;
  late final String _originalPhone;
  String? _originalPhoto;

  /// The photo as it will be saved. Shown right away, saved on Save Changes.
  String? _photo;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _originalName = user?.name ?? '';
    _originalPhone = user?.phone ?? '';
    _originalPhoto = user?.photoUrl;
    _photo = _originalPhoto;
    _name = TextEditingController(text: _originalName)..addListener(_refresh);
    _phone = TextEditingController(text: _originalPhone)..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  bool get _changed =>
      _name.text.trim() != _originalName ||
      _phone.text.trim() != _originalPhone ||
      _photo != _originalPhoto;

  Future<void> _changePhoto() async {
    final choice = await showModalBottomSheet<_PhotoChoice>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.picker.canTakePhoto)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(sheet, _PhotoChoice.camera),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(sheet, _PhotoChoice.gallery),
            ),
            if (_photo != null)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Remove Photo',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () => Navigator.pop(sheet, _PhotoChoice.remove),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == _PhotoChoice.remove) {
      setState(() => _photo = null);
      return;
    }
    final camera = choice == _PhotoChoice.camera;
    try {
      final path = await widget.picker.pick(camera: camera);
      if (path != null && mounted) setState(() => _photo = path);
    } on PhotoTooBigException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('That photo is too big. Please pick a smaller one.'),
          ),
        );
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              "Couldn't open the ${camera ? 'camera' : 'gallery'}. "
              'Allow access for Blood Connect in Settings, then try again.',
            ),
          ),
        );
    }
  }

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
      photoUrl: _photo,
      removePhoto: _photo == null && _originalPhoto != null,
    );
    if (!ok) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            context.read<AuthProvider>().errorMessage ??
                'Could not save your profile.',
          ),
        ),
      );
      return;
    }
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
            _PhotoEditor(
              name: _name.text.trim().isEmpty ? user.name : _name.text,
              photoUrl: _photo,
              onTap: _changePhoto,
            ),
            const SizedBox(height: 20),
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
              inputFormatters: [
                FilteringTextInputFormatter.allow(Validators.phoneAllowed),
                LengthLimitingTextInputFormatter(Validators.phoneMaxLength),
              ],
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

/// Big round photo with a camera badge. Tap it, or the text under it.
class _PhotoEditor extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final VoidCallback onTap;

  const _PhotoEditor({
    required this.name,
    required this.photoUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = photoUrl == null ? 'Add Photo' : 'Change Photo';
    return Column(
      children: [
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(
                  name: name,
                  photoUrl: photoUrl,
                  size: 96,
                  background: AppColors.errorLight,
                  foreground: AppColors.primary,
                  borderColor: AppColors.surface,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.surface, width: 3),
                    ),
                    child: const Icon(
                      Icons.photo_camera,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(minimumSize: const Size(0, 40)),
          child: Text(label),
        ),
      ],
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
