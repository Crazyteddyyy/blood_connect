import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_controller.dart';
import '../core/constants/app_constants.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/auth_backend.dart';
import '../features/admin/campaign_repository.dart';
import '../features/appointments/appointment_feed.dart';
import '../features/appointments/appointment_repository.dart';
import '../features/campaigns/campaign_feed.dart';
import '../features/profile/location_sharing.dart';
import '../features/emergency/emergency_feed.dart';
import '../features/hospital/request_repository.dart';
import 'routes.dart';

class BloodConnectApp extends StatelessWidget {
  /// Where accounts live. Null means the offline pretend accounts.
  final AuthBackend? backend;

  /// Where emergency requests live. Null means the pretend request.
  final RequestRepository? requestRepository;

  /// Where campaigns live. Null means the fixed list.
  final CampaignRepository? campaignRepository;

  /// Where appointments live. Null means the fixed list.
  final AppointmentRepository? appointmentRepository;

  /// Where a donor's shared area is kept. Null means no sharing.
  final DonorLocationRepository? donorLocationRepository;

  const BloodConnectApp({
    super.key,
    this.backend,
    this.requestRepository,
    this.campaignRepository,
    this.appointmentRepository,
    this.donorLocationRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              ThemeController(storage: const FlutterSecureStorage())..load(),
        ),
        ChangeNotifierProvider(create: (_) => AuthProvider(backend: backend)),
        if (donorLocationRepository != null)
          ChangeNotifierProxyProvider<AuthProvider, LocationSharing>(
            create: (_) => LocationSharing(donorLocationRepository!),
            update: (_, auth, sharing) => sharing!..attach(auth.user),
          ),
        if (appointmentRepository != null)
          ChangeNotifierProxyProvider<AuthProvider, AppointmentFeed>(
            create: (_) => AppointmentFeed(appointmentRepository!),
            update: (_, auth, feed) => feed!..attach(auth.user),
          ),
        if (campaignRepository != null)
          ChangeNotifierProxyProvider<AuthProvider, CampaignFeed>(
            create: (_) => CampaignFeed(campaignRepository!),
            update: (_, auth, feed) => feed!..attach(auth.user),
          ),
        if (requestRepository != null)
          ChangeNotifierProxyProvider<AuthProvider, EmergencyFeed>(
            create: (_) => EmergencyFeed(requestRepository!),
            update: (_, auth, feed) => feed!..attach(auth.user),
          ),
      ],
      child: Builder(
        builder: (context) => ThemeScope(
          controller: context.read<ThemeController>(),
          builder: (context, theme) => MaterialApp(
            title: 'Blood Connect',
            debugShowCheckedModeBanner: false,
            theme: theme,
            scrollBehavior: const _NoStretchScrollBehavior(),
            initialRoute: AppConstants.routeSplash,
            routes: AppRoutes.routes,
          ),
        ),
      ),
    );
  }
}

/// Disables the rubber-band overscroll stretch on iOS and all platforms.
class _NoStretchScrollBehavior extends ScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();

  // Default only allows touch drag. Add mouse + trackpad so the
  // swipe row also drags on Windows, Chrome and with an emulator mouse.
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
