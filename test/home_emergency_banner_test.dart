import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/home/screens/home_tab.dart';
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

final _posted = DateTime(2026, 12, 1, 9);

HospitalRequest _request(String id, {String type = 'O+'}) => HospitalRequest(
  id: id,
  hospitalId: 'h1',
  hospitalName: 'HKL',
  bloodGroup: type,
  donorsNeeded: 2,
  urgency: Urgency.today,
  postedAt: _posted,
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

const _banner = 'A patient needs your blood type urgently.';

void main() {
  late FirestoreRequestRepository repo;
  late DateTime now;

  setUp(() {
    repo = FirestoreRequestRepository(firestore: FakeFirebaseFirestore());
    now = _posted.add(const Duration(hours: 1));
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<EmergencyFeed> showHome(
    WidgetTester tester, {
    EmergencyFeed? feed,
  }) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthProvider();
    await tester.runAsync(auth.loginWithMockUser);
    final f = feed ?? EmergencyFeed(repo, clock: () => now)
      ..attach(_donor);
    await tester.runAsync(_settle);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider<EmergencyFeed>.value(value: f),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: HomeTab()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return f;
  }

  testWidgets('no live request: no emergency card on Home', (tester) async {
    final feed = await showHome(tester);
    expect(find.text(_banner), findsNothing);
    feed.dispose();
  });

  testWidgets('a live request the donor can help: the card shows', (
    tester,
  ) async {
    await tester.runAsync(() => repo.post(_request('r1')));
    final feed = await showHome(tester);
    expect(find.text(_banner), findsOneWidget);
    feed.dispose();
  });

  testWidgets('the card goes away once the request expires', (tester) async {
    await tester.runAsync(() => repo.post(_request('r1')));
    final feed = await showHome(tester);
    expect(find.text(_banner), findsOneWidget);

    now = _posted.add(const Duration(hours: 25)); // Today = 24 hours
    // Any redraw drops it, as when the donor comes back to Home.
    await tester.pumpWidget(const SizedBox());
    await showHome(tester, feed: feed);
    expect(find.text(_banner), findsNothing);
    feed.dispose();
  });

  testWidgets('a request for a type the donor cannot give: no card', (
    tester,
  ) async {
    // O+ blood cannot be given to an A- patient.
    await tester.runAsync(() => repo.post(_request('r1', type: 'A-')));
    final feed = await showHome(tester);
    expect(find.text(_banner), findsNothing);
    feed.dispose();
  });

  testWidgets('offline (no live feed): the sample card still shows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthProvider();
    await tester.runAsync(auth.loginWithMockUser);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: HomeTab()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_banner), findsOneWidget);
  });
}
