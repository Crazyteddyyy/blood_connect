import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/admin/firestore_campaign_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/campaigns/campaign_feed.dart';
import 'package:blood_connect/features/campaigns/campaign_model.dart';
import 'package:blood_connect/features/campaigns/screens/campaigns_screen.dart';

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

final _now = DateTime(2026, 11, 14, 10);

AdminCampaign _camp(String id, {int startOffset = 0, DateTime? closedAt}) =>
    AdminCampaign(
      id: id,
      title: 'Drive $id',
      location: 'KLCC',
      description: 'Come',
      startDate: DateTime(2026, 11, 14 + startOffset),
      endDate: DateTime(2026, 11, 16 + startOffset),
      bloodGroups: const ['O+'],
      closedAt: closedAt,
    );

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreCampaignRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreCampaignRepository(firestore: db);
    CampaignModel.joined.value = {};
    CampaignModel.reminders.value = {};
  });

  test('add writes exactly the allowed fields', () async {
    await repo.add(_camp('c1'));
    final doc = await db.collection('campaigns').doc('c1').get();
    expect(
      doc.data()!.keys.toSet(),
      FirestoreCampaignRepository.campaignFields.toSet(),
    );
    expect((await repo.watch().first).single.title, 'Drive c1');
  });

  test(
    'joins write the allowed fields; counts and choices read them',
    () async {
      await repo.add(_camp('c1'));
      await repo.setChoice('c1', 'donor-1', reminder: false, on: true);
      await repo.setChoice('c1', 'donor-2', reminder: false, on: true);
      await repo.setChoice('c1', 'donor-1', reminder: true, on: true);

      final doc = await db
          .collection('campaignJoins')
          .doc('c1_donor-1_joined')
          .get();
      expect(
        doc.data()!.keys.toSet(),
        FirestoreCampaignRepository.joinFields.toSet(),
      );

      expect(await repo.watchJoinCounts().first, {'c1': 2});
      final mine = await repo.watchChoices('donor-1').first;
      expect(mine.joined, {'c1'});
      expect(mine.reminders, {'c1'});

      await repo.setChoice('c1', 'donor-1', reminder: false, on: false);
      expect(await repo.watchJoinCounts().first, {'c1': 1});
    },
  );

  test('admin provider publishes, counts joins and closes', () async {
    final admin = AdminProvider(campaignRepository: repo, clock: () => _now)
      ..connect();
    expect(admin.campaigns(), isEmpty);

    final c = admin.createCampaign(
      title: 'Drive',
      location: 'KLCC',
      startDate: DateTime(2026, 11, 14),
      endDate: DateTime(2026, 11, 15),
      by: 'Admin',
    );
    await _settle();
    expect(
      (await db.collection('campaigns').doc(c.id).get())['title'],
      'Drive',
    );

    await repo.setChoice(c.id, 'donor-1', reminder: false, on: true);
    await _settle();
    expect(admin.campaignById(c.id)!.joinedCount, 1);

    admin.closeCampaign(c.id, by: 'Admin');
    await _settle();
    expect(
      (await db.collection('campaigns').doc(c.id).get())['closedAt'],
      isNotNull,
    );
    admin.dispose();
  });

  test('feed maps status and keeps the join notifiers in step', () async {
    await repo.add(_camp('open'));
    await repo.add(_camp('soon', startOffset: 5));
    await repo.add(_camp('shut'));
    await repo.close('shut', DateTime(2026, 11, 13));
    final feed = CampaignFeed(repo, clock: () => _now)..attach(_donor);
    await _settle();

    final byId = {for (final c in feed.campaigns) c.id: c};
    expect(byId['open']!.status, CampaignStatus.open);
    expect(byId['soon']!.status, CampaignStatus.upcoming);
    expect(byId['shut']!.status, CampaignStatus.closed);
    expect(byId['open']!.showJoinedCount, false);
    // Closed campaigns go last.
    expect(feed.campaigns.last.id, 'shut');

    expect(await feed.toggle(byId['open']!), true);
    expect(CampaignModel.joined.value, {'open'});
    await _settle();
    expect(
      (await db.collection('campaignJoins').doc('open_donor-1_joined').get())
          .exists,
      true,
    );

    expect(await feed.toggle(byId['soon']!), true);
    expect(CampaignModel.reminders.value, {'soon'});

    expect(await feed.toggle(byId['open']!), true);
    expect(CampaignModel.joined.value, isEmpty);
    feed.dispose();
  });

  testWidgets('phone Campaigns screen lists the real campaigns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final feed = CampaignFeed(repo, clock: () => _now)..attach(_donor);
    await tester.pumpWidget(
      ChangeNotifierProvider<CampaignFeed>.value(
        value: feed,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CampaignsScreen(),
        ),
      ),
    );
    await tester.runAsync(_settle);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('No campaigns nearby'), findsOneWidget);

    await tester.runAsync(() async {
      await repo.add(_camp('c1'));
      await _settle();
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('No campaigns nearby'), findsNothing);
    expect(find.textContaining('Drive c1'), findsWidgets);
    expect(find.text('Join'), findsOneWidget);
    expect(find.textContaining('joined'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    feed.dispose();
  });
}
