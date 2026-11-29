class AppConstants {
  AppConstants._();

  // API
  static const String baseUrl = 'http://10.0.2.2:8080/api'; // Android emulator → localhost
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);

  // Auth
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';

  // Blood groups
  static const List<String> bloodGroups = [
    'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-',
  ];

  // Donation policy
  static const int rescheduleHoursCutoff = 48;
  static const int donationIntervalDays = 56; // 8 weeks between donations

  // Pagination
  static const int pageSize = 10;

  // Named routes
  static const String routeSplash = '/';
  static const String routeLogin = '/login';
  static const String routeRegister = '/register';
  static const String routeForgotPassword = '/forgot-password';
  static const String routeResetLinkSent = '/reset-link-sent';
  static const String routeHome = '/home';
  static const String routeEmergency = '/emergency';
  static const String routeDonateConfirmed = '/donate-confirmed';
  static const String routeRouteToHospital = '/route-to-hospital';
  static const String routeNearbyMap = '/nearby-map';
  static const String routeDirections = '/directions';
  static const String routeAppointments = '/appointments';
  static const String routeBookAppointment = '/book-appointment';
  static const String routeAppointmentDetail = '/appointment-detail';
  static const String routeReschedule = '/reschedule';
  static const String routeCancelAppointment = '/cancel-appointment';
  static const String routeHistory = '/history';
  static const String routePastAppointmentDetail = '/past-appointment-detail';
  static const String routeCampaigns = '/campaigns';
  static const String routeCampaignDetail = '/campaign-detail';
  static const String routeProfile = '/profile';
  static const String routeEditProfile = '/edit-profile';
  static const String routeEligibilityQuiz = '/eligibility-quiz';
}
