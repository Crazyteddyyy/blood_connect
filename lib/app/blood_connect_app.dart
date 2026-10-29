import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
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
      ],
      child: MaterialApp(
        title: 'Blood Connect',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: AppConstants.routeSplash,
        routes: AppRoutes.routes,
      ),
    );
  }
}
