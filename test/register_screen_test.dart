import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/screens/login_screen.dart';
import 'package:blood_connect/features/auth/screens/register_screen.dart';
import 'package:blood_connect/features/auth/widgets/auth_header.dart';

void _phone(WidgetTester tester, {double h = 2400}) {
  tester.view.physicalSize = Size(1080, h);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget _app() => ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: const MaterialApp(home: LoginScreen()),
    );

Future<void> _openSignUp(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Sign up'));
  await tester.tap(find.text('Sign up'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Sign up slides in with the header kept in place',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    expect(tester.getTopLeft(find.byType(AuthHeader)).dy, 0);

    await tester.tap(find.text('Sign up'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    // Mid-way: the new form is still sliding in from the right...
    final title = find.text('Sign up').last;
    expect(tester.getTopLeft(title).dx, greaterThan(24));
    // ...while the red header has not moved.
    expect(tester.getTopLeft(find.byType(AuthHeader).last).dy, 0);

    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text(AuthHeader.join), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Log in link and back arrow return to Login', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());

    await _openSignUp(tester);
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.text(AuthHeader.welcome), findsOneWidget);

    await _openSignUp(tester);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsNothing);
  });

  testWidgets('empty form shows errors, including birthday', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await _openSignUp(tester);

    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.text('Pick your birthday'), findsOneWidget);
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('small phone with keyboard does not overflow', (tester) async {
    _phone(tester, h: 1800);
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    await tester.pumpWidget(_app());
    await _openSignUp(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
