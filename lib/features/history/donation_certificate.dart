import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../appointments/appointment_model.dart';
import 'donation_record_model.dart';

/// Hands a finished PDF to the person: a download in the browser, the share
/// sheet on a phone.
typedef CertificateSaver = Future<void> Function(Uint8List bytes, String name);

Future<void> shareCertificate(Uint8List bytes, String name) =>
    Printing.sharePdf(bytes: bytes, filename: name);

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "3 September 2026"
String certificateDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year}';

/// The number printed on a certificate, like `BC-20260903-0007`. It comes
/// from the donation, so the same donation always has the same number.
String certificateNumber(DonationRecord r) {
  final d = r.dateTime;
  final date =
      '${d.year}${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';
  final clean = r.id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
  final tail = clean.length <= 4 ? clean : clean.substring(clean.length - 4);
  return 'BC-$date-$tail';
}

/// The file name offered for saving.
String certificateFileName(DonationRecord r) {
  final d = r.dateTime;
  return 'Blood-Connect-Certificate-${d.year}-'
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.pdf';
}

/// The Inter font the app uses, for the PDF. Null if it cannot be loaded (the
/// PDF then uses the plain built-in font).
Future<({pw.Font regular, pw.Font bold})?> loadCertificateFonts() async {
  try {
    final regular = await rootBundle.load(
      'assets/fonts/Inter_18pt-Regular.ttf',
    );
    final bold = await rootBundle.load('assets/fonts/Inter_18pt-Bold.ttf');
    return (regular: pw.Font.ttf(regular), bold: pw.Font.ttf(bold));
  } catch (_) {
    return null;
  }
}

/// Makes the certificate for one donation, on one landscape A4 page.
///
/// [issuedOn] is the day it was printed. [compress] is only turned off by
/// tests, so they can read the words in it.
Future<Uint8List> buildDonationCertificate({
  required String donorName,
  required DonationRecord record,
  DateTime? issuedOn,
  pw.Font? regular,
  pw.Font? bold,
  bool compress = true,
}) async {
  const red = PdfColor.fromInt(0xFFC62828);
  const dark = PdfColor.fromInt(0xFF212121);
  const grey = PdfColor.fromInt(0xFF616161);

  // The plain PDF font cannot draw the real minus sign some blood types use.
  final blood = record.bloodGroup.replaceAll('\u2212', '-');
  final given = record.donationType.label.toLowerCase();
  final name = donorName.trim().isEmpty ? 'Our Donor' : donorName.trim();

  final doc = pw.Document(
    title: 'Blood Donation Certificate',
    author: 'Blood Connect',
    compress: compress,
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(26),
      theme: regular == null
          ? null
          : pw.ThemeData.withFont(
              base: regular,
              bold: bold ?? regular,
              italic: regular,
              boldItalic: bold ?? regular,
            ),
      build: (context) => pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: red, width: 3),
        ),
        padding: const pw.EdgeInsets.all(6),
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: red, width: 0.8),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 22),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                children: [
                  pw.CustomPaint(
                    size: const PdfPoint(34, 48),
                    painter: (canvas, size) {
                      canvas
                        ..setFillColor(red)
                        ..moveTo(17, 48)
                        ..curveTo(22, 38, 34, 27, 34, 15)
                        ..curveTo(34, 5, 26, 0, 17, 0)
                        ..curveTo(8, 0, 0, 5, 0, 15)
                        ..curveTo(0, 27, 12, 38, 17, 48)
                        ..closePath()
                        ..fillPath();
                    },
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'BLOOD CONNECT',
                    style: pw.TextStyle(
                      color: red,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 3,
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Certificate of Appreciation',
                    style: pw.TextStyle(
                      color: dark,
                      fontSize: 34,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text(
                    'This certificate is proudly presented to',
                    style: const pw.TextStyle(color: grey, fontSize: 13),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    name,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      color: red,
                      fontSize: 32,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Container(
                    width: 300,
                    height: 1,
                    color: grey,
                    margin: const pw.EdgeInsets.only(top: 4, bottom: 10),
                  ),
                  pw.Text(
                    'for generously donating $given on '
                    '${certificateDate(record.dateTime)}',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(color: dark, fontSize: 14),
                  ),
                  pw.Text(
                    'at ${record.centreName}.',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(color: dark, fontSize: 14),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Your gift can help save up to 3 lives. Thank you.',
                    style: pw.TextStyle(
                      color: grey,
                      fontSize: 12,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                children: [
                  _fact('DONATION', record.donationType.label, dark, grey),
                  _fact('BLOOD TYPE', blood, dark, grey),
                  _fact('AMOUNT', '${record.volumeMl} mL', dark, grey),
                  _fact(
                    'CERTIFICATE NO.',
                    certificateNumber(record),
                    dark,
                    grey,
                  ),
                  _fact(
                    'ISSUED',
                    certificateDate(issuedOn ?? DateTime.now()),
                    dark,
                    grey,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return doc.save();
}

pw.Widget _fact(String label, String value, PdfColor dark, PdfColor grey) =>
    pw.Column(
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(color: grey, fontSize: 8, letterSpacing: 1),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            color: dark,
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
