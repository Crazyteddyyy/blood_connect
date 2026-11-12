import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/hospital/blood_compatibility.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10);
  HospitalProvider make() => HospitalProvider(clock: () => now);

  group('blood compatibility', () {
    // Rows = donor, columns = patient, in this order.
    const order = ['O-', 'O+', 'A-', 'A+', 'B-', 'B+', 'AB-', 'AB+'];
    const table = [
      // O-  O+  A-  A+  B-  B+ AB- AB+
      [1, 1, 1, 1, 1, 1, 1, 1], // O- gives to everyone
      [0, 1, 0, 1, 0, 1, 0, 1], // O+
      [0, 0, 1, 1, 0, 0, 1, 1], // A-
      [0, 0, 0, 1, 0, 0, 0, 1], // A+
      [0, 0, 0, 0, 1, 1, 1, 1], // B-
      [0, 0, 0, 0, 0, 1, 0, 1], // B+
      [0, 0, 0, 0, 0, 0, 1, 1], // AB-
      [0, 0, 0, 0, 0, 0, 0, 1], // AB+ gives to AB+ only
    ];

    test('matches the standard 8 x 8 table', () {
      for (var d = 0; d < 8; d++) {
        for (var p = 0; p < 8; p++) {
          expect(BloodCompatibility.canGive(order[d], order[p]),
              table[d][p] == 1,
              reason: '${order[d]} -> ${order[p]}');
        }
      }
    });

    test('O+ donor cannot give to O- patient (the old mock bug)', () {
      expect(BloodCompatibility.canGive('O+', 'O-'), isFalse);
      expect(BloodCompatibility.canGive('O+', 'O\u2212'), isFalse);
    });

    test('Unicode minus and spacing are understood', () {
      expect(BloodCompatibility.normalize(' o\u2212 '), 'O-');
      expect(BloodCompatibility.normalize('ab+'), 'AB+');
      expect(BloodCompatibility.normalize('C+'), isNull);
      expect(BloodCompatibility.canGive('X', 'O+'), isFalse);
    });
  });

  group('donor matching', () {
    test('only safe types, nearest first, within 10 km', () {
      final m = make().matchingDonors('O+');
      expect(m.every((d) => ['O+', 'O-'].contains(d.bloodGroup)), isTrue);
      expect(m.every((d) => d.distanceKm <= 10), isTrue);
      final km = m.map((d) => d.distanceKm).toList();
      expect(km, [...km]..sort());
      expect(m.any((d) => d.name == 'Wei Jie K.'), isFalse); // 14.2 km
    });

    test('donors still resting are hidden unless asked for', () {
      final h = make();
      // Farah gave whole blood 44 days ago: 12 days left.
      expect(h.matchingDonors('O+').any((d) => d.name == 'Farah N.'), isFalse);
      final all = h.matchingDonors('O+', canDonateNowOnly: false);
      final farah = all.firstWhere((d) => d.name == 'Farah N.');
      expect(h.restDaysLeft(farah), 12);
    });

    test('rest period follows the donation type', () {
      final h = make();
      final nurul = h
          .matchingDonors('O+', canDonateNowOnly: false)
          .firstWhere((d) => d.name == 'Nurul H.');
      // Platelets 10 days ago, 14-day rest.
      expect(nurul.lastDonationType, DonationType.platelets);
      expect(h.restDaysLeft(nurul), 4);
    });

    test('name search', () {
      final m = make().matchingDonors('AB+', query: 'mei');
      expect(m.map((d) => d.name), ['Mei Ling T.']);
    });
  });

  group('requests', () {
    test('posting a request alerts matching donors and validates input', () {
      final h = make();
      final r = h.postRequest(
          bloodGroup: 'ab+', donorsNeeded: 3, urgency: Urgency.critical);
      expect(r.bloodGroup, 'AB+');
      expect(r.status, RequestStatus.open);
      expect(r.alertedDonorIds.length, h.reachCount('AB+'));
      expect(h.activeRequests.first.id, r.id); // newest first

      expect(
          () => h.postRequest(
              bloodGroup: 'Z', donorsNeeded: 1, urgency: Urgency.high),
          throwsArgumentError);
      expect(
          () => h.postRequest(
              bloodGroup: 'O+', donorsNeeded: 0, urgency: Urgency.high),
          throwsArgumentError);
      expect(
          () => h.postRequest(
              bloodGroup: 'O+',
              donorsNeeded: 1,
              urgency: Urgency.high,
              note: 'x' * 301),
          throwsArgumentError);
    });

    test('on the way -> arrived -> donated fills the request', () {
      final h = make();
      final r = h.postRequest(
          bloodGroup: 'B-', donorsNeeded: 1, urgency: Urgency.high);
      final grace =
          h.matchingDonors('B-').firstWhere((d) => d.name == 'Grace Y.');
      h.addResponse(r.id, grace);
      h.addResponse(r.id, grace); // second tap is ignored
      expect(h.byId(r.id)!.responses.length, 1);
      expect(h.byId(r.id)!.onTheWay, 1);

      // Can't skip the "arrived" step.
      expect(() => h.markDonated(r.id, grace.id), throwsStateError);

      h.markArrived(r.id, grace.id);
      h.markDonated(r.id, grace.id);
      final done = h.byId(r.id)!;
      expect(done.status, RequestStatus.fulfilled);
      expect(done.progress, 1);
      expect(h.activeRequests.any((x) => x.id == r.id), isFalse);
      expect(h.pastRequests.any((x) => x.id == r.id), isTrue);
    });

    test('a wrong blood type cannot respond or be alerted', () {
      final h = make();
      final r = h.postRequest(
          bloodGroup: 'O-', donorsNeeded: 1, urgency: Urgency.critical);
      final jayson = h
          .matchingDonors('AB+')
          .firstWhere((d) => d.bloodGroup == 'O+');
      expect(() => h.addResponse(r.id, jayson), throwsStateError);
      expect(() => h.alertDonor(r.id, jayson.id), throwsStateError);
    });

    test('closing cancels donors on the way and blocks changes', () {
      final h = make();
      h.closeRequest('req-001');
      final r = h.byId('req-001')!;
      expect(r.status, RequestStatus.closed);
      expect(r.responses.every((x) => x.status == ResponseStatus.cancelled),
          isTrue);
      expect(() => h.markArrived('req-001', 'dev-001'), throwsStateError);
      expect(() => h.askBloodBank('req-001'), throwsStateError);
    });

    test('suggested donors skip people who already responded', () {
      final h = make();
      final ids = h.suggestedDonors('req-001').map((d) => d.id);
      expect(ids, isNot(contains('dev-001')));
      expect(ids, contains('d-002')); // O- can give to O+
    });

    test('blood bank offers safe stock, capped at what is still needed', () {
      final h = make();
      h.askBloodBank('req-001'); // O+ needs 5; O+ 6 + O- 3 in stock
      expect(h.byId('req-001')!.bankUnitsOffered, 5);

      final r = h.postRequest(
          bloodGroup: 'AB-', donorsNeeded: 10, urgency: Urgency.high);
      h.askBloodBank(r.id); // O- 3 + A- 4 + B- 2 + AB- 1 = 10
      expect(h.byId(r.id)!.bankUnitsOffered, 10);
    });

    test('dashboard numbers', () {
      final h = make();
      expect(h.openCount, 2);
      expect(h.donorsOnTheWay, 2);
      expect(h.filledThisMonth, 1); // the A+ one, filled yesterday (1 Nov)
      expect(h.bankStock.length, 8);
      expect(h.bankStock.firstWhere((s) => s.bloodGroup == 'AB-').level,
          StockLevel.critical);
    });
  });

  group('blood bank asks', () {
    test('the bank offers what it has, never more', () {
      final h = make();
      final a = h.askBank('o-', 2); // has 3
      expect(a.bloodGroup, 'O-');
      expect(a.unitsOffered, 2);
      expect(a.isFull, isTrue);

      final b = h.askBank('O-', 5);
      expect(b.unitsOffered, 3);
      expect(b.isFull, isFalse);

      final c = h.askBank('AB-', 4); // has 1
      expect(c.unitsOffered, 1);
    });

    test('asking does not use up the stock', () {
      final h = make();
      h.askBank('O+', 6);
      expect(h.bankStock.firstWhere((s) => s.bloodGroup == 'O+').units, 6);
    });

    test('newest ask first, and bad input is refused', () {
      final h = make();
      final first = h.askBank('A+', 1);
      final second = h.askBank('B+', 2);
      expect(h.bankOrders.map((o) => o.id), [second.id, first.id]);
      expect(() => h.askBank('Z', 1), throwsArgumentError);
      expect(() => h.askBank('A+', 0), throwsArgumentError);
      expect(() => h.askBank('A+', 21), throwsArgumentError);
    });
  });

  group('helpers for Find Donors', () {
    test('open requests for a patient type', () {
      final h = make();
      expect(h.activeRequestsFor('o+').map((r) => r.id), ['req-001']);
      expect(h.activeRequestsFor('A+'), isEmpty); // that one is fulfilled
      expect(h.activeRequestsFor('AB+'), isEmpty);
    });

    test('days since the last donation', () {
      final h = make();
      final farah = h
          .matchingDonors('O+', canDonateNowOnly: false)
          .firstWhere((d) => d.name == 'Farah N.');
      expect(h.daysSinceLastDonation(farah), 44);
      const never =
          DonorCandidate(id: 'x', name: 'New', bloodGroup: 'A+', distanceKm: 1);
      expect(h.daysSinceLastDonation(never), isNull);
    });
  });
  group('who can use which app', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues({});
    });

    test('hospital account works on the website', () async {
      final auth = AuthProvider(surface: AppSurface.web);
      expect(
          await auth.login(email: 'hospital@gmail.com', password: 'test1234'),
          isTrue);
      expect(auth.user!.isHealthcare, isTrue);
    });

    test('hospital account is refused on the phone app', () async {
      final auth = AuthProvider();
      expect(
          await auth.login(email: 'hospital@gmail.com', password: 'test1234'),
          isFalse);
      expect(auth.isLoggedIn, isFalse);
      expect(auth.errorMessage, AppSurface.phone.wrongAppMessage);
    });

    test('donor account is refused on the website', () async {
      final auth = AuthProvider(surface: AppSurface.web);
      expect(await auth.login(email: 'test@gmail.com', password: 'test1234'),
          isFalse);
      expect(auth.errorMessage, AppSurface.web.wrongAppMessage);
    });

    test('admin account works on the website, with the admin role', () async {
      final auth = AuthProvider(surface: AppSurface.web);
      expect(await auth.login(email: 'admin@gmail.com', password: 'test1234'),
          isTrue);
      expect(auth.user!.isAdmin, isTrue);
      expect(auth.user!.isHealthcare, isFalse);
      expect(auth.user!.isDonor, isFalse);
    });

    test('admin account is refused on the phone app', () async {
      final auth = AuthProvider();
      expect(await auth.login(email: 'admin@gmail.com', password: 'test1234'),
          isFalse);
      expect(auth.isLoggedIn, isFalse);
      expect(auth.errorMessage, AppSurface.phone.wrongAppMessage);
    });

    test('a saved admin session is cleared when the phone app starts',
        () async {
      final web = AuthProvider(surface: AppSurface.web);
      await web.login(email: 'admin@gmail.com', password: 'test1234');
      final phone = AuthProvider();
      await phone.checkAuth();
      expect(phone.isLoggedIn, isFalse);
      expect(await const FlutterSecureStorage().read(key: 'auth_token'),
          isNull);
    });

    test('a saved admin session is kept when the website starts', () async {
      await AuthProvider(surface: AppSurface.web)
          .login(email: 'admin@gmail.com', password: 'test1234');
      final again = AuthProvider(surface: AppSurface.web);
      await again.checkAuth();
      expect(again.isLoggedIn, isTrue);
      expect(again.user!.name, 'Nurul Aini');
    });

    test('wrong password for the admin is refused', () async {
      final auth = AuthProvider(surface: AppSurface.web);
      expect(await auth.login(email: 'admin@gmail.com', password: 'nope1234'),
          isFalse);
      expect(auth.errorMessage, 'Wrong email or password.');
    });
    test('a saved donor session is cleared when the website starts',
        () async {
      final donor = AuthProvider();
      await donor.login(email: 'test@gmail.com', password: 'test1234');
      final web = AuthProvider(surface: AppSurface.web);
      await web.checkAuth();
      expect(web.isLoggedIn, isFalse);
      expect(await const FlutterSecureStorage().read(key: 'auth_token'),
          isNull);
    });
  });
}
