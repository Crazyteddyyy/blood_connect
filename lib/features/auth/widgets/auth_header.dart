import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Hero tag shared by the Login and Sign up headers, so the red band
/// stays put while the forms slide between the two screens.
const String authHeaderHeroTag = 'auth-header';

/// The red Blood Connect header shared by Splash, Login and Sign up.
///
/// [progress] 0 = full red splash (title centred, slogan).
/// [progress] 1 = red band across the top (title left, [message]).
/// Splash draws it at 0 and Login animates it 0 -> 1, so the hand-over
/// between the two screens is seamless.
class AuthHeader extends StatelessWidget {
  final double progress;
  final double height;
  final double topPadding;
  final double titleOpacity;
  final String message;
  final Widget? leading;

  /// Set only during the Login <-> Sign up flight: [fromMessage] fades
  /// out, then [message] fades in, as [messageSwap] goes 0 -> 1.
  final String? fromMessage;
  final double messageSwap;

  static const String slogan = 'Give blood. Save lives.';
  static const String welcome = 'Welcome back! Log in to continue.';
  static const String join = 'Join us and start saving lives.';

  const AuthHeader({
    super.key,
    required this.progress,
    required this.height,
    this.topPadding = 0,
    this.titleOpacity = 1,
    this.message = welcome,
    this.leading,
    this.fromMessage,
    this.messageSwap = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = progress.clamp(0.0, 1.0);
    // Slogan fades out, the message fades in, in the middle of the move.
    final swap = const Interval(0.25, 0.6).transform(t);
    // Text goes from centred to left-aligned.
    final x = lerpDouble(0, -1, Curves.easeInOut.transform(t))!;

    // Material (not Container) so text keeps its style while the header
    // flies between screens as a Hero.
    return Material(
      color: AppColors.primary,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(28, topPadding, 28, 0),
              child: Align(
                alignment: Alignment(x, 0),
                child: Opacity(
                  opacity: titleOpacity,
                  child: IntrinsicWidth(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment(x, 0),
                          child: Text(
                            'BLOOD CONNECT',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: lerpDouble(26, 22, t),
                              fontWeight: FontWeight.w600,
                              letterSpacing: 5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Stack(
                          alignment: Alignment(x, 0),
                          children: fromMessage == null
                              ? [
                                  Opacity(
                                    opacity: 1 - swap,
                                    child: _line(slogan),
                                  ),
                                  Opacity(
                                    opacity: swap,
                                    child: _line(message),
                                  ),
                                ]
                              : [
                                  Opacity(
                                    opacity: 1 -
                                        const Interval(0, 0.45)
                                            .transform(messageSwap),
                                    child: _line(fromMessage!),
                                  ),
                                  Opacity(
                                    opacity: const Interval(0.55, 1)
                                        .transform(messageSwap),
                                    child: _line(message),
                                  ),
                                ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (leading != null)
              Positioned(top: topPadding + 4, left: 8, child: leading!),
          ],
        ),
      ),
    );
  }

  Widget _line(String text) => Text(
        text,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: Color(0xE6FFFFFF),
        ),
      );
}

/// Hero flight for the header. The red band stays still; only the
/// message line changes ("Welcome back!" out, then "Join us" in), and the
/// back arrow fades with it.
Widget authHeaderFlight(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  // `animation` is 0 on the lower screen (Login) and 1 on the pushed one
  // (Sign up), on both push and pop.
  final push = direction == HeroFlightDirection.push;
  final lower = ((push ? fromContext : toContext).widget as Hero).child
      as AuthHeader;
  final upper = ((push ? toContext : fromContext).widget as Hero).child
      as AuthHeader;
  return AnimatedBuilder(
    animation: animation,
    builder: (context, _) => AuthHeader(
      progress: 1,
      height: upper.height,
      topPadding: upper.topPadding,
      message: upper.message,
      fromMessage: lower.message,
      messageSwap: animation.value,
      leading: upper.leading == null
          ? null
          : Opacity(opacity: animation.value, child: upper.leading),
    ),
  );
}
