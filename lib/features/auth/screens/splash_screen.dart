import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../auth_provider.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_motion.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await Future.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    await auth.checkAuth();
    if (!mounted) return;
    if (auth.isLoggedIn) {
      // Home fades in over the red splash.
      Navigator.pushReplacement(context, splashToHomeRoute());
      return;
    }
    // No page transition: Login's first frame looks exactly like this
    // splash, then its red header shrinks into the curve.
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        settings: const RouteSettings(name: AppConstants.routeLogin),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondary) => const LoginScreen(playIntro: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: LayoutBuilder(
        builder: (context, box) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: Curves.easeOut,
          builder: (context, v, _) => AuthHeader(
            progress: 0,
            height: box.maxHeight,
            topPadding: MediaQuery.paddingOf(context).top,
            titleOpacity: v,
          ),
        ),
      ),
    );
  }
}
