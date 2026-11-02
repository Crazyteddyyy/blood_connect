import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/web/hospital_shell.dart';
import 'package:blood_connect/web/hospital_web_app.dart';
import 'package:blood_connect/web/web_login_screen.dart';
import 'package:blood_connect/web/widgets/request_widgets.dart';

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
    expect(find.byType(Badge), findsOneWidget);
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

  part3();
}

/// The rows of the one table on screen.
List<DataRow> rows(WidgetTester tester) =>
    tester.widget<DataTable>(find.byType(DataTable)).rows;

/// Part 3: Dashboard, Requests list, New Request.
void part3() {
  Future<void> openApp(WidgetTester tester,
      {HospitalProvider? hospital}) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HospitalWebApp(hospital: hospital));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
  }

  Future<void> openRequests(WidgetTester tester) async {
    await tester.tap(find.descendant(
        of: find.byType(NavigationRail), matching: find.text('Requests')));
    await tester.pumpAndSettle();
  }

  testWidgets('Dashboard shows real numbers and the active requests',
      (tester) async {
    await openApp(tester);
    expect(find.text('Hello, Dr. Aisyah Karim'), findsOneWidget);
    expect(find.text('Hospital Kuala Lumpur'), findsOneWidget);
    // Open 2, on the way 2, filled this month 1, bank types low 4.
    expect(find.text('Open requests'), findsOneWidget);
    expect(find.text('Filled this month'), findsOneWidget);
    expect(find.text('Blood types low at the bank'), findsOneWidget);
    // Active table: the O+ and B- requests, not the fulfilled A+.
    expect(find.text('O+'), findsOneWidget);
    expect(find.text('B-'), findsOneWidget);
    expect(find.text('A+'), findsNothing);
    expect(find.text('Critical'), findsOneWidget);
    expect(find.text('Partly filled'), findsNothing);
    expect(find.text('Open'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Dashboard row opens Requests with that row selected',
      (tester) async {
    await openApp(tester);
    await tester.tap(find.text('B-'));
    await tester.pumpAndSettle();
    expect(find.text('Emergency Requests'), findsOneWidget);
    expect(rows(tester).where((r) => r.selected).length, 1);
  });

  testWidgets('New Request needs a blood type, then posts and alerts',
      (tester) async {
    await openApp(tester);
    await tester.tap(find.text('New Request'));
    await tester.pumpAndSettle();

    // No blood type picked: refuses.
    await tester.tap(find.text('Post and Alert Donors'));
    await tester.pumpAndSettle();
    expect(find.text('Pick the blood type first.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'AB+'));
    await tester.pumpAndSettle();
    // All 11 donors within 10 km... who can donate now can give to AB+.
    expect(find.textContaining('can give to AB+'), findsOneWidget);

    await tester.tap(find.byTooltip('More donors'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Needs it today  ');
    await tester.tap(find.text('Post and Alert Donors'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('donors alerted'), findsOneWidget);
    // Now on Requests, newest request highlighted, badge is 3.
    expect(find.text('AB+'), findsOneWidget);
    expect(find.text('Just now'), findsOneWidget);
    expect(find.text('0/4'), findsOneWidget); // 3 + 1 more
    final badge = tester.widget<Badge>(find.byType(Badge));
    expect((badge.label as Text).data, '3');
    expect(tester.takeException(), isNull);
  });

  testWidgets('New Request warns when no donor can give, still posts',
      (tester) async {
    await openApp(tester, hospital: HospitalProvider(donors: const []));
    await tester.tap(find.text('New Request'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'O-'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No donors within 10 km'), findsOneWidget);

    await tester.tap(find.text('Post and Alert Donors'));
    await tester.pumpAndSettle();
    expect(find.text('Posted. No matching donors nearby to alert.'),
        findsOneWidget);
  });
  testWidgets('Cancel closes the form without posting', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('New Request'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'A+'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('A+'), findsNothing);
  });

  testWidgets('Requests: filter Active / Past / All', (tester) async {
    await openApp(tester);
    await openRequests(tester);
    expect(rows(tester).length, 2);

    await tester.tap(find.textContaining('Past'));
    await tester.pumpAndSettle();
    expect(rows(tester).length, 1);
    expect(find.text('A+'), findsOneWidget);
    expect(find.text('Fulfilled'), findsOneWidget);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(rows(tester).length, 3);
  });

  testWidgets('Requests: sort by Needed flips order', (tester) async {
    await openApp(tester);
    await openRequests(tester);
    String firstType() =>
        (rows(tester).first.cells.first.child as BloodTypeTag).type;
    await tester.tap(find.text('Needed'));
    await tester.pumpAndSettle();
    final ascending = firstType();
    await tester.tap(find.text('Needed'));
    await tester.pumpAndSettle();
    expect(firstType(), isNot(ascending));
  });

  testWidgets('narrow window: tables scroll sideways, no overflow',
      (tester) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const HospitalWebApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The side menu is icons-only here, so tap the icon.
    await tester.tap(find.byIcon(Icons.list_alt));
    await tester.pumpAndSettle();
    expect(find.text('Emergency Requests'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
