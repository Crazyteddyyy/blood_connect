import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10);
  AdminProvider make({
    List<HospitalRequest>? requests,
    List<HospitalAccount>? hospitals,
    List<DonorRecord>? donors,
    List<AdminAppointment>? appointments,
  }) =>
      AdminProvider(
        clock: () => now,
        requests: requests,
        hospitals: hospitals,
        donors: donors,
        appointments: appointments,
      );

  group('requests list', () {
    test('mock counts', () {
      final a = make();
      expect(a.totalRequests, 4);
      expect(a.countRequests(RequestStatus.open), 1);
      expect(a.countRequests(RequestStatus.partlyFilled), 1);
      expect(a.countRequests(RequestStatus.fulfilled), 1);
      expect(a.countRequests(RequestStatus.closed), 1);
      expect(a.activeRequestCount, 2);
    });

    test('newest first, with status and source filters', () {
      final a = make();
      expect(a.requests().map((r) => r.id),
          ['req-001', 'req-002', 'req-003', 'req-004']);
      expect(a.requests(status: RequestStatus.closed).map((r) => r.id),
          ['req-004']);
      expect(a.requests(sourceId: 'hkl').map((r) => r.id),
          ['req-001', 'req-003']);
    });

    test('names the source', () {
      final a = make();
      expect(a.sourceName('hkl'), 'Hospital Kuala Lumpur');
      expect(a.sourceName('pdn'), 'Blood bank (direct)');
      expect(a.sourceName('mystery'), 'mystery');
    });

    test('how many eligible donors a request would reach', () {
      final a = make();
      // Only donors who are eligible NOW and can safely give.
      expect(a.reachCount('O+'), 4); // Jayson, Mei Ling, Siti, Wei Jie
      expect(a.reachCount('O-'), 2); // Mei Ling, Siti
      expect(a.reachCount('A+'), 5); // + Arjun (Priya is resting)
      expect(a.reachCount('B-'), 2); // Grace is disabled
      expect(a.reachCount('AB+'), 7); // every eligible donor
    });
  });

  group('publish a request', () {
    String? check({
      String? source = 'pdn',
      String? type = 'O+',
      int needed = 3,
      String note = '',
    }) =>
        make().validateRequest(
            sourceId: source,
            bloodGroup: type,
            donorsNeeded: needed,
            note: note);

    test('a good request has no problem', () {
      expect(check(), isNull);
      expect(check(source: 'hkl'), isNull);
    });

    test('says what is wrong, in words', () {
      expect(check(source: null), 'Pick who the request is from.');
      expect(check(source: 'hukm'), 'That hospital account is not active.');
      expect(check(source: 'nope'), 'That hospital account is not active.');
      expect(check(type: null), 'Pick the blood type first.');
      expect(check(type: 'Z'), 'Pick the blood type first.');
      expect(check(needed: 0), 'Donors needed must be 1 to 20.');
      expect(check(needed: 21), 'Donors needed must be 1 to 20.');
      expect(check(note: 'x' * 301), contains('note is too long'));
    });

    test('publishing cleans the input, alerts donors, and is logged', () {
      final a = make();
      final r = a.publishRequest(
        sourceId: 'pdn',
        bloodGroup: ' ab+ ',
        donorsNeeded: 4,
        urgency: Urgency.critical,
        note: '  Needed today  ',
        by: 'Nurul Aini',
      );
      expect(r.bloodGroup, 'AB+');
      expect(r.note, 'Needed today');
      expect(r.status, RequestStatus.open);
      expect(r.alertedDonorIds.length, 7);
      expect(a.requests().first.id, r.id);
      expect(a.totalRequests, 5);
      expect(a.recentActivity.first.message,
          'Emergency request published: AB+ from Blood bank (direct)');
      expect(a.recentActivity.first.by, 'Nurul Aini');
    });

    test('a bad request is refused and changes nothing', () {
      final a = make();
      expect(
          () => a.publishRequest(
              sourceId: 'hukm', // disabled hospital
              bloodGroup: 'O+',
              donorsNeeded: 1,
              urgency: Urgency.high,
              by: 'x'),
          throwsArgumentError);
      expect(a.totalRequests, 4);
      expect(a.recentActivity, isEmpty);
    });
  });

  group('close a request', () {
    test('closing stops donors on the way and keeps donated ones', () {
      final a = make();
      a.closeRequest('req-001', by: 'Nurul Aini');
      final r = a.requestById('req-001')!;
      expect(r.status, RequestStatus.closed);
      expect(r.responses.every((x) => x.status == ResponseStatus.cancelled),
          isTrue);
      expect(a.activeRequestCount, 1);
      expect(a.recentActivity.first.message,
          'Emergency request closed: O+ from Hospital Kuala Lumpur');

      // A partly filled one: the donor who already gave stays "donated".
      a.closeRequest('req-002', by: 'Nurul Aini');
      expect(a.requestById('req-002')!.responses.single.status,
          ResponseStatus.donated);
    });

    test('cannot close twice, a fulfilled one, or an unknown one', () {
      final a = make();
      a.closeRequest('req-001', by: 'x');
      expect(() => a.closeRequest('req-001', by: 'x'), throwsStateError);
      expect(() => a.closeRequest('req-003', by: 'x'), throwsStateError);
      expect(() => a.closeRequest('req-004', by: 'x'), throwsStateError);
      expect(() => a.closeRequest('nope', by: 'x'), throwsArgumentError);
    });
  });

  group('hospital accounts', () {
    test('A to Z, with counts', () {
      final a = make();
      expect(a.hospitals.map((h) => h.name),
          ['Hospital Kuala Lumpur', 'Hospital Selayang', 'HUKM']);
      expect(a.activeHospitalCount, 2);
    });

    test('says what is wrong with a new account', () {
      final a = make();
      String? check(String name, String email) =>
          a.validateHospital(name: name, email: email);
      expect(check('  ', 'x@y.com'), 'Add the hospital name.');
      expect(check('x' * 81, 'x@y.com'), contains('name is too long'));
      expect(check('Sunway Medical', ''), 'Email is required');
      expect(check('Sunway Medical', 'nope'), 'Enter a valid email address');
      expect(check('Sunway Medical', 'HOSPITAL@gmail.com'),
          'That email already has an account.');
      expect(check('hospital selayang', 'new@y.com'),
          'A hospital with that name already has an account.');
      expect(check('Sunway Medical', 'sunway@sunmed.com'), isNull);
    });

    test('creating one cleans the email and writes it to the log', () {
      final a = make();
      final h = a.createHospital(
          name: '  Sunway Medical ',
          email: ' Sunway@SunMed.com ',
          by: 'Nurul Aini');
      expect(h.name, 'Sunway Medical');
      expect(h.email, 'sunway@sunmed.com');
      expect(h.isActive, isTrue);
      expect(h.staffCount, 1);
      expect(a.hospitals.length, 4);
      expect(a.recentActivity.first.message,
          'Hospital account created: Sunway Medical');
      // The same email in other capitals is now taken.
      expect(
          () => a.createHospital(
              name: 'Other', email: 'SUNWAY@sunmed.com', by: 'x'),
          throwsArgumentError);
    });

    test('disable and enable; repeating changes and logs nothing', () {
      final a = make();
      a.setHospitalActive('hkl', false, by: 'Nurul Aini');
      expect(a.hospitalById('hkl')!.isActive, isFalse);
      expect(a.activeHospitalCount, 1);
      expect(a.recentActivity.first.message,
          'Hospital disabled: Hospital Kuala Lumpur');
      var calls = 0;
      a.addListener(() => calls++);
      a.setHospitalActive('hkl', false, by: 'x'); // already off
      expect(calls, 0);
      expect(a.recentActivity.length, 1);
      a.setHospitalActive('hkl', true, by: 'x');
      expect(a.hospitalById('hkl')!.isActive, isTrue);
      expect(() => a.setHospitalActive('nope', true, by: 'x'),
          throwsArgumentError);
    });

    test('a disabled hospital cannot publish, and its requests stay open',
        () {
      final a = make();
      expect(a.openRequestsOf('hkl'), 1);
      expect(a.openRequestsOf('selayang'), 1);
      expect(a.openRequestsOf('hukm'), 0);
      a.setHospitalActive('hkl', false, by: 'x');
      expect(a.openRequestsOf('hkl'), 1); // not closed behind anyone's back
      expect(
          a.validateRequest(
              sourceId: 'hkl', bloodGroup: 'O+', donorsNeeded: 1),
          'That hospital account is not active.');
    });
  });

  group('report', () {
    String value(AdminReport r, String section, String item) => r
        .inSection(section)
        .firstWhere((x) => x.item == item)
        .value;

    test('has the sections in order', () {
      expect(make().buildReport().sections, [
        'Donors',
        'Donors by blood type',
        'Emergency requests',
        'Appointments',
        'Campaigns',
      ]);
    });

    test('counts every number from the data', () {
      final r = make().buildReport();
      expect(value(r, 'Donors', 'Registered donors'), '12');
      expect(value(r, 'Donors', 'Eligible'), '7');
      expect(value(r, 'Donors', 'Resting'), '3');
      expect(value(r, 'Donors', 'Outside age range'), '1');
      expect(value(r, 'Donors', 'Disabled'), '1');
      expect(value(r, 'Emergency requests', 'Total requests'), '4');
      expect(value(r, 'Emergency requests', 'Fulfilled'), '1');
      expect(value(r, 'Emergency requests', 'Fulfilled, of those finished'),
          '50%');
      expect(value(r, 'Appointments', 'Total appointments'), '8');
      expect(value(r, 'Appointments', 'No-show'), '1');
      expect(value(r, 'Appointments', 'No-show rate, of those that took place'),
          '50%');
      expect(value(r, 'Campaigns', 'Total campaigns'), '5');
      expect(value(r, 'Campaigns', 'People joined'), '286');
    });

    test('blood types add up to the donors, and shares add up to 1', () {
      final r = make().buildReport();
      final rows = r.inSection('Donors by blood type');
      expect(rows.length, 8);
      expect(value(r, 'Donors by blood type', 'O+'), '5');
      expect(value(r, 'Donors by blood type', 'AB-'), '0');
      expect(rows.fold<int>(0, (s, x) => s + int.parse(x.value)), 12);
      expect(rows.fold<double>(0, (s, x) => s + x.share!), closeTo(1, 1e-9));
    });

    test('no data: percentages say n/a and nothing divides by zero', () {
      final r = make(
        donors: [],
        requests: [],
        appointments: [],
        hospitals: [],
      ).buildReport();
      expect(value(r, 'Emergency requests', 'Fulfilled, of those finished'),
          'n/a');
      expect(value(r, 'Appointments', 'No-show rate, of those that took place'),
          'n/a');
      expect(
          r.inSection('Donors by blood type').every((x) => x.share == 0), isTrue);
    });

    test('the report follows the data', () {
      final a = make();
      a.completeAppointment('appt-1', by: 'x');
      a.closeRequest('req-001', by: 'x');
      final r = a.buildReport();
      expect(value(r, 'Appointments', 'Completed'), '2');
      expect(value(r, 'Donors', 'Resting'), '4'); // Jayson joined them
      expect(value(r, 'Emergency requests', 'Closed'), '2');
    });

    test('CSV: header, one line per row, and safe quoting', () {
      final csv = make().buildReport().toCsv().trimRight().split('\n');
      expect(csv[0], 'Blood Connect report,2026-11-02');
      expect(csv[1], 'Section,Item,Value');
      expect(csv.length, 2 + make().buildReport().rows.length);
      expect(csv, contains('Donors,Registered donors,12'));

      final tricky = AdminReport(now, const [
        ReportRow('S', 'a,b', 'say "hi"'),
        ReportRow('S', 'two\nlines', '1'),
      ]).toCsv();
      expect(tricky, contains('S,"a,b","say ""hi"""'));
      expect(tricky, contains('S,"two\nlines",1'));
    });
  });
}