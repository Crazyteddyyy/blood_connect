import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  part4();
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
    expect(find.text('AB+'), findsNWidgets(2)); // table row + details
    expect(find.text('Just now'), findsOneWidget);
    expect(find.text('4 donors needed'), findsOneWidget);
    expect(find.text('Needs it today'), findsOneWidget);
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

/// Part 4: request details, responses, find donors, blood bank, close.
void part4() {
  Future<void> openDetails(
    WidgetTester tester, {
    double width = 1400,
    String type = 'O+',
    HospitalProvider? hospital,
  }) async {
    // Real font, so a layout overflow can't hide behind the test font.
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HospitalWebApp(hospital: hospital));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.list_alt));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BloodTypeTag, type));
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    // Only the tab bar of the details panel, not the side menu.
    final bar = find.byWidgetPredicate((w) =>
        w is SegmentedButton &&
        w.segments.any((s) => s.label is Text && (s.label as Text).data == label));
    await tester.tap(find.descendant(of: bar, matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  testWidgets('clicking a row opens its details next to the table',
      (tester) async {
    await openDetails(tester);
    expect(find.text('5 donors needed'), findsOneWidget);
    expect(find.textContaining('Road accident patient'), findsOneWidget);
    expect(find.text('0 of 5 donated · 2 on the way · 5 still needed'),
        findsOneWidget);
    expect(find.text('Responses (2)'), findsOneWidget);
    expect(find.text('Jayson W. · O+'), findsOneWidget);
    expect(find.text('Hafiz M. · O+'), findsOneWidget);
    expect(find.text('On the way'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('on the way -> arrived -> donated, with a confirm step',
      (tester) async {
    await openDetails(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Arrived').first);
    await tester.pumpAndSettle();
    expect(find.text('At the hospital'), findsOneWidget);
    expect(find.text('On the way'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Mark donated'));
    await tester.pumpAndSettle();
    expect(find.text('Mark Jayson W. as donated?'), findsOneWidget);

    // Cancel changes nothing.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('At the hospital'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Mark donated'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Mark donated')));
    await tester.pumpAndSettle();
    expect(find.text('Donated'), findsOneWidget);
    expect(find.text('1 of 5 donated · 1 on the way · 4 still needed'),
        findsOneWidget);
    // The table row now reads "Partly filled".
    expect(find.text('Partly filled'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filling the last place says the request is covered',
      (tester) async {
    await openDetails(tester, type: 'B-'); // needs 2, Grace has arrived
    await tester.tap(find.widgetWithText(FilledButton, 'Mark donated'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Mark donated')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 donated · 0 on the way · 1 still needed'),
        findsOneWidget);

    // A second B- donor says yes, arrives, and donates.
    await tester.tap(find.textContaining('Dev: simulate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('said "I Will Donate"'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Arrived'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Mark donated'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Mark donated')));
    await tester.pumpAndSettle();
    expect(find.text('Request fully covered. Thank you!'), findsOneWidget);
    expect(find.text('Fulfilled'), findsWidgets);
  });

  testWidgets('Dev simulate adds the nearest matching donor', (tester) async {
    await openDetails(tester);
    await tester.tap(find.textContaining('Dev: simulate'));
    await tester.pumpAndSettle();
    expect(find.text('Responses (3)'), findsOneWidget);
    expect(find.text('Mei Ling T. · O-'), findsOneWidget); // O- can give to O+
    expect(find.textContaining('Mei Ling T. said'), findsOneWidget);
  });

  testWidgets('Find Donors lists safe donors; Alert marks them alerted',
      (tester) async {
    await openDetails(tester);
    await tab(tester, 'Find Donors');
    expect(find.text('Safe types for O+: O-, O+'), findsOneWidget);
    expect(find.text('Mei Ling T. · O-'), findsOneWidget);
    expect(find.text('Siti A. · O-'), findsOneWidget);
    // Donors who already answered, or are resting, or too far, are left out.
    expect(find.text('Jayson W. · O+'), findsNothing);
    expect(find.text('Farah N. · O+'), findsNothing);
    expect(find.text('Wei Jie K. · O+'), findsNothing);
    expect(find.textContaining('+60'), findsNothing); // no phone numbers

    await tester.tap(find.widgetWithText(OutlinedButton, 'Alert').first);
    await tester.pumpAndSettle();
    expect(find.text('Alerted'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Alert'), findsOneWidget);
  });

  testWidgets('Blood Bank tab shows safe stock and answers a request',
      (tester) async {
    await openDetails(tester);
    await tab(tester, 'Blood Bank');
    expect(find.text('O-: 3 units'), findsOneWidget);
    expect(find.text('O+: 6 units'), findsOneWidget);
    expect(find.text('A+: 24 units'), findsNothing); // not safe for O+

    await tester.tap(find.text('Ask blood bank for stock'));
    await tester.pumpAndSettle();
    expect(find.text('Blood bank replied: 5 units ready to send.'),
        findsOneWidget);
    expect(find.text('Ask blood bank for stock'), findsNothing);
  });

  testWidgets('closing asks first, then tells donors on the way to stop',
      (tester) async {
    await openDetails(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Close request'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('2 donors are on the way'), findsOneWidget);

    // Cancel keeps it open.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Closed'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Close request'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Close request'));
    await tester.pumpAndSettle();

    expect(find.text('Request closed.'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
    expect(find.text('Cancelled'), findsNWidgets(2));
    expect(find.widgetWithText(OutlinedButton, 'Close request'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Arrived'), findsNothing);

    await tab(tester, 'Find Donors');
    expect(find.text('This request is closed.'), findsOneWidget);
    await tab(tester, 'Blood Bank');
    expect(find.text('This request is closed.'), findsOneWidget);
    // Active count (the red number) dropped from 2 to 1.
    final badge = tester.widget<Badge>(find.byType(Badge));
    expect((badge.label as Text).data, '1');
  });

  testWidgets('a fulfilled request shows who donated', (tester) async {
    await openDetails(tester);
    await tester.tap(find.textContaining('Past'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BloodTypeTag, 'A+'));
    await tester.pumpAndSettle();
    expect(find.text('Arjun S. · A+'), findsOneWidget);
    expect(find.text('Donated'), findsOneWidget);
    expect(find.text('1 of 1 donated · 0 on the way · 0 still needed'),
        findsOneWidget);
  });

  testWidgets('narrow window stacks the details under the table',
      (tester) async {
    await openDetails(tester, width: 800);
    expect(find.text('5 donors needed'), findsOneWidget);
    await tab(tester, 'Find Donors');
    await tab(tester, 'Blood Bank');
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide window puts the details beside the table',
      (tester) async {
    await openDetails(tester, width: 1500);
    final table = tester.getRect(find.byType(DataTable));
    final detail = tester.getRect(find.text('5 donors needed'));
    expect(detail.left, greaterThan(table.left));
    expect(detail.top, lessThan(table.bottom)); // same band, not below it
    expect(tester.takeException(), isNull);
  });
}