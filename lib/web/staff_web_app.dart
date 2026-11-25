import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../features/admin/admin_provider.dart';
import '../features/admin/demo_data_seeder.dart';
import '../features/admin/staff_account_creator.dart';
import '../features/auth/auth_backend.dart';
import '../features/auth/auth_provider.dart';
import '../features/hospital/hospital_provider.dart';
import 'admin_shell.dart';
import 'hospital_shell.dart';
import 'web_login_screen.dart';

/// The Blood Connect website for staff: hospitals and the blood bank.
class StaffWebApp extends StatelessWidget {
  /// Tests can pass their own data.
  final HospitalProvider? hospital;
  final AdminProvider? admin;
  final AuthProvider? auth;

  /// Where accounts live. Null means the offline pretend accounts.
  final AuthBackend? backend;

  /// Makes hospital staff logins. Null means none are really made.
  final StaffAccountCreator? staffCreator;

  /// Fills the database with pretend data. Null means the button is hidden.
  final DemoDataSeeder? demoSeeder;

  const StaffWebApp({
    super.key,
    this.hospital,
    this.admin,
    this.auth,
    this.backend,
    this.staffCreator,
    this.demoSeeder,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              auth ??
              (AuthProvider(surface: AppSurface.web, backend: backend)
                ..checkAuth()),
        ),
        Provider<StaffAccountCreator>.value(
            value: staffCreator ?? const NoStaffAccountCreator()),
        Provider<DemoDataSeeder>.value(
            value: demoSeeder ?? const NoDemoDataSeeder()),
        ChangeNotifierProvider(create: (_) => hospital ?? HospitalProvider()),
        ChangeNotifierProvider(create: (_) => admin ?? AdminProvider()),
      ],
      child: MaterialApp(
        title: 'Blood Connect Staff',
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
      // A light grey page, so the white cards stand out.
      scaffoldBackgroundColor: const Color(0xFFF4F5F7),
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        indicatorColor: AppColors.errorLight,
        indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(10))),
        selectedIconTheme: IconThemeData(color: AppColors.primary),
        unselectedIconTheme: IconThemeData(color: AppColors.textSecondary),
        selectedLabelTextStyle: TextStyle(
            color: AppColors.primary, fontWeight: FontWeight.w700),
        unselectedLabelTextStyle: TextStyle(
            color: AppColors.textSecondary, fontWeight: FontWeight.w600),
      ),
      dataTableTheme: DataTableThemeData(
        // A soft red header, and a light highlight on the row under the mouse.
        headingRowColor: const WidgetStatePropertyAll(Color(0xFFFFF1F1)),
        headingTextStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryDark),
        dataRowColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered)
              ? const Color(0xFFFFF8F8)
              : null,
        ),
        dividerThickness: 0.6,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.errorBorder),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.primaryDark,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: AppColors.errorLight,
        checkmarkColor: AppColors.primary,
        side: const BorderSide(color: AppColors.border),
        secondarySelectedColor: AppColors.errorLight,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.errorLight
                : Colors.white,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
          side: const WidgetStatePropertyAll(
              BorderSide(color: AppColors.errorBorder)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border),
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

/// Login when signed out. When signed in, each role gets its own pages.
/// Logging in or out swaps the page by itself, with no route to manage.
///
/// The role check also lives in AuthProvider (a donor can't get in at all),
/// so a role with no pages here is shown Login, never a blank screen.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return switch (auth.status) {
      AuthStatus.unknown =>
        const Scaffold(body: Center(child: CircularProgressIndicator())),
      AuthStatus.authenticated => switch (auth.user) {
          final u? when u.isAdmin => const AdminShell(),
          final u? when u.isHealthcare => const HospitalShell(),
          _ => const WebLoginScreen(),
        },
      AuthStatus.unauthenticated => const WebLoginScreen(),
    };
  }
}
