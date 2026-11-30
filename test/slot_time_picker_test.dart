import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/appointment_repository.dart';
import 'package:blood_connect/features/appointments/widgets/slot_time_picker.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  final day = DateTime.now().add(const Duration(days: 10));
  final dayOnly = DateTime(day.year, day.month, day.day);
  late FakeFirebaseFirestore db;
  late FirestoreAppointmentRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreAppointmentRepository(firestore: db);
  });

  Future<void> setCount(String time, int count, {String centre = 'pdn'}) => db
      .collection('appointmentSlots')
      .doc(AppointmentSlots.idFor(centre, atTime(dayOnly, time)))
      .set({'count': count});

  group('the repository', () {
    test('watchSlots reads one centre and one day only', () async {
      await setCount('10:00 AM', 3);
      await setCount('2:00 PM', 5);
      await setCount('10:00 AM', 4, centre: 'klcc');
      await db
          .collection('appointmentSlots')
          .doc(
            AppointmentSlots.idFor(
              'pdn',
              atTime(dayOnly.add(const Duration(days: 1)), '10:00 AM'),
            ),
          )
          .set({'count': 2});
      final counts = await repo.watchSlots('pdn', dayOnly).first;
      expect(counts, {
        atTime(dayOnly, '10:00 AM').millisecondsSinceEpoch: 3,
        atTime(dayOnly, '2:00 PM').millisecondsSinceEpoch: 5,
      });
    });

    test('places left never go below zero', () {
      expect(SlotTimePicker.placesLeft(0), 5);
      expect(SlotTimePicker.placesLeft(3), 2);
      expect(SlotTimePicker.placesLeft(5), 0);
      expect(SlotTimePicker.placesLeft(9), 0);
    });
  });

  group('the picker', () {
    Widget app(
      AppointmentFeed? feed,
      ValueNotifier<String> chosen, {
      ValueChanged<bool>? onDayFull,
    }) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: _wrap(
            feed,
            ValueListenableBuilder<String>(
              valueListenable: chosen,
              builder: (_, value, _) => SlotTimePicker(
                centreId: 'pdn',
                day: dayOnly,
                times: const ['9:00 AM', '10:00 AM', '11:00 AM'],
                value: value,
                decoration: const InputDecoration(),
                onChanged: (v) => chosen.value = v,
                onDayFull: onDayFull,
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> settle(WidgetTester t) async {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await t.pump();
      await t.pump();
    }

    testWidgets('a full time says Full and a nearly full one says 2 left', (
      tester,
    ) async {
      await setCount('10:00 AM', 5);
      await setCount('11:00 AM', 3);
      final chosen = ValueNotifier('9:00 AM');
      await tester.pumpWidget(app(AppointmentFeed(repo), chosen));
      await settle(tester);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('Full'), findsOneWidget);
      expect(find.text('2 left'), findsOneWidget);

      // A full time cannot be picked.
      await tester.tap(find.text('10:00 AM').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(chosen.value, '9:00 AM');
    });

    testWidgets('a time that fills up moves the choice to a free one', (
      tester,
    ) async {
      await setCount('9:00 AM', 5);
      final chosen = ValueNotifier('9:00 AM');
      await tester.pumpWidget(app(AppointmentFeed(repo), chosen));
      await settle(tester);
      await tester.pump();
      expect(chosen.value, '10:00 AM');
    });

    testWidgets('a day with every time full says so', (tester) async {
      for (final t in ['9:00 AM', '10:00 AM', '11:00 AM']) {
        await setCount(t, 5);
      }
      bool? full;
      await tester.pumpWidget(
        app(
          AppointmentFeed(repo),
          ValueNotifier('9:00 AM'),
          onDayFull: (v) => full = v,
        ),
      );
      await settle(tester);
      await tester.pump();
      expect(
        find.text('This day is full. Please pick another day.'),
        findsOneWidget,
      );
      expect(full, isTrue);
    });

    testWidgets('with no live feed every time stays open', (tester) async {
      final chosen = ValueNotifier('9:00 AM');
      await tester.pumpWidget(app(null, chosen));
      await tester.pump();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('Full'), findsNothing);
      expect(find.text('2 left'), findsNothing);
    });
  });
}

Widget _wrap(AppointmentFeed? feed, Widget child) => feed == null
    ? child
    : ChangeNotifierProvider<AppointmentFeed>.value(value: feed, child: child);
