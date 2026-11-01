import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:blood_connect/core/constants/app_constants.dart';
import 'package:blood_connect/features/auth/widgets/auth_header.dart';
import 'package:blood_connect/features/home/screens/home_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/app/blood_connect_app.dart';
import 'package:blood_connect/features/auth/screens/login_screen.dart';

void main() {
  testWidgets('App launches and lands on Login', (WidgetTester tester) async {
    // No saved token, so the splash should send us to Login.
    FlutterSecureStorage.setMockInitialValues({});
    // Phone-sized screen, so Login lays out like it does on a device.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // Tests use a blocky placeholder font by default; load real Inter so
    // text is measured like on a device.
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();

    await tester.pumpWidget(const BloodConnectApp());
    // Wait out the 2-second splash delay.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Logged in: Home fades in over the red splash',
      (WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues({
      AppConstants.tokenKey: 'fake-token',
      AppConstants.userKey: jsonEncode({
        'id': 't1',
        'name': 'Test User',
        'email': 'test@gmail.com',
        'bloodGroup': 'O+',
      }),
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();

    await tester.pumpWidget(const BloodConnectApp());
    // Splash, then the fade starts.
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump();
    // Home is built at once, under a copy of the splash.
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('BLOOD CONNECT'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250)); // wait, then start
    await tester.pump(const Duration(milliseconds: 450));
    // Mid-fade: the red copy is part-way gone.
    final cover = tester.widget<Opacity>(find
        .ancestor(of: find.byType(AuthHeader), matching: find.byType(Opacity))
        .first);
    expect(cover.opacity, inExclusiveRange(0.1, 0.9));

    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('BLOOD CONNECT'), findsNothing);

    // Leave the app and come back: Home fades in again.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    final fade = tester.widget<FadeTransition>(find
        .descendant(
            of: find.byType(HomeScreen), matching: find.byType(FadeTransition))
        .first);
    expect(fade.opacity.value, lessThan(0.1));
    await tester.pump(const Duration(milliseconds: 800));
    expect(fade.opacity.value, 1);
  });
}
