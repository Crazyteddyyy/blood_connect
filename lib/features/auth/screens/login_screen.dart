import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';

/// Full login screen implemented in Part 7.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bloodtype, color: AppColors.primary, size: 48),
            const SizedBox(height: 16),
            const Text('Login — coming in Part 7'),
            const SizedBox(height: 24),
            TextButton(
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, AppConstants.routeHome),
              child: const Text('Skip to Home (dev only)'),
            ),
          ],
        ),
      ),
    );
  }
}
