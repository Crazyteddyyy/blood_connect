import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/features/appointments/appointment_model.dart';

void main() {
  final day = DateTime(2026, 11, 14);

  test('atTime joins a day and a clock time', () {
    expect(atTime(day, '9:00 AM'), DateTime(2026, 11, 14, 9));
    expect(atTime(day, '12:00 PM'), DateTime(2026, 11, 14, 12));
    expect(atTime(day, '2:00 PM'), DateTime(2026, 11, 14, 14));
    expect(atTime(day, '12:00 AM'), DateTime(2026, 11, 14, 0));
  });

  test('a later day keeps every slot', () {
    expect(
      bookableTimes(DateTime(2026, 11, 15), DateTime(2026, 11, 14, 16)),
      bookingTimes,
    );
  });

  test('today only keeps the slots still ahead', () {
    expect(bookableTimes(day, DateTime(2026, 11, 14, 10)), [
      '11:00 AM',
      '12:00 PM',
      '2:00 PM',
      '3:00 PM',
      '4:00 PM',
      '5:00 PM',
      '6:00 PM',
      '7:00 PM',
    ]);
    expect(bookableTimes(day, DateTime(2026, 11, 14, 8)), bookingTimes);
  });

  test('late in the day, nothing is left to book today', () {
    expect(bookableTimes(day, DateTime(2026, 11, 14, 15)), [
      '4:00 PM',
      '5:00 PM',
      '6:00 PM',
      '7:00 PM',
    ]);
    expect(bookableTimes(day, DateTime(2026, 11, 14, 19)), isEmpty);
  });
}
