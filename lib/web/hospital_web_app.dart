import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/auth_provider.dart';
import '../features/hospital/hospital_provider.dart';
import 'hospital_shell.dart';
import 'web_login_screen.dart';

/// The Blood Connect website for hospital staff.
class HospitalWebApp extends StatelessWidget {
  /// Tests can pass their own data.
  final HospitalProvider? hospital;
  final AuthProvider? auth;

  const HospitalWebApp({super.key, this.hospital, this.auth});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              auth ?? (AuthProvider(surface: AppSurface.web)..checkAuth()),
        ),
        ChangeNotifierProvider(create: (_) => hospital ?? HospitalProvider()),
      ],
      child: MaterialApp(
        title: 'Blood Connect for Hospitals',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const _AuthGate(),
      ),
    );
  }
}

/// Login when signed out, the hospital pages when signed in.
/// Logging in or out swaps the page by itself, with no route to manage.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return switch (auth.status) {
      AuthStatus.unknown =>
        const Scaffold(body: Center(child: CircularProgressIndicator())),
      AuthStatus.authenticated => const HospitalShell(),
      AuthStatus.unauthenticated => const WebLoginScreen(),
    };
  }
}
