import 'dart:convert';

import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/data/demo/demo_activity.dart';
import 'package:blood_connect/data/demo/demo_donors.dart';
import 'package:blood_connect/data/demo/demo_images.dart';
import 'package:blood_connect/data/demo/firebase_demo_seeder.dart';
import 'package:blood_connect/data/hospital/donor_directory_entry.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

class _FakeImages implements DemoImages {
  @override
  Future<String?> avatar(int index) async =>
      'data:image/jpeg;base64,AAAA$index';

  @override
  Future<String?> cover(int index) async => 'BBBB$index';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 11, 25, 12);
  late FakeFirebaseFirestore db;
  late FirebaseDemoSeeder seeder;
  late MockFirebaseAuth auth;

  setUp(() {
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth();
    seeder = FirebaseDemoSeeder(
      secondaryAuth: auth,
      donorFirestore: db,
      adminFirestore: db,
      clock: () => now,
      images: _FakeImages(),
    );
  });

  Future<int> count(String collection) async =>
      (await db.collection(collection).get()).docs.length;

  final totalReplies = demoRequests.fold<int>(
    0,
    (s, r) => s + r.replies.length,
  );
  final totalJoins = demoCampaigns.fold<int>(
    0,
    (s, c) => s + c.joined.length + c.reminders.length,
  );

  group('the demo lists', () {
    test('donors: varied blood types, ages and states', () {
      expect(demoDonors.length, 25);
      expect(demoDonors.map((d) => d.bloodGroup).toSet().length, 8);
      expect(demoDonors.where((d) => d.disabled).length, 2);
      expect(demoDonors.where((d) => d.history.isEmpty).length, greaterThan(4));
    });

    test('donors: names, emails and dates are well formed', () {
      expect(demoDonors.map((d) => d.name).toSet().length, demoDonors.length);
      final emails = [
        for (var i = 0; i < demoDonors.length; i++) demoEmailFor(i),
      ];
      expect(emails.toSet().length, emails.length);
      expect(emails.first, 'demo.donor1@bloodconnect.demo');
      for (final d in demoDonors) {
        expect(DateTime.tryParse(d.dateOfBirth), isNotNull, reason: d.name);
        expect(d.lat, closeTo((d.lat * 100).round() / 100, 1e-9));
        for (var i = 1; i < d.history.length; i++) {
          expect(
            d.history[i] - d.history[i - 1],
            greaterThanOrEqualTo(56),
            reason: d.name,
          );
        }
      }
    });

    test('IC number follows the birth date', () {
      expect(demoIcFor(0, '1998-03-12'), startsWith('980312-14-'));
    });

    test('every id starts with demo-, and every donor number exists', () {
      for (final h in demoHospitals) {
        expect(h.id, startsWith(demoIdPrefix));
      }
      for (final r in demoRequests) {
        expect(r.id, startsWith(demoIdPrefix));
        expect(r.needed, inInclusiveRange(1, 20));
        expect(r.note.length, lessThanOrEqualTo(300));
        for (final x in r.replies) {
          expect(x.donor, inInclusiveRange(0, demoDonors.length - 1));
          expect(demoDonors[x.donor].disabled, isFalse);
        }
      }
      for (final c in demoCampaigns) {
        expect(c.id, startsWith(demoIdPrefix));
        expect(c.title.length, lessThanOrEqualTo(80));
        expect(c.location.length, lessThanOrEqualTo(80));
        expect(c.description.length, lessThanOrEqualTo(500));
        for (final i in [...c.joined, ...c.reminders]) {
          expect(demoDonors[i].disabled, isFalse);
        }
      }
      final appts = demoAppointments(now);
      expect(appts.map((a) => a.id).toSet().length, appts.length);
      for (final a in appts) {
        expect(a.id, startsWith(demoIdPrefix));
      }
    });

    test('the appointments cover every state, and match the history', () {
      final appts = demoAppointments(now);
      final by = <String, int>{};
      for (final a in appts) {
        by[a.status] = (by[a.status] ?? 0) + 1;
      }
      final history = demoDonors.fold<int>(0, (s, d) => s + d.history.length);
      expect(by['completed'], history);
      expect(by['confirmed'], greaterThan(3));
      expect(by['noShow'], greaterThan(0));
      expect(by['cancelled'], greaterThan(0));
      // Some are today, so there is something to do on the day.
      expect(
        appts.where(
          (a) =>
              a.at.year == now.year &&
              a.at.month == now.month &&
              a.at.day == now.day,
        ),
        isNotEmpty,
      );
    });
  });

  group('loading', () {
    test('makes the donors, with profile, public record and photo', () async {
      final progress = <int>[];
      final r = await seeder.load(onProgress: (_, d, t) => progress.add(d));
      expect(r.failed, 0, reason: r.firstProblem);
      expect(r.done, demoDonors.length);
      expect(progress.last, demoDonors.length + 2);
      expect(await count('users'), demoDonors.length);
      expect(await count('donorDirectory'), demoDonors.length);
      for (final u in (await db.collection('users').get()).docs) {
        expect(u['photoUrl'], startsWith('data:image/'));
      }
    });

    test('a profile has the sign-up fields, plus admin history', () async {
      await seeder.load();
      final data =
          (await db
                  .collection('users')
                  .where('email', isEqualTo: demoEmailFor(0))
                  .get())
              .docs
              .single
              .data();
      expect(data['role'], 'donor');
      expect(data['isActive'], true);
      expect(data['donationCount'], demoDonors[0].history.length);
      final last = (data['lastDonation'] as Timestamp).toDate();
      expect(now.difference(last).inDays, demoDonors[0].history.first);
      expect(
        data.keys.toSet().difference({
          ...FirebaseAuthBackend.donorFields,
          'donationCount',
          'lastDonation',
          'lastDonationType',
          'photoUrl',
        }),
        isEmpty,
      );
    });

    test('the public record has no IC or phone, and shares the area', () async {
      await seeder.load();
      for (final d in (await db.collection('donorDirectory').get()).docs) {
        final keys = d.data().keys.toSet();
        expect(keys.contains('icNumber'), isFalse);
        expect(keys.contains('phone'), isFalse);
        expect(
          keys.difference({
            ...DonorDirectoryEntry.signUpFields,
            'lat',
            'lng',
            'locationAt',
            'lastDonation',
            'lastDonationType',
          }),
          isEmpty,
        );
      }
    });

    test('the two disabled donors are off in both records', () async {
      await seeder.load();
      final off = await db
          .collection('users')
          .where('isActive', isEqualTo: false)
          .get();
      expect(off.docs.length, 2);
      for (final d in off.docs) {
        expect(
          (await db.collection('donorDirectory').doc(d.id).get())['isActive'],
          false,
        );
      }
    });

    test(
      'makes hospitals, stock, requests, campaigns and appointments',
      () async {
        final r = await seeder.load();
        expect(r.failed, 0, reason: r.firstProblem);
        expect(await count('hospitals'), demoHospitals.length);
        expect(await count('requests'), demoRequests.length);
        expect(await count('responses'), totalReplies);
        expect(await count('campaigns'), demoCampaigns.length);
        expect(await count('campaignJoins'), totalJoins);
        expect(await count('appointments'), demoAppointments(now).length);
        final units =
            (await db.collection('bloodBank').doc('stock').get())['units']
                as Map;
        expect(units['O-'], demoStock['O-']);
        expect(units.length, 8);
      },
    );

    test('requests: open ones stay open, finished ones are closed, '
        'replies carry their final state', () async {
      await seeder.load();
      for (final r in demoRequests) {
        final doc = await db.collection('requests').doc(r.id).get();
        expect(
          doc.data()!.containsKey('closedAt'),
          r.closedHoursAgo != null,
          reason: r.id,
        );
        expect((doc['alertedDonorIds'] as List).length, r.replies.length);
        expect(doc['hospitalId'], isNotEmpty);
      }
      final donated = await db
          .collection('responses')
          .where('status', isEqualTo: 'donated')
          .get();
      expect(
        donated.docs.length,
        demoRequests.fold<int>(
          0,
          (s, r) => s + r.replies.where((x) => x.status == 'donated').length,
        ),
      );
      final r1 = await db.collection('responses').get();
      for (final d in r1.docs) {
        expect(d.id, '${d['requestId']}_${d['donorId']}');
        expect(d['donorId'], isNotEmpty);
      }
    });

    test('campaigns have covers; the closed one is closed', () async {
      await seeder.load();
      for (final c in demoCampaigns) {
        final doc = await db.collection('campaigns').doc(c.id).get();
        expect(doc['coverPhoto'], startsWith('BBBB'));
        expect(doc.data()!.containsKey('closedAt'), c.closed, reason: c.id);
        expect((doc['bloodGroups'] as List), isNotEmpty);
      }
    });

    test('every appointment belongs to a donor who exists', () async {
      await seeder.load();
      final ids = (await db.collection('users').get()).docs
          .map((d) => d.id)
          .toSet();
      for (final a in (await db.collection('appointments').get()).docs) {
        expect(ids, contains(a['donorId']), reason: a.id);
      }
    });

    test('with a real hospital there, its requests go to it', () async {
      await db.collection('hospitals').doc('real-1').set({
        'name': 'Hospital Sultanah',
        'email': 'a@b.com',
        'staffCount': 1,
        'isActive': true,
      });
      await seeder.load();
      final real = demoRequests.where((r) => r.hospital >= 3).toList();
      expect(real, isNotEmpty);
      for (final r in real) {
        final doc = await db.collection('requests').doc(r.id).get();
        expect(doc['hospitalId'], 'real-1');
        expect(doc['hospitalName'], 'Hospital Sultanah');
      }
    });

    test('stock you already have is not overwritten', () async {
      await db.collection('bloodBank').doc('stock').set({
        'units': {'A+': 1},
      });
      await seeder.load();
      final units =
          (await db.collection('bloodBank').doc('stock').get())['units'] as Map;
      expect(units, {'A+': 1});
    });

    test('loading twice leaves everything as it was', () async {
      await seeder.load();
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      final again = await seeder.load();
      expect(again.failed, 0, reason: again.firstProblem);
      expect(again.done, 0);
      expect(again.skipped, demoDonors.length);
      expect(again.notes, isEmpty);
      expect(await count('users'), demoDonors.length);
      expect(await count('requests'), demoRequests.length);
      expect(await count('responses'), totalReplies);
      expect(await count('campaignJoins'), totalJoins);
      expect(await count('appointments'), demoAppointments(now).length);
    });
  });

  group('removing', () {
    test('takes only the demo data, and leaves the real', () async {
      await db.collection('users').doc('real-1').set({
        'name': 'Real Person',
        'email': 'real@gmail.com',
        'role': 'donor',
      });
      await db.collection('donorDirectory').doc('real-1').set({'name': 'R'});
      await db.collection('hospitals').doc('real-h').set({
        'name': 'Real Hospital',
        'email': 'a@b.com',
        'staffCount': 1,
        'isActive': true,
      });
      await db.collection('appointments').doc('real-appt').set({
        'donorId': 'real-1',
        'status': 'confirmed',
      });
      await db.collection('requests').doc('real-req').set({
        'hospitalId': 'real-h',
      });
      await db.collection('campaigns').doc('real-camp').set({'title': 'Mine'});
      await seeder.load();

      final r = await seeder.remove();
      expect(r.failed, 0, reason: r.firstProblem);
      expect(r.done, demoDonors.length);
      expect((await db.collection('users').get()).docs.single.id, 'real-1');
      expect(
        (await db.collection('donorDirectory').get()).docs.single.id,
        'real-1',
      );
      expect((await db.collection('hospitals').get()).docs.single.id, 'real-h');
      expect(
        (await db.collection('appointments').get()).docs.single.id,
        'real-appt',
      );
      expect(
        (await db.collection('requests').get()).docs.single.id,
        'real-req',
      );
      expect(
        (await db.collection('campaigns').get()).docs.single.id,
        'real-camp',
      );
      expect(await count('responses'), 0);
      expect(await count('campaignJoins'), 0);
    });

    test('removing when nothing is there does nothing wrong', () async {
      final r = await seeder.remove();
      expect(r.failed, 0, reason: r.firstProblem);
      expect(r.done, 0);
      expect(r.skipped, demoDonors.length);
    });

    test('load, remove, load again works', () async {
      await seeder.load();
      await seeder.remove();
      final r = await seeder.load();
      expect(r.failed, 0, reason: r.firstProblem);
      expect(await count('users'), demoDonors.length);
      expect(await count('responses'), totalReplies);
    });
  });

  group('the pictures', () {
    test(
      'every donor has a bundled photo, small enough for a profile',
      () async {
        for (var i = 0; i < demoDonors.length; i++) {
          final p = await const BundledDemoImages().avatar(i);
          expect(p, startsWith('data:image/jpeg;base64,'), reason: '$i');
          // The profile rule allows 350000 characters.
          expect(p!.length, lessThan(350000), reason: '$i');
        }
      },
    );

    testWidgets('a campaign cover is a PNG that fits in a campaign', (
      tester,
    ) async {
      final covers = await tester.runAsync(
        () async => [
          for (var i = 0; i < demoCampaigns.length; i++)
            await const BundledDemoImages().cover(i),
        ],
      );
      for (final c in covers!) {
        // Plain base64 of a PNG: the app decodes it as it is.
        final bytes = base64Decode(c!);
        expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
        // The campaign rule allows 600000 characters.
        expect(c.length, lessThan(600000));
      }
      // Different colours give different pictures.
      expect(covers.toSet().length, demoCampaigns.length);
      expect(tester.takeException(), isNull);
    });

    testWidgets('drawCover works for a long title', (tester) async {
      final c = await tester.runAsync(
        () => drawCover(
          title: 'A very long campaign title ' * 6,
          subtitle: 'And a long line under it ' * 4,
          colorA: Colors.red,
          colorB: Colors.black,
        ),
      );
      expect(c, isNotNull);
    });
  });
}
