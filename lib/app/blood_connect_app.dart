import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/l10n/locale_provider.dart';
import '../core/theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../core/constants/app_constants.dart';
import '../features/auth/auth_provider.dart';
import 'routes.dart';

class BloodConnectApp extends StatelessWidget {
  const BloodConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()..load()),
      ],
      child: Consumer<LocaleProvider>(
        builder: (context, language, _) => MaterialApp(
          title: 'Blood Connect',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          // null = follow the phone's language.
          locale: language.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          scrollBehavior: const _NoStretchScrollBehavior(),
          initialRoute: AppConstants.routeSplash,
          routes: AppRoutes.routes,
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
