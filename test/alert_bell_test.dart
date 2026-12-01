import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/home/screens/home_screen.dart';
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

HospitalRequest _request(String id, String type, {DateTime? at}) =>
    HospitalRequest(
      id: id,
      hospitalId: 'new-hosp',
      hospitalName: 'Sunway Medical',
      bloodGroup: type,
      donorsNeeded: 2,
      urgency: Urgency.high,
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

  test('what was already there is unseen but gives no banner', () async {
    await repo.post(_request('old', 'O+'));
    final alerts = <String>[];
    feed.onNewRequest = (r) => alerts.add(r.id);
    feed.attach(_donor);
    await _settle();
    expect(feed.unseenCount, 1);
    expect(alerts, isEmpty);
  });

  test('a new request that fits gives a banner and a count', () async {
    final alerts = <String>[];
    feed.onNewRequest = (r) => alerts.add(r.id);
    feed.attach(_donor);
    await _settle();
    expect(feed.unseenCount, 0);

    await repo.post(_request('new', 'A+'));
    await _settle();
    expect(alerts, ['new']);
    expect(feed.unseenCount, 1);
  });

  test('a request this blood cannot help gives nothing', () async {
    final alerts = <String>[];
    feed.onNewRequest = (r) => alerts.add(r.id);
    feed.attach(_donor);
    await _settle();
    await repo.post(_request('no', 'B-')); // O+ cannot give to B-
    await _settle();
    expect(alerts, isEmpty);
    expect(feed.unseenCount, 0);
  });

  test('looking at the Emergency tab clears the count', () async {
    await repo.post(_request('a', 'O+'));
    feed.attach(_donor);
    await _settle();
    expect(feed.unseenCount, 1);
    feed.setViewing(true);
    expect(feed.unseenCount, 0);

    // While looking, a new one is seen at once and gives no banner.
    final alerts = <String>[];
    feed.onNewRequest = (r) => alerts.add(r.id);
    await repo.post(_request('b', 'O+'));
    await _settle();
    expect(feed.unseenCount, 0);
    expect(alerts, isEmpty);

    feed.setViewing(false);
    await repo.post(_request('c', 'O+'));
    await _settle();
    expect(feed.unseenCount, 1);
    expect(alerts, ['c']);
  });

  test('answering a request takes it off the count', () async {
    await repo.post(_request('a', 'O+'));
    feed.attach(_donor);
    await _settle();
    expect(feed.unseenCount, 1);
    await feed.donate(feed.current!);
    await _settle();
    expect(feed.unseenCount, 0);
  });

  test('a closed request leaves the count', () async {
    final r = _request('a', 'O+');
    await repo.post(r);
    feed.attach(_donor);
    await _settle();
    await repo.close(r, DateTime(2026, 11, 14, 10));
    await _settle();
    expect(feed.unseenCount, 0);
  });

  testWidgets('Home shows the bell and a banner, and View opens the tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider();
    await auth.loginWithMockUser(); // an O+ donor
    feed.attach(auth.user);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<EmergencyFeed>.value(value: feed),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);

    await tester.runAsync(() async {
      await repo.post(_request('x', 'O+', at: DateTime.now()));
      await _settle();
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.textContaining('Emergency: O+ blood needed at Sunway Medical'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500)); // banner slides in
    await tester.tap(find.text('View'));
    await tester.pump(const Duration(milliseconds: 300));
    // On the Emergency tab the request is on screen and the bell is gone.
    expect(find.text('O+ blood needed'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  test('focus picks which request the Emergency tab shows', () async {
    await repo.post(_request('old', 'O+', at: DateTime(2026, 11, 14, 8)));
    await repo.post(_request('new', 'A+', at: DateTime(2026, 11, 14, 9)));
    feed.attach(_donor);
    await _settle();
    expect(feed.current!.id, 'new'); // newest by default
    expect(feed.alerts.map((r) => r.id), ['new', 'old']);
    feed.focus('old');
    expect(feed.current!.id, 'old');
    expect(feed.unseenCount, 2);
    feed.markAllSeen();
    expect(feed.unseenCount, 0);
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthProvider();
    await auth.loginWithMockUser(); // an O+ donor
    feed.attach(auth.user);
    await tester.runAsync(_settle);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<EmergencyFeed>.value(value: feed),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the bell drops down the alerts, and a pick opens that one', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await repo.post(
        _request(
          'old',
          'O+',
          at: DateTime.now().subtract(const Duration(minutes: 30)),
        ),
      );
      await repo.post(_request('new', 'A+', at: DateTime.now()));
    });
    await pumpHome(tester);
    // The red count on the bell and on the Emergency tab.
    expect(find.text('2'), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.notifications_active_outlined));
    await tester.pump(
      const Duration(milliseconds: 400),
    ); // the LIVE dot never stops
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('2 new'), findsOneWidget);
    expect(find.text('A+ blood needed'), findsOneWidget);
    expect(find.text('O+ blood needed'), findsOneWidget);
    expect(find.textContaining('Sunway Medical'), findsNWidgets(2));
    // Opening the list counts as seeing them: the count is gone.
    expect(feed.unseenCount, 0);

    // Still on Home: the bell did not jump to the Emergency tab.
    await tester.tap(find.text('O+ blood needed'));
    await tester.pump(
      const Duration(milliseconds: 400),
    ); // the LIVE dot never stops
    expect(find.text('Alerts'), findsNothing);
    // The Emergency tab shows the one picked, not the newest.
    expect(find.text('O+ blood needed'), findsOneWidget);
    expect(find.text('A+ blood needed'), findsNothing);
    expect(find.text('I Will Donate'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with nothing open, the list says so and closes', (tester) async {
    await pumpHome(tester);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    await tester.tap(find.byIcon(Icons.notifications_none));
    await tester.pumpAndSettle();
    expect(find.text('No alerts right now'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('No alerts right now'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
