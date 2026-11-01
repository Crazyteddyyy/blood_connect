import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_message.dart';
import '../auth_provider.dart';
import '../widgets/auth_header.dart';
import '../widgets/social_buttons.dart';

class LoginScreen extends StatefulWidget {
  /// True when coming from the splash: the full red screen shrinks into
  /// the curved header and the form rises in. False (e.g. after logout)
  /// shows the finished layout straight away.
  final bool playIntro;

  const LoginScreen({super.key, this.playIntro = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
    value: widget.playIntro ? 0 : 1,
  );
  // Starts after a short beat on the full red screen.
  late final Animation<double> _headerT = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.1, 0.8, curve: Curves.easeInOutCubic),
  );
  late final Animation<double> _formT = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.45, 1, curve: Curves.easeOutCubic),
  );
  bool _started = false;
  final _scroll = ScrollController();

  // Android keeps the app alive in the background, so reopening it
  // resumes here instead of starting over. Replay the intro then too.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _replayIntro);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else if (widget.playIntro) {
      _intro.forward();
    }
  }

  void _replayIntro() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    // Not when another screen (e.g. Forgot Password) is on top.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _intro.forward(from: 0);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    _intro.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.login(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );
    if (success && mounted) {
      Navigator.pushReplacementNamed(context, AppConstants.routeHome);
    }
  }

  // TODO(backend): real Facebook / Google / Apple sign-in.
  void _comingSoon(String provider) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$provider sign-in is coming soon.'),
        behavior: SnackBarBehavior.floating,
      ));
  }

  // ── Dev bypass (remove before production) ──
  Future<void> _devLogin() async {
    await context.read<AuthProvider>().loginWithMockUser();
    if (mounted) {
      Navigator.pushReplacementNamed(context, AppConstants.routeHome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _intro,
          builder: (context, form) {
            final done = _intro.isCompleted;
            final headerH = lerpDouble(
              box.maxHeight,
              topPad + 180,
              _headerT.value,
            )!;
            return SingleChildScrollView(
              controller: _scroll,
              physics: done ? null : const NeverScrollableScrollPhysics(),
              child: Column(
                children: [
                  AuthHeader(
                    progress: _headerT.value,
                    height: headerH,
                    topPadding: topPad,
                  ),
                  Opacity(
                    opacity: _formT.value,
                    child: Transform.translate(
                      offset: Offset(0, 32 * (1 - _formT.value)),
                      child: form,
                    ),
                  ),
                ],
              ),
            );
          },
          child: _buildForm(),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Form(
        key: _formKey,
        child: Consumer<AuthProvider>(
          builder: (context, auth, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Login',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 20),

              if (auth.errorMessage != null) ...[
                ErrorMessage(message: auth.errorMessage!),
                const SizedBox(height: 16),
              ],

              const _Label('Email'),
              _PillField(
                controller: _emailCtrl,
                hint: 'Enter your email',
                validator: Validators.email,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),

              const _Label('Password'),
              _PillField(
                controller: _passwordCtrl,
                hint: 'Enter your password',
                validator: Validators.password,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onEditingComplete: _submit,
                suffix: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppConstants.routeForgotPassword,
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                  ),
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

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
                          'Login',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),

              const Row(
                children: [
                  Expanded(child: Divider(color: AppColors.border)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'Or',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppColors.textHint,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: AppColors.border)),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SocialButton(
                    label: 'Facebook',
                    onTap: () => _comingSoon('Facebook'),
                    child: const Icon(
                      Icons.facebook,
                      color: Color(0xFF1877F2),
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 16),
                  SocialButton(
                    label: 'Google',
                    onTap: () => _comingSoon('Google'),
                    child: const GoogleLogo(size: 22),
                  ),
                  const SizedBox(width: 16),
                  SocialButton(
                    label: 'Apple',
                    onTap: () => _comingSoon('Apple'),
                    child: const Icon(
                      Icons.apple,
                      color: Colors.black,
                      size: 26,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Center(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      "Don't have an account? ",
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppConstants.routeRegister,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Sign up',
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

              // ── Dev bypass (remove before production) ──
              const SizedBox(height: 4),
              Center(
                child: TextButton.icon(
                  onPressed: auth.isLoading ? null : _devLogin,
                  icon: const Icon(Icons.developer_mode, size: 16),
                  label: const Text(
                    'Dev Login',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 13),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      );
}

/// Soft grey, fully rounded field, like the reference design.
class _PillField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final bool obscureText;
  final VoidCallback? onEditingComplete;
  final Widget? suffix;

  const _PillField({
    required this.controller,
    required this.hint,
    this.validator,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.obscureText = false,
    this.onEditingComplete,
    this.suffix,
  });

  static const _radius = BorderRadius.all(Radius.circular(28));

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: _radius,
          borderSide: BorderSide(color: c, width: w),
        );
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      onEditingComplete: onEditingComplete,
      style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          color: AppColors.textHint,
        ),
        filled: true,
        fillColor: const Color(0xFFF2F2F5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        suffixIcon: suffix,
        border: border(Colors.transparent),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(AppColors.primary, 1.5),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 1.5),
      ),
    );
  }
}
