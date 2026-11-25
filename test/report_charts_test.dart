import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/web/admin/report_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 20, 10);

  AdminAppointment appt(
    String id,
    DateTime at, [
    AppointmentOutcome s = AppointmentOutcome.completed,
  ]) => AdminAppointment(
    id: id,
    donorId: 'd',
    centreId: 'pdn',
    dateTime: at,
    type: DonationType.wholeBlood,
    status: s,
  );

  group('chart numbers', () {
    test('donations per month counts only completed, last 6 months', () {
      final a = AdminProvider(
        clock: () => now,
        appointments: [
          appt('1', DateTime(2026, 11, 3)),
          appt('2', DateTime(2026, 11, 9)),
          appt('3', DateTime(2026, 9, 1)),
          appt('4', DateTime(2026, 11, 10), AppointmentOutcome.noShow),
          appt('5', DateTime(2026, 1, 5)), // too old
        ],
      );
      final m = a.donationsByMonth();
      expect(m.length, 6);
      expect(m.keys.first, DateTime(2026, 6));
      expect(m.keys.last, DateTime(2026, 11));
      expect(m[DateTime(2026, 11)], 2);
      expect(m[DateTime(2026, 9)], 1);
      expect(m[DateTime(2026, 10)], 0);
      expect(m.values.fold<int>(0, (s, v) => s + v), 3);
    });

    test('months wrap over the new year', () {
      final a = AdminProvider(
        clock: () => DateTime(2027, 2, 10),
        appointments: const [],
      );
      final keys = a.donationsByMonth().keys.toList();
      expect(keys.first, DateTime(2026, 9));
      expect(keys.last, DateTime(2027, 2));
    });

    test('donors by blood type add up to all donors', () {
      final a = AdminProvider(clock: () => now);
      final byType = a.donorsByBloodType;
      expect(byType.length, 8);
      expect(
        byType.values.fold<int>(0, (s, v) => s + v),
        a
            .buildReport()
            .rows
            .firstWhere((r) => r.item == 'Registered donors')
            .value
            .let(int.parse),
      );
    });
  });

  group('chart widgets', () {
    testWidgets('bar chart shows each number and label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BarChart(
              items: [
                ChartItem('A+', 5, Colors.red),
                ChartItem('B+', 0, Colors.red),
              ],
            ),
          ),
        ),
      );
      expect(find.text('5'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('A+'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('donut shows the total and a legend, also when empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DonutChart(
              items: [
                ChartItem('Done', 3, Colors.green),
                ChartItem('Missed', 1, Colors.orange),
              ],
            ),
          ),
        ),
      );
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DonutChart(items: [ChartItem('Done', 0, Colors.green)]),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
