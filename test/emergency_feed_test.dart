import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/emergency/screens/emergency_screen.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';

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

HospitalRequest _request(
  String id,
  String type, {
  String hospital = 'new-hosp',
  DateTime? at,
}) => HospitalRequest(
  id: id,
  hospitalId: hospital,
  hospitalName: 'Sunway Medical',
  bloodGroup: type,
  donorsNeeded: 3,
  urgency: Urgency.high,
  note: 'Surgery tonight',
  postedAt: at ?? DateTime(2026, 11, 14, 9),
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  late FakeFirebaseFirestore db;
  late FirestoreRequestRepository repo;
  late EmergencyFeed feed;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreRequestRepository(firestore: db);
    feed = EmergencyFeed(repo, clock: () => DateTime(2026, 11, 14, 10));
  });

  tearDown(() => feed.dispose());

  test('shows the newest open request this blood type can help', () async {
    await repo.post(_request('old', 'O+', at: DateTime(2026, 11, 14, 8)));
    await repo.post(_request('new', 'A+', at: DateTime(2026, 11, 14, 9)));
    await repo.post(_request('match', 'AB+', at: DateTime(2026, 11, 14, 7)));
    final closed = _request('closed', 'O+', at: DateTime(2026, 11, 14, 9, 30));
    await repo.post(closed);
    await repo.close(closed, DateTime(2026, 11, 14, 9, 45));

    feed.attach(_donor);
    await _settle();
    // O+ can give to A+ (newest open one); the closed one is skipped.
    expect(feed.current!.id, 'new');
  });

  test('donate saves one answer, and cancel pulls out', () async {
    final r = _request('r1', 'O+');
    await repo.post(r);
    feed.attach(_donor);
    await _settle();

    expect(await feed.donate(feed.current!), true);
    await _settle();
    final doc = await db.collection('responses').doc('r1_donor-1').get();
    expect(doc['status'], 'onTheWay');
    expect(doc['donorName'], 'Ali');
    expect(feed.myResponse(feed.current!)!.status, ResponseStatus.onTheWay);

    expect(await feed.cancel(feed.current!), true);
    await _settle();
    expect(feed.myResponse(feed.current!)!.status, ResponseStatus.cancelled);
  });

  test('staff accounts see nothing', () async {
    await repo.post(_request('r1', 'O+'));
    feed.attach(_donor.copyWith(role: 'healthcare'));
    await _settle();
    expect(feed.current, isNull);
    expect(feed.loaded, false);
  });

  testWidgets('screen: empty, then a real request, then answered', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    feed.attach(_donor);
    await tester.pumpWidget(
      ChangeNotifierProvider<EmergencyFeed>.value(
        value: feed,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EmergencyScreen(showMap: false),
        ),
      ),
    );
    await tester.runAsync(_settle);
    await tester.pump();
    expect(find.text('No emergencies right now'), findsOneWidget);
    expect(find.text('I Will Donate'), findsNothing);

    await tester.runAsync(() async {
      await repo.post(_request('r1', 'O+'));
      await _settle();
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('O+ blood needed'), findsOneWidget);
    expect(find.text('Sunway Medical'), findsOneWidget);
    expect(find.text('3 donors needed'), findsOneWidget);
    expect(find.text('I Will Donate'), findsOneWidget);

    await tester.runAsync(() => feed.donate(feed.current!));
    await tester.runAsync(_settle);
    await tester.pump();
    expect(find.text('You have confirmed your donation'), findsOneWidget);
    expect(find.text('I Will Donate'), findsNothing);
    expect(find.text('Cancel My Response'), findsOneWidget);

    // Cancelling is worded formally, and the button goes away.
    await tester.runAsync(() => feed.cancel(feed.current!));
    await tester.runAsync(_settle);
    await tester.pump();
    expect(find.text('You have cancelled your response'), findsOneWidget);
    expect(find.text('Cancel My Response'), findsNothing);
    expect(find.textContaining("can't make it"), findsNothing);
    expect(find.textContaining('pulled out'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
