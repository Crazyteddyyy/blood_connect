import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/admin/firestore_campaign_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/campaigns/campaign_feed.dart';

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

AdminCampaign _camp(
  String id, {
  required DateTime start,
  required DateTime end,
  DateTime? closedAt,
}) => AdminCampaign(
  id: id,
  title: 'Drive $id',
  location: 'KLCC',
  startDate: start,
  endDate: end,
  closedAt: closedAt,
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  group('when a campaign stops showing to donors', () {
    test('a finished campaign stays two days, counted from the end of its '
        'last day', () {
      final c = _camp(
        'a',
        start: DateTime(2026, 11, 10),
        end: DateTime(2026, 11, 12),
      );
      // It finishes at the start of the 13th. Gone at the start of the 15th.
      expect(c.finishedAt, DateTime(2026, 11, 13));
      expect(c.isHiddenFromDonors(DateTime(2026, 11, 12, 23, 59)), isFalse);
      expect(c.isHiddenFromDonors(DateTime(2026, 11, 14, 23, 59)), isFalse);
      expect(c.isHiddenFromDonors(DateTime(2026, 11, 15)), isTrue);
    });

    test(
      'a campaign closed early stays two days from the moment it closed',
      () {
        final closed = DateTime(2026, 11, 12, 15, 30);
        final c = _camp(
          'b',
          start: DateTime(2026, 11, 10),
          end: DateTime(2026, 11, 20),
          closedAt: closed,
        );
        expect(c.isHiddenFromDonors(DateTime(2026, 11, 14, 15, 29)), isFalse);
        expect(c.isHiddenFromDonors(DateTime(2026, 11, 14, 15, 30)), isTrue);
      },
    );

    test('a running or coming campaign is never hidden', () {
      final now = DateTime(2026, 11, 14, 10);
      expect(
        _camp(
          'r',
          start: DateTime(2026, 11, 13),
          end: DateTime(2026, 11, 14),
        ).isHiddenFromDonors(now),
        isFalse,
      );
      expect(
        _camp(
          'u',
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 2),
        ).isHiddenFromDonors(now),
        isFalse,
      );
    });
  });

  group('the donor feed', () {
    late FakeFirebaseFirestore db;
    late FirestoreCampaignRepository repo;
    var now = DateTime(2026, 11, 14, 10);

    setUp(() {
      now = DateTime(2026, 11, 14, 10);
      db = FakeFirebaseFirestore();
      repo = FirestoreCampaignRepository(firestore: db);
    });

    test('leaves out what finished more than two days ago', () async {
      // Running, and over: ended yesterday, ended 5 days ago.
      await repo.add(
        _camp(
          'run',
          start: DateTime(2026, 11, 13),
          end: DateTime(2026, 11, 16),
        ),
      );
      await repo.add(
        _camp(
          'endedYesterday',
          start: DateTime(2026, 11, 11),
          end: DateTime(2026, 11, 13),
        ),
      );
      await repo.add(
        _camp(
          'endedLongAgo',
          start: DateTime(2026, 11, 7),
          end: DateTime(2026, 11, 9),
        ),
      );
      // Closed early: 1 day ago, and 3 days ago.
      await repo.add(
        _camp(
          'shutRecently',
          start: DateTime(2026, 11, 12),
          end: DateTime(2026, 11, 20),
        ),
      );
      await repo.close('shutRecently', DateTime(2026, 11, 13, 10));
      await repo.add(
        _camp(
          'shutLongAgo',
          start: DateTime(2026, 11, 8),
          end: DateTime(2026, 11, 20),
        ),
      );
      await repo.close('shutLongAgo', DateTime(2026, 11, 11, 9));

      final feed = CampaignFeed(repo, clock: () => now)..attach(_donor);
      await _settle();
      expect(feed.campaigns.map((c) => c.id).toSet(), {
        'run',
        'endedYesterday',
        'shutRecently',
      });
      feed.dispose();
    });

    test('a campaign leaves the list while the app stays open', () async {
      await repo.add(
        _camp(
          'over',
          start: DateTime(2026, 11, 11),
          end: DateTime(2026, 11, 13),
        ),
      );
      final feed = CampaignFeed(repo, clock: () => now)..attach(_donor);
      await _settle();
      expect(feed.campaigns.map((c) => c.id), ['over']);

      now = DateTime(2026, 11, 16); // two days after it finished
      expect(feed.campaigns, isEmpty);
      feed.dispose();
    });
  });

  group('removing a campaign (admin)', () {
    late FakeFirebaseFirestore db;
    late FirestoreCampaignRepository repo;
    final now = DateTime(2026, 11, 14, 10);

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreCampaignRepository(firestore: db);
    });

    Future<AdminProvider> adminWith(List<AdminCampaign> campaigns) async {
      for (final c in campaigns) {
        await repo.add(c);
      }
      final admin = AdminProvider(campaignRepository: repo, clock: () => now)
        ..connect();
      await _settle();
      return admin;
    }

    test(
      'removes an ended campaign and its joins, and keeps the rest',
      () async {
        final admin = await adminWith([
          _camp(
            'old',
            start: DateTime(2026, 11, 1),
            end: DateTime(2026, 11, 3),
          ),
          _camp(
            'run',
            start: DateTime(2026, 11, 13),
            end: DateTime(2026, 11, 20),
          ),
        ]);
        await repo.setChoice('old', 'donor-1', reminder: false, on: true);
        await repo.setChoice('old', 'donor-2', reminder: false, on: true);
        await repo.setChoice('run', 'donor-1', reminder: false, on: true);
        await _settle();

        admin.removeCampaign('old', by: 'Admin');
        await _settle();

        expect(admin.campaignById('old'), isNull);
        expect(admin.campaigns().map((c) => c.id), ['run']);
        expect(
          (await db.collection('campaigns').doc('old').get()).exists,
          isFalse,
        );
        final joins = await db.collection('campaignJoins').get();
        expect(joins.docs.map((d) => d.id), ['run_donor-1_joined']);
        admin.dispose();
      },
    );

    test('removes a campaign that was closed early', () async {
      await repo.add(
        _camp(
          'shut',
          start: DateTime(2026, 11, 12),
          end: DateTime(2026, 11, 20),
        ),
      );
      await repo.close('shut', DateTime(2026, 11, 13));
      final admin = await adminWith([]);
      admin.removeCampaign('shut', by: 'Admin');
      await _settle();
      expect((await db.collection('campaigns').get()).docs, isEmpty);
      admin.dispose();
    });

    test('a running or coming campaign must be closed first', () async {
      final admin = await adminWith([
        _camp(
          'run',
          start: DateTime(2026, 11, 13),
          end: DateTime(2026, 11, 20),
        ),
        _camp('soon', start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 2)),
      ]);
      expect(
        () => admin.removeCampaign('run', by: 'Admin'),
        throwsA(isA<StateError>()),
      );
      expect(
        () => admin.removeCampaign('soon', by: 'Admin'),
        throwsA(isA<StateError>()),
      );
      expect(
        () => admin.removeCampaign('nope', by: 'Admin'),
        throwsA(isA<ArgumentError>()),
      );
      expect((await db.collection('campaigns').get()).docs.length, 2);
      admin.dispose();
    });

    test('the removal goes in the activity list', () async {
      final admin = await adminWith([
        _camp('old', start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 3)),
      ]);
      admin.removeCampaign('old', by: 'Admin');
      expect(
        admin.recentActivity.first.message,
        'Campaign "Drive old" removed',
      );
      admin.dispose();
    });
  });
}
