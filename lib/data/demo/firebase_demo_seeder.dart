import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../features/admin/demo_data_seeder.dart';
import '../../features/map/centre_model.dart';
import '../auth/firebase_auth_backend.dart';
import '../hospital/donor_directory_entry.dart';
import 'demo_activity.dart';
import 'demo_donors.dart';
import 'demo_images.dart';

/// Loads the demo data into the real database, and removes it again.
///
/// Each donor is made the way a real sign-up is made: a login on a second,
/// separate Firebase app (so the admin stays signed in), then the profile
/// written by that new donor. The donor's own replies and campaign joins are
/// written by that donor too, because only the donor may write those. All
/// the rest is written by the admin. So the same rules apply as for real
/// people.
///
/// Running it twice is safe: what is already there is left alone.
class FirebaseDemoSeeder implements DemoDataSeeder {
  FirebaseDemoSeeder({
    FirebaseAuth? secondaryAuth,
    FirebaseFirestore? donorFirestore,
    FirebaseFirestore? adminFirestore,
    DateTime Function()? clock,
    DemoImages? images,
  }) : _auth = secondaryAuth,
       _donorDb = donorFirestore,
       _adminDb = adminFirestore ?? FirebaseFirestore.instance,
       _now = clock ?? DateTime.now,
       _images = images ?? const BundledDemoImages();

  static const _appName = 'demo-seeder';

  FirebaseAuth? _auth;
  FirebaseFirestore? _donorDb;
  final FirebaseFirestore _adminDb;
  final DateTime Function() _now;
  final DemoImages _images;

  @override
  bool get isAvailable => true;

  @override
  int get donorCount => demoDonors.length;

  @override
  String get password => demoPassword;

  Future<void> _ready() async {
    if (_auth != null && _donorDb != null) return;
    FirebaseApp app;
    try {
      app = Firebase.app(_appName);
    } on FirebaseException {
      app = await Firebase.initializeApp(
        name: _appName,
        options: Firebase.app().options,
      );
    }
    _auth ??= FirebaseAuth.instanceFor(app: app);
    _donorDb ??= FirebaseFirestore.instanceFor(app: app);
  }

  CollectionReference<Map<String, dynamic>> _col(String name) =>
      _adminDb.collection(name);

  /// Writes [data] only if there is no document there yet. True if written.
  Future<bool> _setIfAbsent(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
  ) async {
    if ((await ref.get()).exists) return false;
    await ref.set(data);
    return true;
  }

  static Timestamp _ts(DateTime t) => Timestamp.fromDate(t);

  // ── Load ──────────────────────────────────────────────────────────────────

  @override
  Future<DemoSeedResult> load({
    void Function(String, int, int)? onProgress,
  }) async {
    await _ready();
    final now = _now();
    final total = demoDonors.length + 2;
    onProgress?.call('Hospitals, stock, requests and campaigns', 0, total);

    final setup = await _setUp(now);

    var made = 0, skipped = 0, failed = 0;
    String? problem;
    final uids = <int, String>{};
    final replies = <_Reply>[];
    for (var i = 0; i < demoDonors.length; i++) {
      onProgress?.call('Donor ${i + 1} of ${demoDonors.length}', i + 1, total);
      try {
        final r = await _donor(i, now, setup);
        uids[i] = r.uid;
        replies.addAll(r.replies);
        r.isNew ? made++ : skipped++;
      } catch (e) {
        failed++;
        problem ??= '${demoDonors[i].name}: $e';
      }
    }

    onProgress?.call('Finishing', total - 1, total);
    try {
      await _finish(now, setup, uids, replies);
    } catch (e) {
      failed++;
      problem ??= 'Finishing: $e';
    }
    onProgress?.call('Done', total, total);

    return DemoSeedResult(
      done: made,
      skipped: skipped,
      failed: failed,
      firstProblem: problem,
      notes: [
        if (setup.newRequests.isNotEmpty)
          '${setup.newRequests.length} emergency requests',
        if (setup.newCampaigns.isNotEmpty)
          '${setup.newCampaigns.length} campaigns',
        if (setup.newAppointments > 0) '${setup.newAppointments} appointments',
        if (setup.newHospitals > 0) '${setup.newHospitals} hospitals',
        if (setup.stockSet) 'blood stock',
      ],
    );
  }

