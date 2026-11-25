import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('check-in code', () {
    test('is the last 6 letters or digits of the id, in capitals', () {
      expect(checkInCode('abc123XYZ789'), '3XYZ789'.substring(1));
      expect(checkInCode('appt-1'), 'APPT1');
    });

    test('matches ignoring case and spaces', () {
      expect(checkInCodeMatches('appt-1', ' appt 1 '), isTrue);
      expect(checkInCodeMatches('appt-1', 'APPT2'), isFalse);
      expect(checkInCodeMatches('appt-1', ''), isFalse);
    });
  });
}
