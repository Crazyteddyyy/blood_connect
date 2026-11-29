import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/core/utils/validators.dart';

void main() {
  group('phone', () {
    test('accepts Malaysian numbers', () {
      expect(Validators.phone('011-12345678'), isNull);
      expect(Validators.phone('012-3456789'), isNull);
      expect(Validators.phone('+60 11-1234 5678'), isNull);
      expect(Validators.phone('03-12345678'), isNull);
    });

    test('refuses numbers that are too long, short or odd', () {
      expect(Validators.phone('11111111111'), isNotNull); // no leading 0
      expect(Validators.phone('0111234567890123'), isNotNull);
      expect(Validators.phone('0111'), isNotNull);
      expect(Validators.phone(''), isNotNull);
    });

    test('typing stops at the maximum length and drops letters', () {
      final field = TextEditingController();
      final formatters = [
        FilteringTextInputFormatter.allow(Validators.phoneAllowed),
        LengthLimitingTextInputFormatter(Validators.phoneMaxLength),
      ];
      var value = const TextEditingValue();
      for (final ch in '01a1-1234567890123456789'.split('')) {
        var next = TextEditingValue(
          text: value.text + ch,
          selection: TextSelection.collapsed(offset: value.text.length + 1),
        );
        for (final f in formatters) {
          next = f.formatEditUpdate(value, next);
        }
        value = next;
      }
      expect(value.text.length, Validators.phoneMaxLength);
      expect(value.text.contains('a'), isFalse);
      field.dispose();
    });
  });

  group('IC', () {
    test('needs exactly 12 digits', () {
      expect(Validators.icNumber('950101101234'), isNull);
      expect(Validators.icNumber('95010110123'), isNotNull);
      expect(Validators.icNumber('9501011012345'), isNotNull);
    });

    test('typing allows only 12 digits', () {
      var value = const TextEditingValue();
      final formatters = [
        FilteringTextInputFormatter.allow(Validators.icAllowed),
        LengthLimitingTextInputFormatter(Validators.icMaxLength),
      ];
      for (final ch in '9501-01x1012345678'.split('')) {
        var next = TextEditingValue(
          text: value.text + ch,
          selection: TextSelection.collapsed(offset: value.text.length + 1),
        );
        for (final f in formatters) {
          next = f.formatEditUpdate(value, next);
        }
        value = next;
      }
      expect(value.text, '950101101234');
    });

    test('first 6 digits must match the birth date', () {
      final dob = DateTime(1995, 1, 1);
      expect(Validators.icMatchesBirthDate('950101101234', dob), isNull);
      expect(Validators.icMatchesBirthDate('950102101234', dob), isNotNull);
      expect(Validators.icMatchesBirthDate('950101101234', null), isNull);
    });
  });
}
