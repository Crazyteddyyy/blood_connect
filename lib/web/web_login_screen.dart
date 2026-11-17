import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/validators.dart';
import '../core/widgets/app_input_field.dart';
import '../core/widgets/error_message.dart';
import '../core/widgets/primary_button.dart';
import '../data/api/fake_auth_backend.dart';
import '../features/auth/auth_provider.dart';

/// Hospital staff login. No sign-up: the blood bank admin makes
/// hospital accounts.
class WebLoginScreen extends StatefulWidget {
  const WebLoginScreen({super.key});

  @override
  State<WebLoginScreen> createState() => _WebLoginScreenState();
}

class _WebLoginScreenState extends State<WebLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    // On success the gate swaps to the hospital pages by itself.
    await context.read<AuthProvider>().login(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );
  }

  // Offline test logins (hidden when Firebase is connected).
  Future<void> _devLogin(String email) async {
    _emailCtrl.text = email;
    _passwordCtrl.text = FakeAuthBackend.demoPassword;
    await _submit();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final panel = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.bloodtype,
                      size: 44,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Blood Connect Staff Login',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hospital staff and blood bank admins, log in here.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (auth.errorMessage != null) ...[
                      ErrorMessage(message: auth.errorMessage!),
                      const SizedBox(height: 16),
                    ],
                    AppInputField(
                      label: 'Email',
                      controller: _emailCtrl,
                      validator: Validators.email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 14),
                    AppInputField(
                      label: 'Password',
                      controller: _passwordCtrl,
                      validator: Validators.password,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onEditingComplete: _submit,
                    ),
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Log In',
                      onPressed: _submit,
                      isLoading: auth.isLoading,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Need an account? Ask your blood bank admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    if (auth.isOffline) ...[
                      const Divider(height: 32),
                      TextButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () => _devLogin(FakeAuthBackend.hospitalEmail),
                        icon: const Icon(Icons.developer_mode, size: 16),
                        label: const Text('Dev Login (Hospital KL)'),
                      ),
                      TextButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () => _devLogin(FakeAuthBackend.adminEmail),
                        icon: const Icon(Icons.developer_mode, size: 16),
                        label: const Text('Dev Login (Blood Bank Admin)'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.background,
      body: wide
          ? Row(
              children: [
                const Expanded(flex: 5, child: _LoginHero()),
                Expanded(flex: 4, child: panel),
              ],
            )
          : panel,
    );
  }
}

/// The red side of the login page: what Blood Connect is for.
class _LoginHero extends StatelessWidget {
  const _LoginHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(48),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.bloodtype, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              const Text(
                'Blood Connect',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 40),
          const Text(
            'Every unit counts.\nEvery minute too.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 36,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'One place for hospitals and the blood bank to reach donors fast.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFFFE0E0), fontSize: 16),
          ),
        ],
      ),
    );
  }
}
