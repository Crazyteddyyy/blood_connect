import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10);

  DonorRecord donor({
    String id = 'x',
    String name = 'Test Donor',
    String type = 'O+',
    DateTime? dob,
    int? daysAgo,
    DonationType kind = DonationType.wholeBlood,
    bool active = true,
    String ic = '001231101234',
    String phone = '011-12345678',
  }) =>
      DonorRecord(
        id: id,
        name: name,
        email: 'x@example.com',
        bloodGroup: type,
        dateOfBirth: dob ?? DateTime(2000, 1, 1),
        icNumber: ic,
        phone: phone,
        lastDonation:
            daysAgo == null ? null : now.subtract(Duration(days: daysAgo)),
        lastDonationType: kind,
        isActive: active,
      );

  AdminProvider adminOf(List<DonorRecord> donors) =>
      AdminProvider(clock: () => now, donors: donors);

  group('age rule (18 to 65)', () {
    // Born on [years] years ago, today's date.
    DateTime born(int years, {int dayOffset = 0}) =>
        DateTime(now.year - years, now.month, now.day + dayOffset);

    test('17 is out, 18 is in, 65 is in, 66 is out', () {
      final a = adminOf([
        donor(id: '17', dob: born(17)),
        donor(id: '18', dob: born(18)),
        donor(id: '65', dob: born(65)),
        donor(id: '66', dob: born(66)),
      ]);
      DonorStatus s(String id) => a.statusOf(a.donorById(id)!);
      expect(s('17'), DonorStatus.ageOut);
      expect(s('18'), DonorStatus.eligible);
      expect(s('65'), DonorStatus.eligible);
      expect(s('66'), DonorStatus.ageOut);
    });

    test('the day before the 18th birthday is still 17', () {
      final a = adminOf([donor(id: 'k', dob: born(18, dayOffset: 1))]);
      expect(a.ageOf(a.donorById('k')!), 17);
      expect(a.statusOf(a.donorById('k')!), DonorStatus.ageOut);
    });
  });

  group('rest period', () {
    test('whole blood: 55 days is resting, 56 is ready', () {
      final a = adminOf([donor(id: 'a', daysAgo: 55), donor(id: 'b', daysAgo: 56)]);
      expect(a.restDaysLeft(a.donorById('a')!), 1);
      expect(a.statusOf(a.donorById('a')!), DonorStatus.resting);
      expect(a.restDaysLeft(a.donorById('b')!), 0);
      expect(a.statusOf(a.donorById('b')!), DonorStatus.eligible);
    });

    test('platelets rest 14 days, plasma 28', () {
      final a = adminOf([
        donor(id: 'p', daysAgo: 13, kind: DonationType.platelets),
        donor(id: 'q', daysAgo: 14, kind: DonationType.platelets),
        donor(id: 'r', daysAgo: 27, kind: DonationType.plasma),
        donor(id: 's', daysAgo: 28, kind: DonationType.plasma),
      ]);
      DonorStatus s(String id) => a.statusOf(a.donorById(id)!);
      expect(s('p'), DonorStatus.resting);
      expect(s('q'), DonorStatus.eligible);
      expect(s('r'), DonorStatus.resting);
      expect(s('s'), DonorStatus.eligible);
    });

    test('someone who never donated is ready', () {
      final a = adminOf([donor(id: 'n')]);
      expect(a.restDaysLeft(a.donorById('n')!), 0);
      expect(a.daysSinceLastDonation(a.donorById('n')!), isNull);
      expect(a.statusOf(a.donorById('n')!), DonorStatus.eligible);
    });
  });

  group('status order', () {
    test('disabled beats age and rest', () {
      final a = adminOf([
        donor(
            id: 'd',
            active: false,
            dob: DateTime(1950, 1, 1),
            daysAgo: 1),
      ]);
      expect(a.statusOf(a.donorById('d')!), DonorStatus.disabled);
    });

    test('age beats rest', () {
      final a = adminOf([donor(id: 'o', dob: DateTime(1950, 1, 1), daysAgo: 1)]);
      expect(a.statusOf(a.donorById('o')!), DonorStatus.ageOut);
    });
  });

  group('verify eligibility', () {
    test('all three checks pass for a ready donor', () {
      final a = adminOf([donor(id: 'ok', daysAgo: 100)]);
      final r = a.verifyEligibility('ok');
      expect(r.isEligible, isTrue);
      expect(r.items.length, 3);
      expect(r.items.every((i) => i.passed), isTrue);
    });

    test('says exactly what failed and why', () {
      final a = adminOf([
        donor(id: 'rest', daysAgo: 50),
        donor(id: 'old', dob: DateTime(1950, 1, 1)),
        donor(id: 'off', active: false),
      ]);
      final rest = a.verifyEligibility('rest');
      expect(rest.isEligible, isFalse);
      expect(rest.items[1].passed, isFalse);
      expect(rest.items[1].detail, 'Last gave 50 days ago, 6 more days to wait');

      final old = a.verifyEligibility('old');
      expect(old.items[0].passed, isFalse);
      expect(old.items[0].detail, '76 years old');

      final off = a.verifyEligibility('off');
      expect(off.items[2].passed, isFalse);
      expect(off.items[2].detail, 'Disabled by an admin');
    });

    test('unknown donor is an error, not a silent pass', () {
      expect(() => adminOf([]).verifyEligibility('nope'), throwsArgumentError);
    });
  });

  group('masking', () {
    test('IC shows only the last 4 digits', () {
      expect(donor(ic: '001231101234').maskedIc, '••••••-••-1234');
      expect(donor(ic: '001231-10-1234').maskedIc, '••••••-••-1234');
      expect(donor(ic: '001231101234').maskedIc, isNot(contains('0012')));
      expect(donor(ic: '12').maskedIc, '••••••-••-••••'); // too short
    });

    test('phone shows the prefix and last 4 digits', () {
      expect(donor(phone: '011-12345678').maskedPhone, '011-•••• 5678');
      expect(donor(phone: '+60 11-1234 5678').maskedPhone, '601-•••• 5678');
      expect(donor(phone: '12').maskedPhone, '•••-•••• ••••');
      expect(donor(phone: '011-12345678').maskedPhone, isNot(contains('1234')));
    });
  });

  group('list and filters', () {
    final all = [
      donor(id: '1', name: 'Zara', type: 'A+', daysAgo: 100),
      donor(id: '2', name: 'adam', type: 'O+', daysAgo: 10),
      donor(id: '3', name: 'Mia', type: 'O+', daysAgo: 100, active: false),
    ];

    test('A to Z, ignoring capitals', () {
      expect(adminOf(all).donors().map((d) => d.name), ['adam', 'Mia', 'Zara']);
    });

    test('filter by name, type and status together', () {
      final a = adminOf(all);
      expect(a.donors(query: ' MI ').map((d) => d.id), ['3']);
      expect(a.donors(bloodGroup: 'O+').map((d) => d.id), ['2', '3']);
      expect(a.donors(status: DonorStatus.eligible).map((d) => d.id), ['1']);
      expect(
          a.donors(bloodGroup: 'O+', status: DonorStatus.resting)
              .map((d) => d.id),
          ['2']);
      expect(a.donors(query: 'zzz'), isEmpty);
    });

    test('counts ignore filters and add up to the total', () {
      final a = adminOf(all);
      expect(a.totalDonors, 3);
      expect(DonorStatus.values.fold<int>(0, (s, x) => s + a.countWhere(x)), 3);
    });

    test('the mock data has donors in every status', () {
      final a = AdminProvider(clock: () => now);
      for (final s in DonorStatus.values) {
        expect(a.countWhere(s), greaterThan(0), reason: s.name);
      }
      expect(a.totalDonors, 12);
    });
  });

  group('disable and enable', () {
    test('disabling changes status and is written to the history', () {
      final a = adminOf([donor(id: 'g', daysAgo: 100)]);
      a.setDonorActive('g', false, by: 'Nurul Aini');
      expect(a.statusOf(a.donorById('g')!), DonorStatus.disabled);
      expect(a.verifyEligibility('g').isEligible, isFalse);
      final h = a.auditFor('g');
      expect(h.length, 1);
      expect(h.single.message, 'Account disabled');
      expect(h.single.by, 'Nurul Aini');

      a.setDonorActive('g', true, by: 'Nurul Aini');
      expect(a.statusOf(a.donorById('g')!), DonorStatus.eligible);
      expect(a.auditFor('g').first.message, 'Account enabled'); // newest first
    });

    test('doing the same thing twice changes and logs nothing', () {
      final a = adminOf([donor(id: 'g')]);
      var calls = 0;
      a.addListener(() => calls++);
      a.setDonorActive('g', true, by: 'x'); // already active
      expect(calls, 0);
      expect(a.auditFor('g'), isEmpty);
    });

    test('history is per donor, and an unknown donor is refused', () {
      final a = adminOf([donor(id: 'a'), donor(id: 'b')]);
      a.setDonorActive('a', false, by: 'x');
      expect(a.auditFor('b'), isEmpty);
      expect(() => a.setDonorActive('nope', false, by: 'x'), throwsArgumentError);
    });
  });
}