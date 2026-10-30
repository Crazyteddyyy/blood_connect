import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/app/routes.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/profile/screens/profile_screen.dart';

void main() {
  Future<AuthProvider> pumpProfile(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    FlutterSecureStorage.setMockInitialValues({});
    final auth = AuthProvider();
    await auth.loginWithMockUser();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
          // All app routes except '/' (Splash timer). Login is a stub so the
          // test font can't trip a layout overflow there.
          routes: {...AppRoutes.routes}
            ..remove(AppRoutes.splash)
            ..[AppRoutes.login] = (_) => const Scaffold(body: Text('LOGIN')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  testWidgets('shows user and stats', (tester) async {
    await pumpProfile(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Jayson Wong'), findsOneWidget);
    expect(find.text('🩸 O+ Donor'), findsOneWidget);
    expect(find.text('DONATIONS'), findsOneWidget);
  });

  testWidgets('edit name updates profile', (tester) async {
    final auth = await pumpProfile(tester);
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Jay Wong');
    await tester.pump(); // rebuild so Save turns on
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(auth.user!.name, 'Jay Wong');
    expect(find.text('Jay Wong'), findsOneWidget);
    expect(find.text('Profile updated'), findsOneWidget);
  });

  testWidgets('logout clears user and goes to login', (tester) async {
    final auth = await pumpProfile(tester);
    await tester.ensureVisible(find.text('Log Out'));
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log Out'));
    await tester.pumpAndSettle();

    expect(auth.user, isNull);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(find.text('LOGIN'), findsOneWidget);
  });
}