  /// The admin's part, before any donor replies: hospitals, stock, requests,
  /// campaigns (with their covers) and appointments.
  Future<_Setup> _setUp(DateTime now) async {
    final s = _Setup();

    for (final h in demoHospitals) {
      final made = await _setIfAbsent(_col('hospitals').doc(h.id), {
        'name': h.name,
        'email': h.email,
        'staffCount': 1,
        'isActive': true,
      });
      if (made) s.newHospitals++;
    }
    // A real hospital of yours (if any), so its staff see requests too.
    for (final d in (await _col('hospitals').get()).docs) {
      if (!d.id.startsWith(demoIdPrefix)) {
        s.realHospitalId = d.id;
        s.realHospitalName = d.data()['name'] as String? ?? 'Hospital';
        break;
      }
    }

    final stock = _col('bloodBank').doc('stock');
    final units = (await stock.get()).data()?['units'];
    if (units is! Map || units.isEmpty) {
      await stock.set({'units': demoStock});
      s.stockSet = true;
    }

    for (final r in demoRequests) {
      final real = r.hospital >= demoHospitals.length;
      final id = real
          ? (s.realHospitalId ?? demoHospitals.first.id)
          : demoHospitals[r.hospital].id;
      final name = real
          ? (s.realHospitalId == null
                ? demoHospitals.first.name
                : s.realHospitalName!)
          : demoHospitals[r.hospital].name;
      s.requestHospital[r.id] = (id, name);
      final made = await _setIfAbsent(_col('requests').doc(r.id), {
        'hospitalId': id,
        'hospitalName': name,
        'bloodGroup': r.bloodGroup,
        'donorsNeeded': r.needed,
        'urgency': r.urgency,
        'note': r.note,
        'postedAt': _ts(now.subtract(Duration(hours: r.postedHoursAgo))),
        'alertedDonorIds': <String>[],
        'bankAsked': false,
      });
      if (made) s.newRequests.add(r.id);
    }

    for (var i = 0; i < demoCampaigns.length; i++) {
      final c = demoCampaigns[i];
      final ref = _col('campaigns').doc(c.id);
      if ((await ref.get()).exists) continue;
      final cover = await _images.cover(i);
      await ref.set({
        'title': c.title,
        'description': c.description,
        'location': c.location,
        'startDate': _ts(
          DateTime(now.year, now.month, now.day + c.startDay, 9),
        ),
        'endDate': _ts(DateTime(now.year, now.month, now.day + c.endDay, 18)),
        'bloodGroups': c.bloodGroups,
        'coverPhoto': ?cover,
      });
      s.newCampaigns.add(c.id);
    }

    return s;
  }

