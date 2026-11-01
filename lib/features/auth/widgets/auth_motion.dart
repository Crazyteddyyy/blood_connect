import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../home/screens/home_screen.dart';

/// Route between Login and Sign up. The red header is a Hero, so it stays
/// put while the new form slides in from the right.
Route<T> authRoute<T>(Widget page, {String? name}) => PageRouteBuilder<T>(
      settings: RouteSettings(name: name),
      transitionDuration: const Duration(milliseconds: 550),
      reverseTransitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (context, animation, secondary) => page,
      transitionsBuilder: (context, animation, secondary, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero)
              .animate(curved),
          child: child,
        );
      },
    );

/// Route from the splash into Home when already logged in. No route
/// animation: Home draws a copy of the splash on top and fades it away
/// once it's ready (see HomeScreen.fromSplash).
Route<void> splashToHomeRoute() => PageRouteBuilder<void>(
      settings: const RouteSettings(name: AppConstants.routeHome),
      transitionDuration: Duration.zero,
      pageBuilder: (context, animation, secondary) =>
          const HomeScreen(fromSplash: true),
    );

/// Route into Home after logging in or signing up: Home fades in over
/// the screen you were on.
Route<void> homeRoute() => PageRouteBuilder<void>(
      settings: const RouteSettings(name: AppConstants.routeHome),
      transitionDuration: const Duration(milliseconds: 900),
      pageBuilder: (context, animation, secondary) => const HomeScreen(),
      transitionsBuilder: (context, animation, secondary, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
          child: child,
        );
      },
    );

/// Fades and lifts [child] in as its screen arrives. Give each row a
/// rising [index] so the form builds up one row after another.
class StaggerIn extends StatelessWidget {
  final int index;
  final Widget child;

  const StaggerIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.animation;
    if (route == null || MediaQuery.disableAnimationsOf(context)) return child;
    final start = (0.25 + index * 0.06).clamp(0.0, 0.8);
    final a = CurvedAnimation(
      parent: route,
      curve: Interval(start, (start + 0.4).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
            .animate(a),
        child: child,
      ),
    );
  }
}
