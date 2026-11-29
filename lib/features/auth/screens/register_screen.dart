import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_message.dart';
import '../auth_provider.dart';
import '../widgets/auth_fields.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_motion.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _icCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _selectedBloodGroup;
  DateTime? _selectedDob;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _icCtrl.dispose();
    _dobCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDob ?? DateTime(now.year - 20),
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 17),
      helpText: 'Date of Birth',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _selectedDob = picked;
      _dobCtrl.text =
          '${_two(picked.day)}/${_two(picked.month)}/${picked.year}';
    });
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  String get _dobForApi {
    final d = _selectedDob;
    if (d == null) return '';
    return '${d.year}-${_two(d.month)}-${_two(d.day)}';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.register(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      phone: _phoneCtrl.text.trim(),
      icNumber: _icCtrl.text.trim().replaceAll('-', ''),
      bloodGroup: _selectedBloodGroup!,
      dateOfBirth: _dobForApi,
    );
    if (success && mounted) {
      // Clear Login too, so Back on Home doesn't return to it.
      Navigator.pushAndRemoveUntil(context, homeRoute(), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    final auth = context.watch<AuthProvider>();
    var i = 0; // stagger order, top to bottom

    Widget row(Widget child) => StaggerIn(index: i++, child: child);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Hero(
              tag: authHeaderHeroTag,
              flightShuttleBuilder: authHeaderFlight,
              child: AuthHeader(
                progress: 1,
                height: topPad + 180,
                topPadding: topPad,
                message: AuthHeader.join,
                leading: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  color: Colors.white,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    row(
                      const Text(
                        'Sign up',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (auth.errorMessage != null) ...[
                      ErrorMessage(message: auth.errorMessage!),
                      const SizedBox(height: 16),
                    ],

                    row(
                      _group(
                        'Full Name',
                        AuthField(
                          controller: _nameCtrl,
                          hint: 'As per IC',
                          validator: Validators.name,
                        ),
                      ),
                    ),
                    row(
                      _group(
                        'Email',
                        AuthField(
                          controller: _emailCtrl,
                          hint: 'Enter your email',
                          validator: Validators.email,
                          keyboardType: TextInputType.emailAddress,
                        ),
                      ),
                    ),
                    row(
                      _group(
                        'Phone Number',
                        AuthField(
                          controller: _phoneCtrl,
                          hint: '011-12345678',
                          validator: Validators.phone,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              Validators.phoneAllowed,
                            ),
                            LengthLimitingTextInputFormatter(
                              Validators.phoneMaxLength,
                            ),
                          ],
                        ),
                      ),
                    ),
                    row(
                      _group(
                        'IC Number',
                        AuthField(
                          controller: _icCtrl,
                          hint: '12 digits, no dashes',
                          validator: (v) =>
                              Validators.icNumber(v) ??
                              Validators.icMatchesBirthDate(v, _selectedDob),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              Validators.icAllowed,
                            ),
                            LengthLimitingTextInputFormatter(
                              Validators.icMaxLength,
                            ),
                          ],
                        ),
                      ),
                    ),
                    row(
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _group(
                              'Blood Group',
                              DropdownButtonFormField<String>(
                                initialValue: _selectedBloodGroup,
                                isExpanded: true,
                                decoration: authFieldDecoration(hint: 'Select'),
                                borderRadius: BorderRadius.circular(16),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  color: AppColors.textPrimary,
                                ),
                                validator: Validators.bloodGroup,
                                items: AppConstants.bloodGroups
                                    .map(
                                      (g) => DropdownMenuItem(
                                        value: g,
                                        child: Text(g),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _selectedBloodGroup = v),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _group(
                              'Date of Birth',
                              AuthField(
                                controller: _dobCtrl,
                                hint: 'DD/MM/YYYY',
                                readOnly: true,
                                onTap: _pickDob,
                                validator: (_) => _selectedDob == null
                                    ? 'Pick your birthday'
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    row(
                      _group(
                        'Password',
                        AuthField(
                          controller: _passwordCtrl,
                          hint: 'Create a password',
                          validator: Validators.newPassword,
                          password: true,
                        ),
                      ),
                    ),
                    row(
                      _group(
                        'Confirm Password',
                        AuthField(
                          controller: _confirmCtrl,
                          hint: 'Type it again',
                          password: true,
                          textInputAction: TextInputAction.done,
                          onEditingComplete: _submit,
                          validator: (v) =>
                              Validators.confirmPassword(v, _passwordCtrl.text),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    row(
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: auth.isLoading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: AppColors.disabled,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          child: auth.isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Create Account',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    row(
                      Center(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Already have an account? ',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.maybePop(context),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'Log in',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _group(String label, Widget field) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [AuthLabel(label), field],
    ),
  );
}
