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
        theme: _webTheme(),
        home: const _AuthGate(),
      ),
    );
  }

  /// The phone theme makes every button full width and 52 tall.
  /// On a desktop page, buttons sit inside rows and tables, so they
  /// get their natural width and a smaller height.
  static ThemeData _webTheme() {
    final base = AppTheme.light;
    final size = WidgetStatePropertyAll(const Size(64, 40));
    ButtonStyle compact(ButtonStyle? s) =>
        (s ?? const ButtonStyle()).copyWith(minimumSize: size);
    return base.copyWith(
      elevatedButtonTheme:
          ElevatedButtonThemeData(style: compact(base.elevatedButtonTheme.style)),
      filledButtonTheme:
          FilledButtonThemeData(style: compact(base.filledButtonTheme.style)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: compact(base.outlinedButtonTheme.style)),
      textButtonTheme:
          TextButtonThemeData(style: compact(base.textButtonTheme.style)),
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