  /// Makes (or finds) one donor, does what only the donor may do, and gives
  /// them their photo and history.
  Future<_DonorResult> _donor(int index, DateTime now, _Setup setup) async {
    final auth = _auth!;
    final db = _donorDb!;
    final d = demoDonors[index];
    final email = demoEmailFor(index);

    String uid;
    var isNew = true;
    var signedIn = true;
    try {
      final created = (await auth.createUserWithEmailAndPassword(
        email: email,
        password: demoPassword,
      )).user!;
      uid = created.uid;
      try {
        final profile = <String, dynamic>{
          'name': d.name,
          'email': email,
          'phone': demoPhoneFor(index),
          'icNumber': demoIcFor(index, d.dateOfBirth),
          'bloodGroup': d.bloodGroup,
          'dateOfBirth': d.dateOfBirth,
          'role': 'donor',
          'isActive': true,
          'createdAt': FieldValue.serverTimestamp(),
        };
        final directory = db
            .collection(DonorDirectoryEntry.collection)
            .doc(uid);
        await (db.batch()
              ..set(
                db.collection(FirebaseAuthBackend.usersCollection).doc(uid),
                profile,
              )
              ..set(directory, DonorDirectoryEntry.forSignUp(profile)))
            .commit();
        // Share the area, as a donor who switched Location Sharing on.
        await directory.update({
          'lat': d.lat,
          'lng': d.lng,
          'locationAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // No half-made accounts: free the email again.
        try {
          await created.delete();
        } catch (_) {}
        await auth.signOut();
        rethrow;
      }
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') rethrow;
      isNew = false;
      final found = await _col(FirebaseAuthBackend.usersCollection)
          .where('email', isEqualTo: email)
          .get();
      if (found.docs.isEmpty) {
        throw 'the login exists but has no profile';
      }
      uid = found.docs.first.id;
      try {
        await auth.signInWithEmailAndPassword(
          email: email,
          password: demoPassword,
        );
      } on FirebaseAuthException {
        signedIn = false; // the password was changed: leave this donor be
      }
    }

    // As the donor: replies to requests and campaign joins. For a donor who
    // was already there, these may already exist, and that is fine.
    final replies = <_Reply>[];
    if (signedIn) {
      for (var q = 0; q < demoRequests.length; q++) {
        final r = demoRequests[q];
        if (!setup.newRequests.contains(r.id)) continue;
        for (var k = 0; k < r.replies.length; k++) {
          final reply = r.replies[k];
          if (reply.donor != index) continue;
          final (hospitalId, _) = setup.requestHospital[r.id]!;
          try {
            await db.collection('responses').doc('${r.id}_$uid').set({
              'requestId': r.id,
              'hospitalId': hospitalId,
              'donorId': uid,
              'donorName': d.name,
              'bloodGroup': d.bloodGroup,
              'distanceKm': 1.2 + ((index * 7 + q * 3) % 90) / 10,
              'respondedAt': _ts(
                now
                    .subtract(Duration(hours: r.postedHoursAgo))
                    .add(Duration(minutes: 20 * (k + 1))),
              ),
              'status': 'onTheWay',
            });
            replies.add(_Reply(r.id, uid, reply.status));
          } catch (_) {
            if (isNew) rethrow;
          }
        }
      }
      for (final c in demoCampaigns) {
        if (!setup.newCampaigns.contains(c.id)) continue;
        for (final (kind, who) in [
          ('joined', c.joined),
          ('reminder', c.reminders),
        ]) {
          if (!who.contains(index)) continue;
          try {
            await db
                .collection('campaignJoins')
                .doc('${c.id}_${uid}_$kind')
                .set({'campaignId': c.id, 'donorId': uid, 'kind': kind});
          } catch (_) {
            if (isNew) rethrow;
          }
        }
      }
    }
    try {
      await auth.signOut();
    } catch (_) {}

    // As the admin: history, switched-off accounts, the photo, appointments.
    final user = _col(FirebaseAuthBackend.usersCollection).doc(uid);
    final directory = _col(DonorDirectoryEntry.collection).doc(uid);
    final type = d.platelets ? 'platelets' : 'wholeBlood';
    final last = d.history.isEmpty
        ? null
        : _ts(now.subtract(Duration(days: d.history.first)));
    final photo = (await user.get()).data()?['photoUrl'] == null
        ? await _images.avatar(index)
        : null;
    final userChanges = <String, dynamic>{
      if (isNew && last != null) ...{
        'donationCount': d.history.length,
        'lastDonation': last,
        'lastDonationType': type,
      },
      if (isNew && d.disabled) 'isActive': false,
      'photoUrl': ?photo,
    };
    if (userChanges.isNotEmpty) await user.update(userChanges);
    if (isNew && (last != null || d.disabled)) {
      await directory.update({
        if (last != null) ...{'lastDonation': last, 'lastDonationType': type},
        if (d.disabled) 'isActive': false,
      });
    }
    // Their appointments: past donations, coming bookings, no-shows.
    final centres = CentreModel.mock;
    for (final a in demoAppointments(now)) {
      if (a.donor != index) continue;
      final made = await _setIfAbsent(_col('appointments').doc(a.id), {
        'donorId': uid,
        'centreId': centres[a.donor % centres.length].id,
        'dateTime': _ts(a.at),
        'type': a.type,
        'status': a.status,
        'healthChecked': a.healthChecked,
      });
      if (made) setup.newAppointments++;
    }
    return _DonorResult(uid, isNew, replies);
  }

  /// The admin's part, after the donors have replied: move donors along,
  /// say who was alerted, and close what is finished.
  Future<void> _finish(
    DateTime now,
    _Setup setup,
    Map<int, String> uids,
    List<_Reply> replies,
  ) async {
    for (final r in replies) {
      if (r.status == 'onTheWay') continue;
      await _col('responses')
          .doc('${r.requestId}_${r.donorId}')
          .update({'status': r.status});
    }
    for (final r in demoRequests) {
      if (!setup.newRequests.contains(r.id)) continue;
      final alerted = [
        for (final reply in r.replies)
          if (uids[reply.donor] != null) uids[reply.donor]!,
      ];
      await _col('requests').doc(r.id).update({
        'alertedDonorIds': alerted,
        if (r.closedHoursAgo != null)
          'closedAt': _ts(now.subtract(Duration(hours: r.closedHoursAgo!))),
      });
    }
    for (final c in demoCampaigns) {
      if (c.closed && setup.newCampaigns.contains(c.id)) {
        await _col('campaigns')
            .doc(c.id)
            .update({'closedAt': _ts(now.subtract(const Duration(days: 1)))});
      }
    }
  }

  // ── Remove ────────────────────────────────────────────────────────────────

  @override
  Future<DemoSeedResult> remove({
    void Function(String, int, int)? onProgress,
  }) async {
    await _ready();
    final auth = _auth!;
    final now = _now();
    final total = demoDonors.length + 1;
    onProgress?.call('Requests, campaigns and appointments', 0, total);

    var failed = 0;
    String? problem;
    try {
      // What hangs off other things goes first.
      await _deleteWhere('responses', 'requestId', [
        for (final r in demoRequests) r.id,
      ]);
      await _deleteWhere('campaignJoins', 'campaignId', [
        for (final c in demoCampaigns) c.id,
      ]);
      await _deleteIds('appointments', [
        for (final a in demoAppointments(now)) a.id,
      ]);
      await _deleteIds('campaigns', [for (final c in demoCampaigns) c.id]);
      await _deleteIds('requests', [for (final r in demoRequests) r.id]);
      await _deleteIds('hospitals', [for (final h in demoHospitals) h.id]);
    } catch (e) {
      failed++;
      problem = '$e';
    }

    var done = 0, skipped = 0;
    for (var i = 0; i < demoDonors.length; i++) {
      onProgress?.call('Donor ${i + 1} of ${demoDonors.length}', i + 1, total);
      final email = demoEmailFor(i);
      try {
        final found = await _col(FirebaseAuthBackend.usersCollection)
            .where('email', isEqualTo: email)
            .get();
        if (found.docs.isEmpty) {
          skipped++;
          continue;
        }
        // The profile and the public record go together, or not at all.
        final batch = _adminDb.batch();
        for (final doc in found.docs) {
          batch.delete(doc.reference);
          batch.delete(_col(DonorDirectoryEntry.collection).doc(doc.id));
        }
        await batch.commit();
        // Then the login itself. It may already be gone: that is fine.
        try {
          final cred = await auth.signInWithEmailAndPassword(
            email: email,
            password: demoPassword,
          );
          await cred.user?.delete();
        } on FirebaseAuthException {
          // Nothing to remove, or the password was changed.
        }
        await auth.signOut();
        done++;
      } catch (e) {
        failed++;
        problem ??= '${demoDonors[i].name}: $e';
      }
    }
    onProgress?.call('Done', total, total);
    return DemoSeedResult(
      done: done,
      skipped: skipped,
      failed: failed,
      firstProblem: problem,
      notes: const ['requests, campaigns and appointments'],
    );
  }

  Future<void> _deleteIds(String collection, List<String> ids) async {
    final batch = _adminDb.batch();
    for (final id in ids) {
      batch.delete(_col(collection).doc(id));
    }
    await batch.commit();
  }

  Future<void> _deleteWhere(
    String collection,
    String field,
    List<String> values,
  ) async {
    final found = await _col(collection).where(field, whereIn: values).get();
    for (var i = 0; i < found.docs.length; i += 400) {
      final batch = _adminDb.batch();
      for (final d in found.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }
}

/// What the admin's first part made.
class _Setup {
  int newHospitals = 0;
  int newAppointments = 0;
  bool stockSet = false;
  String? realHospitalId;
  String? realHospitalName;
  final newRequests = <String>{};
  final newCampaigns = <String>{};

  /// Request id -> (hospital id, hospital name).
  final requestHospital = <String, (String, String)>{};
}

class _Reply {
  final String requestId;
  final String donorId;
  final String status;
  const _Reply(this.requestId, this.donorId, this.status);
}

class _DonorResult {
  final String uid;
  final bool isNew;
  final List<_Reply> replies;
  const _DonorResult(this.uid, this.isNew, this.replies);
}
