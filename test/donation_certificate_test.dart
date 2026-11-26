import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/history/donation_certificate.dart';
import 'package:blood_connect/features/history/donation_record_model.dart';
import 'package:blood_connect/features/history/screens/history_screen.dart';

DonationRecord _record({
  String id = 'don-007',
  String blood = 'O+',
  DonationType type = DonationType.wholeBlood,
}) => DonationRecord(
  id: id,
  centreName: 'Hospital Kuala Lumpur',
  centreAddress: 'Jalan Pahang',
  dateTime: DateTime(2026, 9, 3, 14),
  donationType: type,
  volumeMl: 450,
  bloodGroup: blood,
);

/// An uncompressed PDF as text, for checking. The PDF writes every word on
/// its own, like `[(Ali)]TJ`.
String _text(Uint8List bytes) => latin1.decode(bytes);

/// True when every word of [phrase] is in the PDF text.
bool _has(String pdf, String phrase) =>
    phrase.split(' ').every((w) => pdf.contains('($w)'));

final _page = RegExp(r'/Type\s*/Page\b');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the little helpers', () {
    test('certificate number comes from the date and the donation', () {
      expect(certificateNumber(_record()), 'BC-20260903-N007');
      expect(certificateNumber(_record(id: 'x')), 'BC-20260903-X');
      expect(certificateNumber(_record(id: 'AbC123-xYz9')), 'BC-20260903-XYZ9');
    });

    test('the same donation always has the same number', () {
      expect(certificateNumber(_record()), certificateNumber(_record()));
    });

    test('file name has the date', () {
      expect(
        certificateFileName(_record()),
        'Blood-Connect-Certificate-2026-09-03.pdf',
      );
    });

    test('dates are written out', () {
      expect(certificateDate(DateTime(2026, 9, 3)), '3 September 2026');
      expect(certificateDate(DateTime(2027, 1, 21)), '21 January 2027');
    });
  });

  group('the PDF', () {
    Future<Uint8List> make({
      String name = 'Ali Wong',
      DonationRecord? record,
    }) => buildDonationCertificate(
      donorName: name,
      record: record ?? _record(),
      issuedOn: DateTime(2026, 11, 26),
      compress: false,
    );

    test('is a real PDF', () async {
      final bytes = await make();
      expect(_text(bytes).startsWith('%PDF-'), isTrue);
      expect(bytes.length, greaterThan(1000));
    });

    test('has one landscape page', () async {
      final text = _text(await make());
      expect(_page.allMatches(text).length, 1);
      // A4 landscape: wider than tall.
      final box = RegExp(r'/MediaBox\s*\[0 0 ([\d.]+) ([\d.]+)\]')
          .firstMatch(text)!;
      expect(double.parse(box[1]!), greaterThan(double.parse(box[2]!)));
    });

    test('names the donor, the place, the day and the facts', () async {
      final text = _text(await make());
      expect(_has(text, 'Ali Wong'), isTrue);
      expect(_has(text, 'Certificate of Appreciation'), isTrue);
      expect(_has(text, 'Hospital Kuala Lumpur.'), isTrue);
      expect(_has(text, '3 September 2026'), isTrue);
      expect(_has(text, '450 mL'), isTrue);
      expect(_has(text, 'BC-20260903-N007'), isTrue);
      expect(_has(text, '26 November 2026'), isTrue); // the day it was issued
      expect(_has(text, 'whole blood'), isTrue);
    });

    test('says platelets or plasma when that was given', () async {
      final text = _text(
        await make(record: _record(type: DonationType.platelets)),
      );
      expect(_has(text, 'donating platelets'), isTrue);
      expect(_has(text, 'whole blood'), isFalse);
    });

    test('the real minus sign in a blood type does not break it', () async {
      final text = _text(await make(record: _record(blood: 'O\u2212')));
      expect(_has(text, 'O-'), isTrue);
      expect(text.contains('\u2212'), isFalse);
    });

    test('an empty name still gives a certificate', () async {
      expect(_has(_text(await make(name: '  ')), 'Our Donor'), isTrue);
    });

    test('a very long name still fits on one page', () async {
      final bytes = await make(name: 'Muhammad ' * 14);
      expect(_page.allMatches(_text(bytes)).length, 1);
    });

    test('works with the app font too', () async {
      final fonts = await loadCertificateFonts();
      expect(fonts, isNotNull);
      final bytes = await buildDonationCertificate(
        donorName: 'Ali Wong',
        record: _record(),
        regular: fonts!.regular,
        bold: fonts.bold,
      );
      expect(_text(bytes).startsWith('%PDF-'), isTrue);
    });
  });

  group('the History screen', () {
    Future<List<(Uint8List, String)>> pump(
      WidgetTester tester, {
      bool failing = false,
    }) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      final auth = AuthProvider();
      await auth.loginWithMockUser();
      final saved = <(Uint8List, String)>[];
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.light,
            home: HistoryScreen(
              saver: (bytes, name) async {
                if (failing) throw Exception('no share');
                saved.add((bytes, name));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return saved;
    }

    testWidgets('every donation has a certificate button', (tester) async {
      await pump(tester);
      expect(
        find.byTooltip('Certificate (PDF)'),
        findsNWidgets(DonationRecord.mock.length),
      );
    });

    testWidgets('tapping it makes the PDF and hands it over', (tester) async {
      final saved = await pump(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Certificate (PDF)').first);
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pump();
      expect(saved, hasLength(1));
      expect(latin1.decode(saved.single.$1.sublist(0, 5)), '%PDF-');
      expect(saved.single.$2, 'Blood-Connect-Certificate-2026-09-03.pdf');
    });

    testWidgets('if saving fails the donor is told', (tester) async {
      await pump(tester, failing: true);
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Certificate (PDF)').first);
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pump();
      expect(
        find.textContaining('Could not make the certificate'),
        findsOneWidget,
      );
    });
  });
}
