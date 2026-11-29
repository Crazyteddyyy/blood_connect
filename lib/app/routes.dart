import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../features/auth/screens/splash_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/reset_link_sent_screen.dart';
import '../features/home/screens/home_screen.dart';
import '../features/emergency/screens/emergency_screen.dart';
import '../features/emergency/screens/donate_confirmed_screen.dart';
import '../features/map/screens/directions_screen.dart';
import '../features/map/screens/nearby_map_screen.dart';
import '../features/appointments/screens/appointments_screen.dart';
import '../features/appointments/screens/book_appointment_screen.dart';
import '../features/appointments/screens/appointment_detail_screen.dart';
import '../features/appointments/screens/reschedule_screen.dart';
import '../features/appointments/screens/cancel_appointment_screen.dart';
import '../features/appointments/screens/past_appointment_detail_screen.dart';
import '../features/history/screens/history_screen.dart';
import '../features/campaigns/screens/campaigns_screen.dart';
import '../features/campaigns/screens/campaign_detail_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/eligibility/screens/eligibility_quiz_screen.dart';

/// Convenience aliases — use these instead of raw strings in Navigator calls.
class AppRoutes {
  AppRoutes._();

  // ── Auth ──
  static const String splash = AppConstants.routeSplash;
  static const String login = AppConstants.routeLogin;
  static const String register = AppConstants.routeRegister;
  static const String forgotPassword = AppConstants.routeForgotPassword;
  static const String resetLinkSent = AppConstants.routeResetLinkSent;

  // ── Donor ──
  static const String home = AppConstants.routeHome;
  static const String emergency = AppConstants.routeEmergency;
  static const String donateConfirmed = AppConstants.routeDonateConfirmed;
  static const String route = AppConstants.routeRouteToHospital;
  static const String nearbyMap = AppConstants.routeNearbyMap;
  static const String directions = AppConstants.routeDirections;
  static const String appointments = AppConstants.routeAppointments;
  static const String bookAppointment = AppConstants.routeBookAppointment;
  static const String appointmentDetail = AppConstants.routeAppointmentDetail;
  static const String reschedule = AppConstants.routeReschedule;
  static const String cancelAppointment = AppConstants.routeCancelAppointment;
  static const String pastAppointmentDetail = AppConstants.routePastAppointmentDetail;
  static const String history = AppConstants.routeHistory;
  static const String campaigns = AppConstants.routeCampaigns;
  static const String campaignDetail = AppConstants.routeCampaignDetail;
  static const String profile = AppConstants.routeProfile;
  static const String editProfile = AppConstants.routeEditProfile;
  static const String eligibilityQuiz = AppConstants.routeEligibilityQuiz;

  static Map<String, WidgetBuilder> get routes => {
        splash: (_) => const SplashScreen(),
        login: (_) => const LoginScreen(),
        register: (_) => const RegisterScreen(),
        forgotPassword: (_) => const ForgotPasswordScreen(),
        resetLinkSent: (_) => const ResetLinkSentScreen(),
        home: (_) => const HomeScreen(),
        emergency: (_) => const EmergencyScreen(),
        donateConfirmed: (_) => const DonateConfirmedScreen(),
        // Emergency request is at Hospital Kuala Lumpur (mock).
        route: (_) =>
            const DirectionsScreen(centreId: 'hkl', title: 'Route to Hospital'),
        nearbyMap: (_) => const NearbyMapScreen(),
        directions: (_) => const DirectionsScreen(),
        appointments: (_) => const AppointmentsScreen(),
        bookAppointment: (_) => const BookAppointmentScreen(),
        appointmentDetail: (_) => const AppointmentDetailScreen(),
        reschedule: (_) => const RescheduleScreen(),
        cancelAppointment: (_) => const CancelAppointmentScreen(),
        pastAppointmentDetail: (_) => const PastAppointmentDetailScreen(),
        history: (_) => const HistoryScreen(),
        campaigns: (_) => const CampaignsScreen(),
        campaignDetail: (_) => const CampaignDetailScreen(),
        profile: (_) => const ProfileScreen(),
        editProfile: (_) => const EditProfileScreen(),
        eligibilityQuiz: (_) => const EligibilityQuizScreen(),
      };
}
