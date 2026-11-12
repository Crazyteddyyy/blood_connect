import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/auth_backend.dart';
import 'routes.dart';

class BloodConnectApp extends StatelessWidget {
  /// Where accounts live. Null means the offline pretend accounts.
  final AuthBackend? backend;

  const BloodConnectApp({super.key, this.backend});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(backend: backend)),
      ],
      child: MaterialApp(
        title: 'Blood Connect',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        scrollBehavior: const _NoStretchScrollBehavior(),
        initialRoute: AppConstants.routeSplash,
        routes: AppRoutes.routes,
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
