import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/services/cover_photo_picker.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/admin/firestore_campaign_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/campaigns/campaign_model.dart';
import 'package:blood_connect/web/admin/new_campaign_dialog.dart';

/// A 1x1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakePicker extends CoverPhotoPicker {
  final Uint8List? bytes;
  const _FakePicker(this.bytes);

  @override
  Future<Uint8List?> pick() async => bytes;
}

void main() {
  test('a cover photo is saved with the campaign and read back', () async {
    final db = FakeFirebaseFirestore();
    final repo = FirestoreCampaignRepository(firestore: db);
    final photo = base64Encode(_png);
    await repo.add(
      AdminCampaign(
        id: 'c1',
        title: 'Drive',
        location: 'KLCC',
        startDate: DateTime(2026, 11, 14),
        endDate: DateTime(2026, 11, 14),
        coverPhoto: photo,
      ),
    );
    final doc = await db.collection('campaigns').doc('c1').get();
    expect(doc['coverPhoto'], photo);

    final back = (await repo.watch().first).single;
    expect(back.coverPhoto, photo);
    final model = CampaignModel.fromAdmin(back, DateTime(2026, 11, 14));
    expect(model.coverBytes, _png);
  });

  test('a campaign with no photo writes no photo field', () async {
    final db = FakeFirebaseFirestore();
    final repo = FirestoreCampaignRepository(firestore: db);
    await repo.add(
      AdminCampaign(
        id: 'c1',
        title: 'Drive',
        location: 'KLCC',
        startDate: DateTime(2026, 11, 14),
        endDate: DateTime(2026, 11, 14),
      ),
    );
    final doc = await db.collection('campaigns').doc('c1').get();
    expect(doc.data()!.containsKey('coverPhoto'), false);
    expect(
      CampaignModel.fromAdmin(
        (await repo.watch().first).single,
        DateTime(2026, 11, 14),
      ).coverBytes,
      isNull,
    );
  });

  test('the admin provider refuses a photo that is too big', () {
    final admin = AdminProvider(clock: () => DateTime(2026, 11, 14));
    expect(
      admin.validateCampaign(
        title: 'Drive',
        location: 'KLCC',
        startDate: DateTime(2026, 11, 15),
        endDate: DateTime(2026, 11, 15),
        coverPhoto: 'x' * (AdminCampaign.maxCoverPhotoLength + 1),
      ),
      'The photo is too big. Pick a smaller one.',
    );
  });

  Widget host(CoverPhotoPicker picker, AdminProvider admin) => MultiProvider(
    providers: [
      ChangeNotifierProvider<AdminProvider>.value(value: admin),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: NewCampaignDialog(picker: picker)),
    ),
  );

  testWidgets('dialog: choose a photo, see it, remove it, publish with it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final admin = AdminProvider(clock: () => DateTime(2026, 11, 14));
    await tester.pumpWidget(host(_FakePicker(_png), admin));
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.text('Choose photo'));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Change photo'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pump();
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.text('Choose photo'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), 'Photo Drive');
    await tester.enterText(find.byType(TextField).at(1), 'KLCC');
    await tester.tap(find.text('Publish'));
    await tester.pump();
    final c = admin.campaigns().firstWhere((x) => x.title == 'Photo Drive');
    expect(c.coverPhoto, base64Encode(_png));
  });

  testWidgets('dialog: a photo that is too big is refused', (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final big = Uint8List(CoverPhotoPicker.maxBytes + 1);
    final admin = AdminProvider(clock: () => DateTime(2026, 11, 14));
    await tester.pumpWidget(host(_FakePicker(big), admin));
    await tester.tap(find.text('Choose photo'));
    await tester.pump();
    expect(
      find.text('The photo is too big. Pick a smaller one.'),
      findsOneWidget,
    );
    expect(find.byType(Image), findsNothing);
  });
}
