import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/web/hospital_shell.dart';
import 'package:blood_connect/web/hospital_web_app.dart';
import 'package:blood_connect/web/web_login_screen.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> desktop(WidgetTester tester, {double w = 1280}) async {
    tester.view.physicalSize = Size(w, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const HospitalWebApp());
    await tester.pumpAndSettle();
  }

  // The fake backend waits 600 ms, like a real server.
  Future<void> waitForServer(WidgetTester tester) async {
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
  }

  testWidgets('starts on the login page with no sign-up', (tester) async {
    await desktop(tester);
    expect(find.byType(WebLoginScreen), findsOneWidget);
    expect(find.text('Sign up'), findsNothing);
  });

  testWidgets('Dev Login opens the hospital pages', (tester) async {
    await desktop(tester);
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await waitForServer(tester);
    expect(find.byType(HospitalShell), findsOneWidget);
    for (final p in HospitalPage.values) {
      expect(find.text(p.label), findsWidgets);
    }
    // Badge on Requests = open requests in the fake data.
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a donor account gets a clear message', (tester) async {
    await desktop(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'test@gmail.com');
    await tester.enterText(fields.at(1), 'test1234');
    await tester.tap(find.text('Log In'));
    await waitForServer(tester);
    expect(find.byType(HospitalShell), findsNothing);
    expect(find.textContaining('This website is for hospital staff'),
        findsOneWidget);
  });

  testWidgets('side menu switches pages; Settings logs out', (tester) async {
    await desktop(tester);
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await waitForServer(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Dr. Aisyah Karim'), findsOneWidget);
    expect(find.text('Hospital Kuala Lumpur'), findsOneWidget);

    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log Out').last); // confirm
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(WebLoginScreen), findsOneWidget);
  });

  testWidgets('narrow window shows icons only, no overflow', (tester) async {
    await desktop(tester, w: 700);
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await waitForServer(tester);
    expect(find.byType(HospitalShell), findsOneWidget);
    expect(find.text('Blood Connect'), findsNothing); // rail is compact
    expect(tester.takeException(), isNull);
  });
}
