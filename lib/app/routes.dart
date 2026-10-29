import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../features/auth/screens/splash_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/reset_link_sent_screen.dart';
import '../features/home/screens/home_screen.dart';
import '../features/emergency/screens/emergency_screen.dart';
import '../features/appointments/screens/appointments_screen.dart';
import '../features/history/screens/history_screen.dart';
import '../features/campaigns/screens/campaigns_screen.dart';
import '../features/profile/screens/profile_screen.dart';

class AppRoutes {
  AppRoutes._();

  static Map<String, WidgetBuilder> get routes => {
        AppConstants.routeSplash: (_) => const SplashScreen(),
        AppConstants.routeLogin: (_) => const LoginScreen(),
        AppConstants.routeRegister: (_) => const RegisterScreen(),
        AppConstants.routeForgotPassword: (_) => const ForgotPasswordScreen(),
        AppConstants.routeResetLinkSent: (_) => const ResetLinkSentScreen(),
        AppConstants.routeHome: (_) => const HomeScreen(),
        AppConstants.routeEmergency: (_) => const EmergencyScreen(),
        AppConstants.routeAppointments: (_) => const AppointmentsScreen(),
        AppConstants.routeHistory: (_) => const HistoryScreen(),
        AppConstants.routeCampaigns: (_) => const CampaignsScreen(),
        AppConstants.routeProfile: (_) => const ProfileScreen(),
      };
}
