import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';

const _donor = UserModel(
  id: 'donor-1',
  name: 'Ali',
  email: 'ali@x.com',
  phone: '1',
  icNumber: '',
  bloodGroup: 'O+',
  dateOfBirth: '2000-01-01',
  role: 'donor',
);

final _posted = DateTime(2026, 12, 1, 9);

HospitalRequest _request(
  String id, {
  Urgency urgency = Urgency.today,
  DateTime? filledAt,
}) => HospitalRequest(
  id: id,
  hospitalId: 'h1',
  hospitalName: 'HKL',
  bloodGroup: 'O+',
  donorsNeeded: 2,
  urgency: urgency,
  postedAt: _posted,
  filledAt: filledAt,
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreRequestRepository repo;
  var now = _posted;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreRequestRepository(firestore: db);
    now = _posted.add(const Duration(hours: 1));
  });

  Future<EmergencyFeed> feedWith(List<HospitalRequest> list) async {
    for (final r in list) {
      await repo.post(r);
      if (r.filledAt != null) await repo.setFilled(r.id, r.filledAt!);
    }
    final feed = EmergencyFeed(repo, clock: () => now)..attach(_donor);
    await _settle();
    return feed;
  }

  group('time window', () {
    test('a request is shown inside its window', () async {
      final feed = await feedWith([_request('r1', urgency: Urgency.high)]);
      expect(feed.alerts.map((r) => r.id), ['r1']);
      feed.dispose();
    });

    test('and drops off once the window has passed', () async {
      final feed = await feedWith([_request('r1', urgency: Urgency.high)]);
      now = _posted.add(const Duration(hours: 6)); // High = 6 hours
      expect(feed.alerts, isEmpty);
      expect(feed.current, isNull);
      expect(feed.unseenCount, 0);
      feed.dispose();
    });

    test('Today lasts 24 hours; Critical only 2', () async {
      final feed = await feedWith([
        _request('today'),
        _request('critical', urgency: Urgency.critical),
      ]);
      now = _posted.add(const Duration(hours: 3));
      expect(feed.alerts.map((r) => r.id), ['today']);
      now = _posted.add(const Duration(hours: 25));
      expect(feed.alerts, isEmpty);
      feed.dispose();
    });

    test('expiresAt is the post time plus the window', () {
      expect(_request('r1').expiresAt, _posted.add(const Duration(hours: 24)));
      expect(_request('r1').isExpired(_posted), isFalse);
      expect(_request('r1').isExpired(_request('r1').expiresAt), isTrue);
    });
  });

  group('enough donors', () {
    test(
      'a filled request is hidden from donors who have not answered',
      () async {
        final feed = await feedWith([
          _request('open'),
          _request('full', filledAt: _posted),
        ]);
        expect(feed.alerts.map((r) => r.id), ['open']);
        feed.dispose();
      },
    );

    test('but a donor already on the way still sees it', () async {
      await repo.post(_request('full'));
      await repo.setFilled('full', _posted);
      await repo.addResponse(
        _request('full'),
        DonorResponse(
          donorId: 'donor-1',
          donorName: 'Ali',
          bloodGroup: 'O+',
          distanceKm: 2,
          respondedAt: _posted,
        ),
      );
      final feed = EmergencyFeed(repo, clock: () => now)..attach(_donor);
      await _settle();
      expect(feed.alerts.map((r) => r.id), ['full']);
      feed.dispose();
    });

    test('the filled mark is saved online and read back', () async {
      await repo.post(_request('r1'));
      await repo.setFilled('r1', _posted);
      final list = await repo.watch().first;
      expect(list.single.filledAt, _posted);
    });

    test('staff marking the last donor donated fills the request', () async {
      final staff = HospitalProvider(repository: repo, clock: () => now)
        ..connect(forHospital: 'h1', hospitalName: 'HKL');
      final r = staff.postRequest(
        bloodGroup: 'O+',
        donorsNeeded: 1,
        urgency: Urgency.today,
      );
      await _settle();
      staff.addResponse(
        r.id,
        const DonorCandidate(
          id: 'donor-1',
          name: 'Ali',
          bloodGroup: 'O+',
          distanceKm: 1,
        ),
      );
      staff.markArrived(r.id, 'donor-1');
      expect(staff.byId(r.id)!.filledAt, isNull);
      staff.markDonated(r.id, 'donor-1');
      await _settle();
      expect(staff.byId(r.id)!.filledAt, now);
      final saved = await db.collection('requests').doc(r.id).get();
      expect(saved.data()!['filledAt'], isNotNull);
      staff.dispose();
    });

    test('a request needing 2 is not filled by the first donation', () async {
      final staff = HospitalProvider(repository: repo, clock: () => now)
        ..connect(forHospital: 'h1', hospitalName: 'HKL');
      final r = staff.postRequest(
        bloodGroup: 'O+',
        donorsNeeded: 2,
        urgency: Urgency.today,
      );
      staff.addResponse(
        r.id,
        const DonorCandidate(
          id: 'donor-1',
          name: 'Ali',
          bloodGroup: 'O+',
          distanceKm: 1,
        ),
      );
      staff.markArrived(r.id, 'donor-1');
      staff.markDonated(r.id, 'donor-1');
      expect(staff.byId(r.id)!.filledAt, isNull);
      staff.dispose();
    });
  });
}
