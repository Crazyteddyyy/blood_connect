import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/auth/local_auth_backend.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/profile/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// A backend where the email starts unverified, and the link can be opened.
class _UnverifiedBackend extends LocalAuthBackend {
  bool verified = false;
  int sent = 0;
  bool failSend = false;

  @override
  Future<bool> isEmailVerified() async => verified;

  @override
  Future<void> sendEmailVerification() async {
    if (failSend) throw const AuthFailure('Too many tries.');
    sent++;
  }
}

void main() {
  Future<(AuthProvider, _UnverifiedBackend)> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    final backend = _UnverifiedBackend();
    final auth = AuthProvider(backend: backend);
    await auth.loginWithMockUser();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return (auth, backend);
  }

  testWidgets('an unverified email shows the card', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('verifyEmailCard')), findsOneWidget);
    expect(find.text('Verify your email'), findsOneWidget);
  });

  testWidgets('Send again sends the link', (tester) async {
    final (_, backend) = await pump(tester);
    await tester.tap(find.text('Send again'));
    await tester.pumpAndSettle();
    expect(backend.sent, 1);
    expect(find.textContaining('Email sent'), findsOneWidget);
  });

  testWidgets('a failed send says why', (tester) async {
    final (_, backend) = await pump(tester);
    backend.failSend = true;
    await tester.tap(find.text('Send again'));
    await tester.pumpAndSettle();
    expect(find.text('Too many tries.'), findsOneWidget);
  });

  testWidgets('I have verified: not yet, then yes hides the card', (
    tester,
  ) async {
    final (_, backend) = await pump(tester);
    await tester.tap(find.text('I have verified'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not verified yet'), findsOneWidget);
    expect(find.byKey(const Key('verifyEmailCard')), findsOneWidget);

    backend.verified = true;
    await tester.tap(find.text('I have verified'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('verifyEmailCard')), findsNothing);
  });

  testWidgets('a verified email shows no card', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthProvider(); // pretend accounts say verified
    await auth.loginWithMockUser();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('verifyEmailCard')), findsNothing);
  });
}
