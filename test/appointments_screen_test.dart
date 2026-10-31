import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/screens/appointments_screen.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

  testWidgets('appointments tab: next-up card, checklist, past list',
      (tester) async {
    await tester.pumpWidget(app(const AppointmentsScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // No back arrow: the bottom nav is the way out.
    expect(find.byType(BackButton), findsNothing);

    expect(find.text('NEXT DONATION'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);
    expect(find.textContaining('You can change or cancel until'),
        findsOneWidget);

    // Tick every checklist item and the card says you're set.
    expect(find.text('0 of 4 done'), findsOneWidget);
    for (final item in [
      'Drink plenty of water',
      'Eat a good meal before you go',
      'Sleep well the night before',
      'Bring your IC',
    ]) {
      await tester.ensureVisible(find.text(item));
      await tester.tap(find.text(item));
      await tester.pump();
    }
    expect(find.text('4 of 4 done'), findsOneWidget);
    expect(find.text("You're all set! 💪"), findsOneWidget);

    await tester.scrollUntilVisible(find.text('See history'), 200);
    expect(find.text('Done'), findsNWidgets(2));
  });

  testWidgets('appointments tab: friendly empty state', (tester) async {
    await tester.pumpWidget(
        app(const AppointmentsScreen(upcoming: [], past: [])));
    await tester.pump();
    expect(tester.takeException(), isNull);

    expect(find.text('No upcoming appointment'), findsOneWidget);
    expect(find.text('Book Appointment'), findsOneWidget);
    expect(find.text('Get ready'), findsNothing);
    expect(find.text('Your past appointments will show here.'),
        findsOneWidget);
  });

  testWidgets('within 48 hours: changes shown as closed', (tester) async {
    final soon = AppointmentModel(
      id: 'x',
      centreName: 'Hospital Kuala Lumpur',
      centreAddress: 'Jalan Pahang, Kuala Lumpur',
      dateTime: DateTime.now().add(const Duration(hours: 20)),
      donationType: DonationType.plasma,
      status: AppointmentStatus.confirmed,
      bloodGroup: 'O+',
    );
    await tester.pumpWidget(
        app(AppointmentsScreen(upcoming: [soon], past: const [])));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Less than 48 hours to go. Changes are closed.'),
        findsOneWidget);
  });
}
