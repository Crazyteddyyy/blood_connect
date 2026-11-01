import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/app/blood_connect_app.dart';
import 'package:blood_connect/core/constants/app_constants.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/screens/login_screen.dart';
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
        routes: {
          AppConstants.routeHome: (_) => const Scaffold(body: Text('HOME')),
        },
      ),
    );

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('splash shows name and slogan, then intro ends on Login',
      (tester) async {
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

  testWidgets('reopening the app from the background replays the intro',
      (tester) async {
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

  testWidgets('social buttons say coming soon', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    for (final p in ['Facebook', 'Google', 'Apple']) {
      await tester.tap(find.bySemanticsLabel('Continue with $p'));
      await tester.pump();
      expect(find.text('$p sign-in is coming soon.'), findsOneWidget);
    }
    expect(find.text('HOME'), findsNothing);
  });

  testWidgets('Dev Login goes to Home', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    await tester.tap(find.text('Dev Login'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('empty form shows errors, eye toggles password', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_login());
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pump();
    expect(find.text('HOME'), findsNothing);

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
