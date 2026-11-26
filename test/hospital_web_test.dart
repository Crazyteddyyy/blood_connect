import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/core/widgets/confirmation_dialog.dart';
import 'package:blood_connect/features/home/donor_progress.dart';
import 'package:blood_connect/web/admin_shell.dart';
import 'package:blood_connect/web/widgets/stat_card.dart';
import 'package:blood_connect/web/hospital_shell.dart';
import 'package:blood_connect/web/staff_web_app.dart';
import 'package:blood_connect/web/web_login_screen.dart';
import 'package:blood_connect/web/widgets/request_widgets.dart';

/// An icon in the side menu. Pages use some of the same icons, so look only
/// inside the menu.
Finder railIcon(IconData icon) => find.descendant(
    of: find.byType(NavigationRail), matching: find.byIcon(icon));

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> desktop(WidgetTester tester, {double w = 1280}) async {
    tester.view.physicalSize = Size(w, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StaffWebApp());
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
  part5();
  adminPart1();
  adminPart2();
  adminPart3();
  adminPart4();
  adminPart5();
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
    await tester.pumpWidget(StaffWebApp(hospital: hospital));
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

  testWidgets('Requests: Active is open, Past opens with a tap',
      (tester) async {
    await openApp(tester);
    await openRequests(tester);
    expect(find.text('Active (2)'), findsOneWidget);
    expect(find.text('Past (1)'), findsOneWidget);
    expect(rows(tester).length, 2); // only the Active table is open
    expect(find.text('Fulfilled'), findsNothing);

    await tester.tap(find.text('Past (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsNWidgets(2));
    expect(find.text('A+'), findsOneWidget);
    expect(find.text('Fulfilled'), findsOneWidget);

    await tester.tap(find.text('Past (1)')); // closes again
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('Past (1)'), findsOneWidget); // its count stays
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
    await tester.pumpWidget(const StaffWebApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The side menu is icons-only here, so tap the icon.
    await tester.tap(railIcon(Icons.list_alt));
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
    await tester.pumpWidget(StaffWebApp(hospital: hospital));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    await tester.tap(railIcon(Icons.list_alt));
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
/// Part 5: Find Donors and Blood Bank pages.
void part5() {
  Future<void> openPage(
    WidgetTester tester,
    IconData icon, {
    double width = 1400,
    HospitalProvider? hospital,
  }) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StaffWebApp(hospital: hospital));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Hospital KL)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    await tester.tap(railIcon(icon));
    await tester.pumpAndSettle();
  }

  /// Donor names in every table on the page: Ready to donate first, then
  /// Resting (that table is there only when someone is resting).
  List<String> donorNames(WidgetTester tester) => [
        for (final t in tester.widgetList<DataTable>(find.byType(DataTable)))
          for (final r in t.rows) (r.cells.first.child as Text).data!,
      ];

  Future<void> pickType(WidgetTester tester, String type) async {
    await tester.tap(find.widgetWithText(ChoiceChip, type));
    await tester.pumpAndSettle();
  }

  group('Find Donors page', () {
    testWidgets('asks for a blood type first', (tester) async {
      await openPage(tester, Icons.group_outlined);
      expect(find.textContaining("Pick the patient's blood type"),
          findsOneWidget);
      expect(find.byType(DataTable), findsNothing);
    });

    testWidgets('lists only safe donors, nearest first', (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O+');
      // O+ patient: O+ and O- donors, within 10 km, not resting.
      expect(donorNames(tester),
          ['Jayson W.', 'Mei Ling T.', 'Siti A.', 'Hafiz M.']);
      expect(find.textContaining('4 matching donors'), findsOneWidget);
      expect(find.textContaining('safe types: O-, O+'), findsOneWidget);
      // Never anyone with a type that cannot give to O+.
      expect(find.text('Arjun S.'), findsNothing); // A+
      expect(find.text('Kevin C.'), findsNothing); // AB+
    });

    testWidgets('Same blood type only keeps just that type', (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O+');
      expect(donorNames(tester), contains('Mei Ling T.')); // O-, safe for O+
      await tester.tap(find.widgetWithText(FilterChip, 'Same blood type only'));
      await tester.pumpAndSettle();
      // Only the O+ donors remain.
      expect(donorNames(tester), ['Jayson W.', 'Hafiz M.']);
      expect(find.text('Mei Ling T.'), findsNothing);
    });

    testWidgets('O- patient only gets O- donors', (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O-');
      expect(donorNames(tester), ['Mei Ling T.', 'Siti A.']);
    });

    testWidgets('rest period: hidden by default, shown with a reason',
        (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O+');
      await tester.tap(find.widgetWithText(FilterChip, 'Can donate now'));
      await tester.pumpAndSettle();
      expect(donorNames(tester), contains('Farah N.'));
      expect(donorNames(tester), contains('Nurul H.'));
      expect(find.text('Rest 12 more days'), findsOneWidget); // whole blood
      expect(find.text('Rest 4 more days'), findsOneWidget); // platelets
      expect(find.text('10 days ago · Platelets'), findsOneWidget);
      // A resting donor can never be alerted.
      expect(find.widgetWithText(OutlinedButton, 'Alert'), findsNWidgets(2));
      expect(donorNames(tester).length, 6); // 4 ready + 2 resting
    });

    testWidgets('distance and name filters', (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O+');
      await tester.tap(find.text('20 km'));
      await tester.pumpAndSettle();
      expect(donorNames(tester), contains('Wei Jie K.'));
      await tester.tap(find.text('5 km'));
      await tester.pumpAndSettle();
      expect(donorNames(tester), ['Jayson W.', 'Mei Ling T.']);

      await tester.enterText(find.byType(TextField), 'mei');
      await tester.pumpAndSettle();
      expect(donorNames(tester), ['Mei Ling T.']);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.textContaining('No one matches'), findsOneWidget);
    });

    testWidgets('Alert goes to the open request for that type',
        (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O+');
      // Jayson and Hafiz already said yes to the O+ request.
      expect(find.text('Responded'), findsNWidgets(2));
      expect(find.widgetWithText(OutlinedButton, 'Alert'), findsNWidgets(2));

      await tester.tap(find.widgetWithText(OutlinedButton, 'Alert').first);
      await tester.pumpAndSettle();
      expect(find.text('Mei Ling T. alerted for the O+ request.'),
          findsOneWidget);
      expect(find.text('Alerted'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Alert'), findsOneWidget);
    });

    testWidgets('no open request for the type: says so', (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'AB+');
      expect(find.text('No open request'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, 'Alert'), findsNothing);
    });

    testWidgets('two open requests for one type: pick which',
        (tester) async {
      final now = DateTime.now();
      HospitalRequest open(String id, int needed) => HospitalRequest(
            id: id,
            hospitalId: 'hkl',
            bloodGroup: 'O+',
            donorsNeeded: needed,
            urgency: Urgency.high,
            postedAt: now.subtract(const Duration(minutes: 5)),
          );
      final h = HospitalProvider(requests: [open('a', 2), open('b', 4)]);
      await openPage(tester, Icons.group_outlined, hospital: h);
      await pickType(tester, 'O+');
      await tester.tap(find.text('Alert for…').first);
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuItem<HospitalRequest>), findsNWidgets(2));
      await tester.tap(find.byType(PopupMenuItem<HospitalRequest>).last);
      await tester.pumpAndSettle();
      expect(h.byId('a')!.alertedDonorIds.length +
              h.byId('b')!.alertedDonorIds.length,
          1);
      expect(tester.takeException(), isNull);
    });
    testWidgets('never shows phone numbers', (tester) async {
      await openPage(tester, Icons.group_outlined);
      await pickType(tester, 'O+');
      expect(find.textContaining('011'), findsNothing);
      expect(find.textContaining('Phone numbers stay hidden'),
          findsOneWidget);
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openPage(tester, Icons.group_outlined, width: 700);
      await pickType(tester, 'O+');
      expect(tester.takeException(), isNull);
    });
  });

  group('Blood Bank page', () {
    testWidgets('shows stock and levels for all 8 types', (tester) async {
      await openPage(tester, Icons.account_balance_outlined);
      final rows = tester.widget<DataTable>(find.byType(DataTable)).rows;
      expect(rows.length, 8);
      expect(find.text('Good'), findsNWidgets(2)); // A+ 24, B+ 18
      expect(find.text('Low'), findsNWidgets(2)); // AB+ 9, O+ 6
      expect(find.text('Critical'), findsNWidgets(4)); // A- B- AB- O-
      expect(find.text('6 of 8 blood types are low or critical.'),
          findsOneWidget);
      expect(find.text('Nothing asked yet.'), findsOneWidget);
    });

    testWidgets('asking for more than the bank has: tells the truth',
        (tester) async {
      await openPage(tester, Icons.account_balance_outlined);
      // O- is the last row: 3 units in stock.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Ask for units').last);
      await tester.pumpAndSettle();
      expect(find.text('Ask for O- units'), findsOneWidget);
      await tester.tap(find.byTooltip('More units'));
      await tester.tap(find.byTooltip('More units'));
      await tester.pumpAndSettle(); // 3 -> 5
      await tester.tap(find.text('Send ask'));
      await tester.pumpAndSettle();
      expect(find.text('Blood bank can send 3 of 5 units of O-.'),
          findsOneWidget);
      expect(find.text('Asked for 5 units'), findsOneWidget);
      expect(find.text('Bank can send 3'), findsOneWidget);
      expect(find.text('Nothing asked yet.'), findsNothing);
    });

    testWidgets('asking for what the bank has: all of it', (tester) async {
      await openPage(tester, Icons.account_balance_outlined);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Ask for units').first);
      await tester.pumpAndSettle(); // A+: 24 units, ask 3
      await tester.tap(find.text('Send ask'));
      await tester.pumpAndSettle();
      expect(find.text('Blood bank can send all 3 units of A+.'),
          findsOneWidget);
      expect(find.text('Bank can send all'), findsOneWidget);
    });

    testWidgets('Cancel asks nothing', (tester) async {
      await openPage(tester, Icons.account_balance_outlined);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Ask for units').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing asked yet.'), findsOneWidget);
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openPage(tester, Icons.account_balance_outlined, width: 700);
      expect(tester.takeException(), isNull);
    });
  });
}
/// Admin Part 1: admin login, role check, side menu.
void adminPart1() {
  Future<void> openWeb(WidgetTester tester, {double width = 1400}) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StaffWebApp());
    await tester.pumpAndSettle();
  }

  Future<void> waitServer(WidgetTester tester) async {
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
  }

  group('Admin website', () {
    testWidgets('Dev Login (Blood Bank Admin) opens the admin pages',
        (tester) async {
      await openWeb(tester);
      await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
      await waitServer(tester);
      expect(find.byType(AdminShell), findsOneWidget);
      expect(find.byType(HospitalShell), findsNothing);
      for (final p in AdminPage.values) {
        expect(find.text(p.label), findsWidgets);
      }
      expect(find.text('Blood Bank Admin'), findsOneWidget); // under the logo
      expect(find.text('Hello, Nurul Aini'), findsOneWidget);
      expect(find.text('Pusat Darah Negara'), findsOneWidget);
    });

    testWidgets('typing the admin email and password works', (tester) async {
      await openWeb(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'admin@gmail.com');
      await tester.enterText(fields.at(1), 'test1234');
      await tester.tap(find.text('Log In'));
      await waitServer(tester);
      expect(find.byType(AdminShell), findsOneWidget);
    });

    testWidgets('the hospital account still gets the hospital pages only',
        (tester) async {
      await openWeb(tester);
      await tester.tap(find.text('Dev Login (Hospital KL)'));
      await waitServer(tester);
      expect(find.byType(HospitalShell), findsOneWidget);
      expect(find.byType(AdminShell), findsNothing);
      expect(find.text('Campaigns'), findsNothing); // an admin-only page
      expect(find.text('Healthcare Provider'), findsOneWidget);
    });

    testWidgets('side menu switches admin pages', (tester) async {
      await openWeb(tester);
      await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
      await waitServer(tester);
      await tester.tap(railIcon(Icons.bar_chart)); // Reports
      await tester.pumpAndSettle();
      expect(find.text('Copy as CSV'), findsOneWidget);
      await tester.tap(railIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Nurul Aini'), findsOneWidget);
      expect(find.text('admin@gmail.com'), findsOneWidget);
      expect(find.text('Pusat Darah Negara'), findsOneWidget);
    });

    testWidgets('Log Out asks first, then shows Login', (tester) async {
      await openWeb(tester);
      await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
      await waitServer(tester);
      await tester.tap(railIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminShell), findsOneWidget); // still in

      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Out').last);
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byType(AdminShell), findsNothing);
      expect(find.byType(WebLoginScreen), findsOneWidget);
    });

    testWidgets('a donor is still turned away', (tester) async {
      await openWeb(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'test@gmail.com');
      await tester.enterText(fields.at(1), 'test1234');
      await tester.tap(find.text('Log In'));
      await waitServer(tester);
      expect(find.byType(AdminShell), findsNothing);
      expect(find.byType(HospitalShell), findsNothing);
      expect(find.textContaining('Donors, please use the Blood Connect phone'),
          findsOneWidget);
    });

    testWidgets('a saved admin session goes straight to the admin pages',
        (tester) async {
      // Log in once, keep the saved login, then start a fresh website.
      final first = AuthProvider(surface: AppSurface.web);
      await tester.runAsync(() =>
          first.login(email: 'admin@gmail.com', password: 'test1234'));
      await openWeb(tester);
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.byType(AdminShell), findsOneWidget);
    });

    testWidgets('narrow window: icons only, no overflow', (tester) async {
      await openWeb(tester, width: 700);
      await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
      await waitServer(tester);
      expect(find.byType(AdminShell), findsOneWidget);
      expect(find.text('Blood Connect'), findsNothing); // compact rail
      expect(tester.takeException(), isNull);
    });
  });
}
/// Admin Part 2: the Donors page, eligibility, disable and enable.
void adminPart2() {
  Future<void> openDonors(WidgetTester tester, {double width = 1400}) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StaffWebApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    await tester.tap(railIcon(Icons.people_outline));
    await tester.pumpAndSettle();
  }

  /// Names in every open section, A to Z.
  List<String> names(WidgetTester tester) => [
        for (final t in tester.widgetList<DataTable>(find.byType(DataTable)))
          for (final r in t.rows) (r.cells.first.child as Text).data!,
      ]..sort();

  /// Opens the closed sections (Outside age range, Disabled) if [name] is
  /// not on screen, then taps it.
  Future<void> openDonor(WidgetTester tester, String name) async {
    tester.view.physicalSize = const Size(1400, 2600);
    await tester.pumpAndSettle();
    final closed = find.textContaining(RegExp(r'^(Outside age range|Disabled) \('));
    for (var i = 0; i < 2 && find.text(name).evaluate().isEmpty; i++) {
      await tester.tap(closed.at(i));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String action) async {
    await tester.tap(find.descendant(
        of: find.byType(ConfirmationDialog), matching: find.text(action)));
    await tester.pumpAndSettle();
  }

  group('Admin Donors page', () {
    testWidgets('lists every donor A to Z with counts per status',
        (tester) async {
      await openDonors(tester);
      tester.view.physicalSize = const Size(1400, 2600); // all headers on screen
      await tester.pumpAndSettle();
      expect(find.text('12 of 12'), findsOneWidget);
      expect(find.text('Eligible (7)'), findsOneWidget);
      expect(find.text('Resting (3)'), findsOneWidget);
      expect(find.text('Outside age range (1)'), findsOneWidget);
      expect(find.text('Disabled (1)'), findsOneWidget);
      // Donors who can give, and those resting, are open: 10 of the 12.
      expect(names(tester).length, 10);
      expect(names(tester), isNot(contains('Hafiz Munir')));

      // The other two sections open with a tap.
      await tester.tap(find.text('Outside age range (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disabled (1)'));
      await tester.pumpAndSettle();
      expect(names(tester), [
        'Arjun Singh', 'Daniel Lim', 'Farah Nasir', 'Grace Yeoh',
        'Hafiz Munir', 'Jayson Wong', 'Kevin Chong', 'Mei Ling Tan',
        'Nurul Huda', 'Priya Raj', 'Siti Aminah', 'Wei Jie Koh',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a section closes with a tap, but keeps its count',
        (tester) async {
      await openDonors(tester);
      await tester.tap(find.text('Resting (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Farah Nasir'), findsNothing);
      expect(find.text('Resting (3)'), findsOneWidget);
      expect(names(tester).length, 7); // only the Eligible section
    });

    testWidgets('looking for someone opens the section they are in',
        (tester) async {
      await openDonors(tester);
      expect(find.text('Hafiz Munir'), findsNothing); // in a closed section
      await tester.enterText(find.byType(TextField), 'hafiz');
      await tester.pumpAndSettle();
      expect(names(tester), ['Hafiz Munir']);
      expect(find.text('Outside age range (1)'), findsOneWidget);
    });

    testWidgets('blood type and name filters work together', (tester) async {
      await openDonors(tester);
      await tester.tap(find.byType(DropdownButton<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('O+').last); // the open menu is on top
      await tester.pumpAndSettle();
      expect(names(tester), [
        'Farah Nasir', 'Hafiz Munir', 'Jayson Wong', 'Nurul Huda',
        'Wei Jie Koh',
      ]);

      await tester.enterText(find.byType(TextField), 'wong');
      await tester.pumpAndSettle();
      expect(names(tester), ['Jayson Wong']);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No donors match.'), findsOneWidget);
    });
  });

  group('Admin donor panel', () {
    testWidgets('shows the record with IC and phone hidden', (tester) async {
      await openDonors(tester);
      await openDonor(tester, 'Jayson Wong');
      expect(find.text('Age'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('••••••-••-1234'), findsOneWidget);
      expect(find.text('011-•••• 5678'), findsOneWidget);
      // The full numbers are never on screen.
      expect(find.textContaining('001231'), findsNothing);
      expect(find.textContaining('12345678'), findsNothing);
      expect(find.text('58 days ago · Whole Blood'), findsWidgets);
    });

    testWidgets('Verify eligibility: a ready donor passes', (tester) async {
      await openDonors(tester);
      await openDonor(tester, 'Jayson Wong');
      expect(find.textContaining('Eligible. The nurse'), findsNothing);
      await tester.tap(find.text('Verify eligibility'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
      expect(find.text('Age is between 18 and 65'), findsOneWidget);
      expect(find.text('25 years old'), findsOneWidget);
      expect(
          find.text('Eligible. The nurse still screens every donor on the day.'),
          findsOneWidget);
    });

    testWidgets('Verify eligibility: too old, and still resting',
        (tester) async {
      await openDonors(tester);
      await openDonor(tester, 'Hafiz Munir');
      await tester.tap(find.text('Verify eligibility'));
      await tester.pumpAndSettle();
      expect(find.text('67 years old'), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.text('Not eligible right now.'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await openDonor(tester, 'Farah Nasir');
      await tester.tap(find.text('Verify eligibility'));
      await tester.pumpAndSettle();
      expect(find.text('Last gave 44 days ago, 12 more days to wait'),
          findsOneWidget);
    });

    testWidgets('Disable asks first; Cancel changes nothing', (tester) async {
      await openDonors(tester);
      await openDonor(tester, 'Kevin Chong');
      await tester.tap(find.text('Disable account'));
      await tester.pumpAndSettle();
      expect(find.text('Disable Kevin Chong?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Disable account'), findsOneWidget);
      expect(find.text('History'), findsNothing);
    });

    testWidgets('Disable, then Enable, with a history of who did it',
        (tester) async {
      await openDonors(tester);
      await openDonor(tester, 'Kevin Chong');
      await tester.tap(find.text('Verify eligibility'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Eligible. The nurse'), findsOneWidget);

      await tester.tap(find.text('Disable account'));
      await tester.pumpAndSettle();
      await confirm(tester, 'Disable account');
      // The old check is wiped, the button flips, history appears.
      expect(find.textContaining('Eligible. The nurse'), findsNothing);
      expect(find.text('Enable account'), findsOneWidget);
      expect(find.text('Account disabled'), findsOneWidget);
      expect(find.textContaining('by Nurul Aini'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Disabled (2)'), findsOneWidget);
      expect(find.text('Eligible (6)'), findsOneWidget);

      await openDonor(tester, 'Kevin Chong');
      await tester.tap(find.text('Enable account'));
      await tester.pumpAndSettle();
      expect(find.text('Disable account'), findsOneWidget);
      expect(find.text('Account enabled'), findsOneWidget);
      expect(find.text('Account disabled'), findsOneWidget); // older entry
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Disabled (1)'), findsOneWidget);
      expect(find.text('Eligible (7)'), findsOneWidget);
    });

    testWidgets('narrow window: no overflow, panel still opens',
        (tester) async {
      await openDonors(tester, width: 700);
      expect(tester.takeException(), isNull);
      await openDonor(tester, 'Jayson Wong');
      await tester.tap(find.text('Verify eligibility'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
/// Admin Part 3: Campaigns and Appointments pages.
void adminPart3() {
  Future<void> openAdmin(WidgetTester tester, IconData icon,
      {double width = 1500}) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Fix the time of day (4 PM, today's date). The pretend appointments sit
    // at 9:30, 11:00 and 14:00 today, and the page only lets the admin record
    // a result once the day has started, so the tests must not depend on the
    // hour they happen to run at.
    final now = DateTime.now();
    await tester.pumpWidget(StaffWebApp(
        admin: AdminProvider(
            clock: () => DateTime(now.year, now.month, now.day, 16))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    await tester.tap(railIcon(icon));
    await tester.pumpAndSettle();
  }

  List<DataRow> rows(WidgetTester tester) =>
      tester.widget<DataTable>(find.byType(DataTable)).rows;

  /// Rows in every table on the page (a page with sections has several).
  int allRows(WidgetTester tester) => tester
      .widgetList<DataTable>(find.byType(DataTable))
      .fold(0, (sum, t) => sum + t.rows.length);

  /// A tall window, so every section header is on screen.
  Future<void> tall(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 2600);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String action) async {
    await tester.tap(find.descendant(
        of: find.byType(ConfirmationDialog), matching: find.text(action)));
    await tester.pumpAndSettle();
  }

  group('Admin Campaigns page', () {
    testWidgets('lists campaigns newest first, with counts per phase',
        (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      await tall(tester);
      await tester.tap(find.text('Ended (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Closed (1)'));
      await tester.pumpAndSettle();
      expect(allRows(tester), 5);
      expect(find.text('5 campaigns'), findsOneWidget);
      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.text('Upcoming (2)'), findsOneWidget);
      expect(find.text('Ended (1)'), findsOneWidget);
      expect(find.text('Closed (1)'), findsOneWidget);
      expect(find.text('Any type'), findsNWidgets(3)); // UTM, Merdeka, Sunway
      expect(tester.takeException(), isNull);
    });

    testWidgets('running and coming campaigns are open, the rest closed',
        (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      await tall(tester);
      await tester.tap(find.text('Ended (1)'));
      await tester.pumpAndSettle();
      expect(find.text('UTM Campus Drive'), findsOneWidget);
      expect(find.text('World Blood Donor Day Drive'), findsOneWidget);
      expect(find.text('Merdeka Drive'), findsOneWidget);
      // Only a running or coming campaign can be closed, not a finished one.
      expect(find.widgetWithText(OutlinedButton, 'Close'), findsNWidgets(3));

      await tester.tap(find.text('Upcoming (2)')); // closes that section
      await tester.pumpAndSettle();
      expect(find.text('UTM Campus Drive'), findsNothing);
      expect(find.text('Upcoming (2)'), findsOneWidget); // count still shown
    });

    testWidgets('Close asks first, then closes and moves the counts',
        (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      // The Active section is first, so its Close button is the first one.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Close').first);
      await tester.pumpAndSettle();
      expect(find.text('Close "World Blood Donor Day Drive"?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Active (1)'), findsOneWidget); // unchanged

      await tester.tap(find.widgetWithText(OutlinedButton, 'Close').first);
      await tester.pumpAndSettle();
      await confirm(tester, 'Close campaign');
      expect(find.text('"World Blood Donor Day Drive" closed.'),
          findsOneWidget);
      expect(find.text('Active (0)'), findsOneWidget);
      expect(find.text('Closed (2)'), findsOneWidget);
    });

    testWidgets('Remove: only on finished campaigns, asks first',
        (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      // Active and upcoming campaigns have no Remove, only Close.
      expect(find.text('Remove'), findsNothing);
      await tall(tester);

      await tester.tap(find.text('Ended (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Remove "Merdeka Drive"?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Ended (1)'), findsOneWidget); // unchanged

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      await confirm(tester, 'Remove campaign');
      expect(find.text('"Merdeka Drive" removed.'), findsOneWidget);
      expect(find.text('Ended (0)'), findsOneWidget);
      expect(find.text('4 campaigns'), findsOneWidget);
    });

    testWidgets('New Campaign: needs a title and a place', (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      await tester.tap(find.text('New Campaign'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('Add a title.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Sunway Drive');
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('Add a place.'), findsOneWidget);
    });

    testWidgets('New Campaign: publishes and shows in the table',
        (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      await tester.tap(find.text('New Campaign'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '  Sunway Drive ');
      await tester.enterText(fields.at(1), 'Sunway University');
      await tester.tap(find.byTooltip('More days')); // 1 -> 2 days
      await tester.tap(find.widgetWithText(FilterChip, 'O+'));
      await tester.tap(find.widgetWithText(FilterChip, 'A+'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ends '), findsOneWidget);
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('"Sunway Drive" published.'), findsOneWidget);
      // Active (1) and Upcoming (3) are open; the finished ones are closed.
      expect(allRows(tester), 4);
      expect(find.text('Sunway Drive'), findsOneWidget); // trimmed
      expect(find.text('6 campaigns'), findsOneWidget);
      expect(find.text('Upcoming (3)'), findsOneWidget);
    });

    testWidgets('New Campaign: Cancel publishes nothing', (tester) async {
      await openAdmin(tester, Icons.campaign_outlined);
      await tester.tap(find.text('New Campaign'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Draft');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(allRows(tester), 3); // the two open sections: 1 + 2
      expect(find.text('5 campaigns'), findsOneWidget);
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openAdmin(tester, Icons.campaign_outlined, width: 700);
      expect(tester.takeException(), isNull);
    });
  });

  group('Admin Appointments page', () {
    testWidgets('lists bookings soonest first, with counts', (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      expect(find.text('8 appointments'), findsOneWidget);
      // One section for each result, each with its count.
      expect(find.text('Confirmed (5)'), findsOneWidget);
      expect(find.text('Completed (1)'), findsOneWidget);
      expect(find.text('No-show (1)'), findsOneWidget);
      expect(find.text('Cancelled (1)'), findsOneWidget);
      // Confirmed is open, the others are closed.
      expect(rows(tester).length, 5);
      expect(find.textContaining('Today, '), findsNWidgets(3));
      expect(find.textContaining('Tomorrow, '), findsOneWidget);
      expect(find.textContaining('Yesterday, '), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the other sections open with a tap, and close again',
        (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      // A tall window, so every section header is on screen.
      tester.view.physicalSize = const Size(1500, 2600);
      await tester.pumpAndSettle();
      for (final header in ['Completed (1)', 'No-show (1)', 'Cancelled (1)']) {
        await tester.tap(find.text(header));
        await tester.pumpAndSettle();
      }
      expect(find.byType(DataTable), findsNWidgets(4));
      expect(find.textContaining('Yesterday, '), findsNWidgets(2));
      // Only a confirmed booking has buttons.
      expect(find.widgetWithText(FilledButton, 'Completed'), findsNWidgets(5));

      await tester.tap(find.text('Confirmed (5)'));
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsNWidgets(3));
      expect(find.widgetWithText(FilledButton, 'Completed'), findsNothing);
    });

    testWidgets('the centre filter changes every section', (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      expect(rows(tester).length, 5);

      await tester.tap(find.byType(DropdownButton<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hospital Kuala Lumpur').last);
      await tester.pumpAndSettle();
      expect(rows(tester).length, 1); // Siti, today 2 PM
      expect(find.text('Siti Aminah'), findsOneWidget);
      expect(find.text('Confirmed (1)'), findsOneWidget);
    });

    testWidgets('an empty section says so', (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      await tester.tap(find.byType(DropdownButton<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hospital Kuala Lumpur').last);
      await tester.pumpAndSettle();
      // Nobody was cancelled at this centre.
      await tester.tap(find.textContaining('Cancelled ('));
      await tester.pumpAndSettle();
      expect(find.text('None here.'), findsWidgets);
    });

    testWidgets('a booking made while resting shows a heads-up',
        (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      final n = DateTime.now();
      final ready = shortDate(DateTime(n.year, n.month, n.day + 12));
      expect(find.byTooltip('Still resting on that day. Ready on $ready.'),
          findsOneWidget);
    });

    testWidgets('Completed records the donation, after asking',
        (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      await tester.tap(find.widgetWithText(FilledButton, 'Completed').first);
      await tester.pumpAndSettle();
      expect(find.text("Record Jayson Wong's donation?"), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(ConfirmationDialog), matching: find.text('Cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Confirmed (5)'), findsOneWidget); // nothing changed

      await tester.tap(find.widgetWithText(FilledButton, 'Completed').first);
      await tester.pumpAndSettle();
      await confirm(tester, 'Record donation');
      expect(
          find.text('Jayson Wong: donation recorded. Rest period started.'),
          findsOneWidget);
      expect(find.text('Confirmed (4)'), findsOneWidget);
      expect(find.text('Completed (2)'), findsOneWidget);

      // The donor's record moved too: now resting, 8 donations.
      await tester.tap(railIcon(Icons.people_outline));
      await tester.pumpAndSettle();
      expect(find.text('Resting (4)'), findsOneWidget); // Jayson joined 3
      await tall(tester); // his row is in the second section, further down
      await tester.tap(find.text('Jayson Wong'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Donation recorded: Whole Blood at'),
          findsOneWidget);
    });

    testWidgets('Check in: a wrong code is refused, the right one goes on',
        (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      final button = find.byIcon(Icons.how_to_reg).first;

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('checkInField')), 'ZZZZZZ');
      await tester.tap(find.widgetWithText(FilledButton, 'Check in'));
      await tester.pumpAndSettle();
      expect(find.textContaining('That code is not right'), findsOneWidget);
      expect(find.text('Confirmed (5)'), findsOneWidget);

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('checkInField')), 'appt 1');
      await tester.tap(find.widgetWithText(FilledButton, 'Check in'));
      await tester.pumpAndSettle();
      expect(find.text("Record Jayson Wong's donation?"), findsOneWidget);
    });

    testWidgets('a later day cannot be completed or no-show, but can be '
        'cancelled', (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      await tester.tap(find.byType(DropdownButton<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pusat Darah Negara').last);
      await tester.pumpAndSettle();
      // Pusat Darah Negara, confirmed: Jayson, Arjun (today), Kevin (tomorrow).
      expect(rows(tester).length, 3);
      final completed = tester.widgetList<FilledButton>(
          find.widgetWithText(FilledButton, 'Completed')).toList();
      expect(completed.map((b) => b.onPressed == null), [false, false, true]);

      await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
      await tester.pumpAndSettle();
      expect(find.text('Cancel this appointment?'), findsOneWidget);
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(rows(tester).length, 3);

      await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
      await tester.pumpAndSettle();
      await confirm(tester, 'Cancel appointment');
      expect(find.text('Appointment cancelled.'), findsOneWidget);
      expect(rows(tester).length, 2);
      await tester.tap(find.text('Cancelled (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Kevin Chong'), findsOneWidget);
    });

    testWidgets('No-show asks first and leaves the donor alone',
        (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      // The table scrolls sideways when a long date makes it wider than the
      // window, so bring the button into view first.
      final noShow = find.widgetWithText(OutlinedButton, 'No-show').first;
      await tester.ensureVisible(noShow);
      await tester.pumpAndSettle();
      await tester.tap(noShow);
      await tester.pumpAndSettle();
      expect(find.text('Mark Jayson Wong as a no-show?'), findsOneWidget);
      await confirm(tester, 'Mark no-show');
      expect(find.text('Jayson Wong marked as a no-show.'), findsOneWidget);
      expect(find.text('No-show (2)'), findsOneWidget);

      await tester.tap(railIcon(Icons.people_outline));
      await tester.pumpAndSettle();
      expect(find.text('Resting (3)'), findsOneWidget); // unchanged
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openAdmin(tester, Icons.event_outlined, width: 700);
      expect(tester.takeException(), isNull);
    });
  });
}
/// Admin Part 4: Requests, Hospitals and Reports pages.
void adminPart4() {
  Future<void> openAdmin(WidgetTester tester, IconData icon,
      {double width = 1500, AdminProvider? admin}) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Fix the time of day (4 PM, today's date). The pretend appointments sit
    // at 9:30, 11:00 and 14:00 today, and the page only lets the admin record
    // a result once the day has started, so the tests must not depend on the
    // hour they happen to run at.
    final now = DateTime.now();
    admin ??= AdminProvider(
        clock: () => DateTime(now.year, now.month, now.day, 16));
    await tester.pumpWidget(StaffWebApp(admin: admin));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    await tester.tap(railIcon(icon));
    await tester.pumpAndSettle();
  }

  List<DataRow> rows(WidgetTester tester) =>
      tester.widget<DataTable>(find.byType(DataTable)).rows;

  /// Rows in every table on the page (a page with sections has several).
  int allRows(WidgetTester tester) => tester
      .widgetList<DataTable>(find.byType(DataTable))
      .fold(0, (sum, t) => sum + t.rows.length);

  /// A tall window, so every section header is on screen.
  Future<void> tall(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 2600);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String action) async {
    await tester.tap(find.descendant(
        of: find.byType(ConfirmationDialog), matching: find.text(action)));
    await tester.pumpAndSettle();
  }

  String badge(WidgetTester tester) =>
      ((tester.widget<Badge>(find.byType(Badge))).label as Text).data!;

  group('Admin Requests page', () {
    testWidgets('lists every request, with counts and a badge',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      await tall(tester);
      // Requests still asking are open. The finished ones open with a tap.
      expect(allRows(tester), 2);
      await tester.tap(find.text('Fulfilled (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Closed (1)'));
      await tester.pumpAndSettle();
      expect(allRows(tester), 4);
      expect(find.text('4 requests'), findsOneWidget);
      expect(find.text('Open (1)'), findsOneWidget);
      expect(find.text('Partly filled (1)'), findsOneWidget);
      expect(find.text('Fulfilled (1)'), findsOneWidget);
      expect(find.text('Closed (1)'), findsOneWidget);
      expect(find.text('Hospital Kuala Lumpur'), findsNWidgets(2));
      expect(find.text('Hospital Selayang'), findsOneWidget);
      expect(find.text('Blood bank (direct)'), findsOneWidget);
      expect(badge(tester), '2'); // open + partly filled
      expect(tester.takeException(), isNull);
    });

    testWidgets('a finished section opens with a tap and closes again',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      await tall(tester);
      expect(find.text('Blood bank (direct)'), findsNothing);
      await tester.tap(find.text('Closed (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Blood bank (direct)'), findsOneWidget);
      await tester.tap(find.text('Closed (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Blood bank (direct)'), findsNothing);
    });

    testWidgets('the panel shows who is answering, read only',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      await tester.tap(find.text('Hospital Selayang'));
      await tester.pumpAndSettle();
      expect(find.text('Donors who answered (1)'), findsOneWidget);
      expect(find.text('Mei Ling Tan · O-'), findsOneWidget);
      expect(find.text('Donated'), findsNWidgets(2)); // the count and the tag
      // The admin watches. The hospital runs the donors.
      expect(find.text('Arrived'), findsNothing);
      expect(find.text('Mark donated'), findsNothing);
    });

    testWidgets('only a request that is still asking can be closed',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      await tall(tester);
      await tester.tap(find.text('Fulfilled (1)'));
      await tester.pumpAndSettle();
      // Both Open and Fulfilled have a Hospital Kuala Lumpur: take the
      // fulfilled one, in the third table.
      await tester.tap(find.descendant(
          of: find.byType(DataTable).at(2),
          matching: find.text('Hospital Kuala Lumpur')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, 'Close request'), findsNothing);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Closed (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blood bank (direct)'));
      await tester.pumpAndSettle();
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Close request'), findsNothing);
    });

    testWidgets('Close asks first, stops donors on the way, updates counts',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      // The Open section is open, and holds the only visible Kuala Lumpur.
      await tester.tap(find.text('Hospital Kuala Lumpur'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Close request'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 donors are on the way'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(ConfirmationDialog), matching: find.text('Cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Cancelled'), findsNothing); // nothing changed

      await tester.tap(find.widgetWithText(OutlinedButton, 'Close request'));
      await tester.pumpAndSettle();
      await confirm(tester, 'Close request');
      expect(find.text('Cancelled'), findsNWidgets(2));
      expect(find.widgetWithText(OutlinedButton, 'Close request'), findsNothing);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Closed (2)'), findsOneWidget);
      expect(find.text('Open (0)'), findsOneWidget);
      expect(badge(tester), '1');
    });

    testWidgets('Publish: asks for source and blood type, then alerts donors',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      await tester.tap(find.text('Publish Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish and Alert Donors'));
      await tester.pumpAndSettle();
      expect(find.text('Pick who the request is from.'), findsOneWidget);

      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('HUKM'), findsNothing); // disabled: not offered
      await tester.tap(find.text('Blood bank (direct)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish and Alert Donors'));
      await tester.pumpAndSettle();
      expect(find.text('Pick the blood type first.'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'AB+'));
      await tester.pumpAndSettle();
      expect(find.text('7 eligible donors can give to AB+. '
          'They get an alert right away.'), findsOneWidget);
      await tester.tap(find.text('Publish and Alert Donors'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Published. 7 donors alerted.'), findsOneWidget);
      // Open now holds 2 and Partly filled 1. The finished ones are closed.
      expect(allRows(tester), 3);
      expect(find.text('5 requests'), findsOneWidget);
      expect(badge(tester), '3');
    });

    testWidgets('Publish says so when no eligible donor can give',
        (tester) async {
      await openAdmin(tester, Icons.emergency_outlined,
          admin: AdminProvider(donors: const []));
      await tester.tap(find.text('Publish Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blood bank (direct)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'O+'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No eligible donor can give to O+'),
          findsOneWidget);
      await tester.tap(find.text('Publish and Alert Donors'));
      await tester.pumpAndSettle();
      expect(find.text('Published. No eligible donors can give to O+ right now.'),
          findsOneWidget);
    });

    testWidgets('Cancel publishes nothing', (tester) async {
      await openAdmin(tester, Icons.emergency_outlined);
      await tester.tap(find.text('Publish Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(allRows(tester), 2);
      expect(find.text('4 requests'), findsOneWidget);
    });

    testWidgets('narrow window: no overflow, panel opens', (tester) async {
      await openAdmin(tester, Icons.emergency_outlined, width: 700);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Hospital Selayang'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Admin Hospitals page', () {
    testWidgets('lists hospitals A to Z with open requests and status',
        (tester) async {
      await openAdmin(tester, Icons.local_hospital_outlined);
      // Active hospitals are open. The disabled one opens with a tap.
      final names = rows(tester)
          .map((r) => (r.cells.first.child as Text).data!)
          .toList();
      expect(names, ['Hospital Kuala Lumpur', 'Hospital Selayang']);
      expect(find.text('2 of 3 active'), findsOneWidget);
      expect(find.text('Active (2)'), findsOneWidget);
      expect(find.text('Disabled (1)'), findsOneWidget);
      expect(find.text('HUKM'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Enable'), findsNothing);

      await tester.tap(find.text('Disabled (1)'));
      await tester.pumpAndSettle();
      expect(find.text('HUKM'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Enable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Disable warns about open requests; Enable needs no asking',
        (tester) async {
      await openAdmin(tester, Icons.local_hospital_outlined);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Disable').first);
      await tester.pumpAndSettle();
      expect(find.text('Disable Hospital Kuala Lumpur?'), findsOneWidget);
      expect(
          find.textContaining('1 open request stays open until you close it'),
          findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(ConfirmationDialog), matching: find.text('Cancel')));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 active'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Disable').first);
      await tester.pumpAndSettle();
      await confirm(tester, 'Disable account');
      expect(find.text('Hospital Kuala Lumpur disabled.'), findsOneWidget);
      expect(find.text('1 of 3 active'), findsOneWidget);

      // It moved to the Disabled section, which is closed.
      await tester.tap(find.text('Disabled (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Enable').first);
      await tester.pumpAndSettle();
      expect(find.text('Hospital Kuala Lumpur enabled.'), findsOneWidget);
      expect(find.text('2 of 3 active'), findsOneWidget);
    });

    testWidgets('Add Hospital says what is wrong, then creates it',
        (tester) async {
      await openAdmin(tester, Icons.local_hospital_outlined);
      await tester.tap(find.text('Add Hospital'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Add the hospital name.'), findsOneWidget);

      await tester.enterText(fields.at(0), 'Sunway Medical');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Email is required'), findsOneWidget);

      await tester.enterText(fields.at(1), 'nope');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);

      await tester.enterText(fields.at(1), 'HOSPITAL@gmail.com');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('That email already has an account.'), findsOneWidget);

      await tester.enterText(fields.at(1), 'sunway@sunmed.com');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Account created for Sunway Medical.'), findsOneWidget);
      expect(rows(tester).length, 3); // the Active section
      expect(find.text('Active (3)'), findsOneWidget);
      expect(find.text('3 of 4 active'), findsOneWidget);
      expect(find.text('sunway@sunmed.com'), findsOneWidget);
    });

    testWidgets('a new hospital can publish; a disabled one cannot',
        (tester) async {
      await openAdmin(tester, Icons.local_hospital_outlined);
      await tester.tap(find.text('Add Hospital'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Sunway Medical');
      await tester.enterText(find.byType(TextField).at(1), 'sunway@sunmed.com');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Disable').first);
      await tester.pumpAndSettle();
      await confirm(tester, 'Disable account'); // Hospital Kuala Lumpur

      await tester.tap(railIcon(Icons.emergency_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('Sunway Medical'), findsOneWidget); // offered
      // HKL is now off, so only its table row mentions it (the fulfilled
      // section is closed, so its other row is not shown).
      expect(find.text('Hospital Kuala Lumpur'), findsNWidgets(1));
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openAdmin(tester, Icons.local_hospital_outlined, width: 700);
      expect(tester.takeException(), isNull);
    });
  });

  group('Admin Reports page', () {
    testWidgets('shows every section and the counted numbers',
        (tester) async {
      await openAdmin(tester, Icons.bar_chart);
      // Two of these words are also in the side menu.
      // (each of the first and the Appointments one is also a chart title)
      expect(find.text('Donors by blood type'), findsNWidgets(2));
      expect(find.text('Emergency requests'), findsOneWidget);
      expect(find.text('Appointments'), findsNWidgets(3));
      expect(find.text('Campaigns'), findsNWidgets(2));
      expect(find.text('Registered donors'), findsOneWidget);
      expect(find.text('People joined'), findsOneWidget);
      expect(find.text('286'), findsOneWidget);
      expect(find.text('50%'), findsNWidgets(2));
      expect(find.byKey(const Key('bloodTypeChart')), findsOneWidget);
      expect(find.byKey(const Key('monthlyChart')), findsOneWidget);
      expect(find.byKey(const Key('appointmentChart')), findsOneWidget);
      expect(find.text('Donations per month'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Copy as CSV puts the report on the clipboard',
        (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      await openAdmin(tester, Icons.bar_chart);
      await tester.tap(find.text('Copy as CSV'));
      await tester.pumpAndSettle();
      expect(copied, isNotNull);
      expect(copied, contains('Section,Item,Value'));
      expect(copied, contains('Donors,Registered donors,12'));
      expect(copied, contains('Campaigns,People joined,286'));
      expect(find.text('Report copied. Paste it into Excel or Google Sheets.'),
          findsOneWidget);
    });

    testWidgets('the numbers follow the data', (tester) async {
      await openAdmin(tester, Icons.event_outlined);
      await tester.tap(find.widgetWithText(FilledButton, 'Completed').first);
      await tester.pumpAndSettle();
      await confirm(tester, 'Record donation');
      await tester.tap(railIcon(Icons.bar_chart));
      await tester.pumpAndSettle();
      // Each report row is its name, then its value.
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .toList();
      String after(String item) => texts[texts.indexOf(item) + 1]!;
      expect(after('Resting'), '4'); // Jayson joined them
      expect(after('Completed'), '2');
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openAdmin(tester, Icons.bar_chart, width: 700);
      expect(tester.takeException(), isNull);
    });
  });
}
/// Admin Part 5: the Dashboard.
void adminPart5() {
  // Today's date, but always 10:00, so "waiting to be marked" (the 9:30
  // booking) does not depend on when the tests run.
  AdminProvider at10() {
    final n = DateTime.now();
    final fixed = DateTime(n.year, n.month, n.day, 10);
    return AdminProvider(clock: () => fixed);
  }

  Future<AdminProvider> openDashboard(WidgetTester tester,
      {double width = 1500, AdminProvider? admin}) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = Size(width, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = admin ?? at10();
    await tester.pumpWidget(StaffWebApp(admin: a));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev Login (Blood Bank Admin)'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 700)));
    await tester.pumpAndSettle();
    return a;
  }

  Finder stat(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(StatCard));
  Finder statValue(String label, String value) =>
      find.descendant(of: stat(label), matching: find.text(value));

  group('Admin Dashboard', () {
    testWidgets('greets the admin and shows the four numbers', (tester) async {
      await openDashboard(tester);
      expect(find.text('Hello, Nurul Aini'), findsOneWidget);
      expect(find.text('Pusat Darah Negara'), findsOneWidget);
      expect(statValue('Registered donors', '12'), findsOneWidget);
      expect(statValue('Eligible to donate now', '7'), findsOneWidget);
      expect(statValue('Open emergency requests', '2'), findsOneWidget);
      expect(statValue('Upcoming appointments', '4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Needs attention lists the jobs, most urgent first',
        (tester) async {
      await openDashboard(tester);
      final lines = [
        'Hospital Kuala Lumpur still needs 5 more O+ donors',
        'Hospital Selayang still needs 1 more B- donor',
        '1 appointment is waiting to be marked Completed or No-show',
        '1 upcoming appointment has a heads-up about the donor',
      ];
      for (final l in lines) {
        expect(find.text(l), findsOneWidget);
      }
      // In order, top to bottom.
      final ys = [for (final l in lines) tester.getTopLeft(find.text(l)).dy];
      expect(ys, [...ys]..sort());
      expect(find.widgetWithText(TextButton, 'View'), findsNWidgets(4));
    });

    testWidgets('a View button opens the page where the job is done',
        (tester) async {
      await openDashboard(tester);
      await tester.tap(find.widgetWithText(TextButton, 'View').first);
      await tester.pumpAndSettle();
      expect(find.text('Emergency Requests'), findsOneWidget);

      await tester.tap(railIcon(Icons.dashboard_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'View').at(2));
      await tester.pumpAndSettle();
      expect(find.text('Confirmed (5)'), findsOneWidget); // Appointments
    });

    testWidgets('a number opens the page behind it', (tester) async {
      await openDashboard(tester);
      await tester.tap(stat('Registered donors'));
      await tester.pumpAndSettle();
      expect(find.text('Search by name'), findsOneWidget); // Donors page
    });

    testWidgets("Today's appointments shows each booking with its status",
        (tester) async {
      await openDashboard(tester);
      expect(find.text("Today's appointments"), findsOneWidget);
      expect(find.text('9:30 AM · Whole Blood · Pusat Darah Negara'),
          findsOneWidget);
      expect(find.text('11:00 AM · Platelets · Pusat Darah Negara'),
          findsOneWidget);
      expect(find.text('2:00 PM · Whole Blood · Hospital Kuala Lumpur'),
          findsOneWidget);
      expect(find.text('Confirmed'), findsNWidgets(3));
      // Tomorrow's and yesterday's bookings are not here.
      expect(find.text('Kevin Chong'), findsNothing);
    });

    testWidgets('Recent activity starts empty', (tester) async {
      await openDashboard(tester);
      expect(find.text('Nothing yet.'), findsOneWidget);
    });

    testWidgets('finishing a job updates the Dashboard', (tester) async {
      await openDashboard(tester);
      await tester.tap(railIcon(Icons.event_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Completed').first);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(ConfirmationDialog),
          matching: find.text('Record donation')));
      await tester.pumpAndSettle();
      await tester.tap(railIcon(Icons.dashboard_outlined));
      await tester.pumpAndSettle();

      expect(
          find.text('1 appointment is waiting to be marked Completed or No-show'),
          findsNothing); // done
      expect(find.widgetWithText(TextButton, 'View'), findsNWidgets(3));
      expect(
          find.text(
              'Jayson Wong: Donation recorded: Whole Blood at Pusat Darah Negara'),
          findsOneWidget);
      expect(find.text('Nothing yet.'), findsNothing);
      expect(find.textContaining('by Nurul Aini'), findsOneWidget);
    });

    testWidgets('Publish Request works from the Dashboard', (tester) async {
      await openDashboard(tester);
      await tester.tap(find.text('Publish Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blood bank (direct)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'AB+'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish and Alert Donors'));
      await tester.pumpAndSettle();

      expect(find.text('Published. 7 donors alerted.'), findsOneWidget);
      expect(statValue('Open emergency requests', '3'), findsOneWidget);
      expect(find.text('Blood bank (direct) still needs 3 more AB+ donors'),
          findsOneWidget);
      expect(
          find.text('Blood bank (direct): '
              'Emergency request published: AB+ from Blood bank (direct)'),
          findsNothing); // request log lines have no donor prefix
      expect(
          find.text('Emergency request published: AB+ from Blood bank (direct)'),
          findsOneWidget);
    });

    testWidgets('all clear when there is nothing to do', (tester) async {
      final n = DateTime.now();
      final quiet = AdminProvider(
        clock: () => DateTime(n.year, n.month, n.day, 10),
        requests: const [],
        appointments: const [],
      );
      await openDashboard(tester, admin: quiet);
      expect(find.text('All clear'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'View'), findsNothing);
      expect(find.text('No appointments today.'), findsOneWidget);
      expect(statValue('Open emergency requests', '0'), findsOneWidget);
    });

    testWidgets('narrow window: no overflow', (tester) async {
      await openDashboard(tester, width: 700);
      expect(tester.takeException(), isNull);
    });
  });
}