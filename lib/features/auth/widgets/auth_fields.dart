import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';

/// Field label above a pill field.
class AuthLabel extends StatelessWidget {
  final String text;
  const AuthLabel(this.text, {super.key});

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

const _radius = BorderRadius.all(Radius.circular(28));

OutlineInputBorder _border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: _radius,
      borderSide: BorderSide(color: c, width: w),
    );

/// The soft grey, fully rounded look shared by every auth field
/// (also used for the blood group dropdown).
InputDecoration authFieldDecoration({String? hint, Widget? suffix}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        color: AppColors.textHint,
      ),
      filled: true,
      fillColor: const Color(0xFFF2F2F5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      suffixIcon: suffix,
      errorMaxLines: 2,
      border: _border(Colors.transparent),
      enabledBorder: _border(Colors.transparent),
      focusedBorder: _border(AppColors.primary, 1.5),
      errorBorder: _border(AppColors.error),
      focusedErrorBorder: _border(AppColors.error, 1.5),
    );

/// Pill text field. [password] adds a show/hide eye.
class AuthField extends StatefulWidget {
  final TextEditingController? controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final bool password;
  final VoidCallback? onEditingComplete;
  final List<TextInputFormatter>? inputFormatters;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffix;

  const AuthField({
    super.key,
    this.controller,
    required this.hint,
    this.validator,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.password = false,
    this.onEditingComplete,
    this.inputFormatters,
    this.readOnly = false,
    this.onTap,
    this.suffix,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final eye = IconButton(
      tooltip: _obscure ? 'Show password' : 'Hide password',
      icon: Icon(
        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 20,
        color: AppColors.textSecondary,
      ),
      onPressed: () => setState(() => _obscure = !_obscure),
    );
    return TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      obscureText: widget.password && _obscure,
      onEditingComplete: widget.onEditingComplete,
      inputFormatters: widget.inputFormatters,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
      decoration: authFieldDecoration(
        hint: widget.hint,
        suffix: widget.password ? eye : widget.suffix,
      ),
    );
  }
}
