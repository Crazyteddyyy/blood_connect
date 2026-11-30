import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/app/blood_connect_app.dart';
import 'package:blood_connect/core/constants/app_constants.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/screens/login_screen.dart';
import 'package:blood_connect/features/auth/screens/reset_link_sent_screen.dart';
import 'package:blood_connect/features/home/screens/home_screen.dart';
import 'package:blood_connect/features/auth/widgets/auth_header.dart';

Future<void> _loadInter() async {
  final loader = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
  await loader.load();
}

void _phone(WidgetTester tester, {double h = 2400}) {
  tester.view.physicalSize = Size(1080, h);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget _login({bool intro = false}) => ChangeNotifierProvider(
  create: (_) => AuthProvider(),
  child: MaterialApp(
    home: LoginScreen(playIntro: intro),
    routes: {AppConstants.routeHome: (_) => const Scaffold(body: Text('HOME'))},
  ),
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('splash shows name and slogan, then intro ends on Login', (
    tester,
  ) async {
    _phone(tester);
    await _loadInter();
    await tester.pumpWidget(const BloodConnectApp());
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('BLOOD CONNECT'), findsOneWidget);
    expect(find.text(AuthHeader.slogan), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Login'), findsWidgets);
    expect(find.text(AuthHeader.welcome), findsOneWidget);
    expect(find.text('Dev Login'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('intro starts as a full red screen and shrinks', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login(intro: true));
    final full = tester.getSize(find.byType(AuthHeader)).height;
    expect(full, 800);
    await tester.pumpAndSettle();
    final small = tester.getSize(find.byType(AuthHeader)).height;
    expect(small, lessThan(300));
  });

  testWidgets('reopening the app from the background replays the intro', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    expect(tester.getSize(find.byType(AuthHeader)).height, lessThan(300));

    // Leave the app (Home button), then come back.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(tester.getSize(find.byType(AuthHeader)).height, 800);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AuthHeader)).height, lessThan(300));
  });

  testWidgets('Login has no Facebook, Google or Apple buttons', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    for (final p in ['Facebook', 'Google', 'Apple']) {
      expect(find.bySemanticsLabel('Continue with $p'), findsNothing);
    }
    expect(find.text('Or'), findsNothing);
  });

  testWidgets('the reset link page has no Open Email App button', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(const MaterialApp(home: ResetLinkSentScreen()));
    expect(find.text('Check your inbox'), findsOneWidget);
    expect(find.text('Back to Sign In'), findsOneWidget);
    expect(find.text('Open Email App'), findsNothing);
  });

  testWidgets('Dev Login: Home fades in over Login', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    await tester.tap(find.text('Dev Login'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    // Mid-fade: both screens are there, Home part-way visible.
    expect(find.byType(LoginScreen), findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.byType(HomeScreen),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, inExclusiveRange(0.2, 0.8));

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('empty form shows errors, eye toggles password', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pump();
    expect(find.byType(HomeScreen), findsNothing);

    final pw = find.byType(EditableText).last;
    expect(tester.widget<EditableText>(pw).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(tester.widget<EditableText>(pw).obscureText, isFalse);
  });

  testWidgets('small phone with keyboard does not overflow', (tester) async {
    _phone(tester, h: 1800);
    await _loadInter();
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpWidget(_login());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
