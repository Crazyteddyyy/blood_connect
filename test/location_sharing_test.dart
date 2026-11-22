import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/services/location_service.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/hospital/donor_directory_entry.dart';
import 'package:blood_connect/data/hospital/firestore_donor_directory.dart';
import 'package:blood_connect/data/hospital/firestore_donor_location_repository.dart';
import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/emergency/screens/emergency_screen.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/features/profile/location_sharing.dart';
import 'package:blood_connect/features/profile/screens/profile_screen.dart';

const _donor = UserModel(
  id: 'donor-1',
  name: 'Ali Wong',
  email: 'ali@x.com',
  phone: '1',
  icNumber: '',
  bloodGroup: 'O+',
  dateOfBirth: '2000-01-01',
  role: 'donor',
);

// Hospital Kuala Lumpur is on our map. The donor stands 1 km or so away.
const _hereLat = 3.1700;
const _hereLng = 101.7000;

/// A phone whose location is whatever the test says.
class _FakeLocation extends LocationService {
  _FakeLocation({this.access = LocationAccess.granted});

  LocationAccess access;
  int asked = 0;

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    asked++;
    return access;
  }

  @override
  Future<Position> currentPosition() async => Position(
    latitude: _hereLat,
    longitude: _hereLng,
    timestamp: DateTime(2026, 11, 20),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  late FakeFirebaseFirestore db;
  late FirestoreDonorLocationRepository repo;

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = FirestoreDonorLocationRepository(firestore: db);
    await db.collection('donorDirectory').doc('donor-1').set({
      'name': 'Ali W.',
      'bloodGroup': 'O+',
      'isActive': true,
    });
  });

  test('sharing is off until the donor switches it on', () async {
    final s = LocationSharing(repo, service: _FakeLocation())..attach(_donor);
    await _settle();
    expect(s.enabled, false);
    expect(s.position, isNull);
    s.dispose();
  });

  test('switching on saves the area rounded to about 1 km', () async {
    final service = _FakeLocation();
    final s = LocationSharing(repo, service: service)..attach(_donor);
    expect(await s.setEnabled(true), true);
    expect(service.asked, 1);
    expect(s.enabled, true);

    final doc = (await db.collection('donorDirectory').doc('donor-1').get())
        .data()!;
    expect(doc['lat'], 3.17);
    expect(doc['lng'], 101.7);
    // The exact spot stays on the phone, and nothing private leaks in.
    expect(doc.keys.toSet(), {
      'name',
      'bloodGroup',
      'isActive',
      'lat',
      'lng',
      'locationAt',
    });
    expect(s.position, (lat: _hereLat, lng: _hereLng));
    s.dispose();
  });

  test('rounding keeps about 1 km of room', () {
    expect(LocationSharing.round(3.17149), 3.17);
    expect(LocationSharing.round(101.70951), 101.71);
  });

  test('switching off removes the area', () async {
    final s = LocationSharing(repo, service: _FakeLocation())..attach(_donor);
    await s.setEnabled(true);
    expect(await s.setEnabled(false), true);
    final doc = (await db.collection('donorDirectory').doc('donor-1').get())
        .data()!;
    expect(doc.containsKey('lat'), false);
    expect(doc.containsKey('lng'), false);
    expect(s.enabled, false);
    expect(s.position, isNull);
    s.dispose();
  });

  test('a refused permission leaves it off and says why', () async {
    final s = LocationSharing(
      repo,
      service: _FakeLocation(access: LocationAccess.deniedForever),
    )..attach(_donor);
    expect(await s.setEnabled(true), false);
    expect(s.enabled, false);
    expect(s.problem, LocationAccess.deniedForever);
    final doc = (await db.collection('donorDirectory').doc('donor-1').get())
        .data()!;
    expect(doc.containsKey('lat'), false);
    s.dispose();
  });

  test('a donor who shared before is restored, without asking again', () async {
    await repo.save('donor-1', 3.17, 101.7);
    final service = _FakeLocation();
    final s = LocationSharing(repo, service: service)..attach(_donor);
    await _settle();
    expect(s.enabled, true);
    expect(service.asked, 0); // only the switch asks
    expect(s.position, isNotNull);
    s.dispose();
  });

  test('distance to a place, one decimal, never 0 once known', () async {
    final s = LocationSharing(repo, service: _FakeLocation())..attach(_donor);
    expect(s.distanceKmTo(3.1569, 101.7123), isNull); // position not known yet
    await s.setEnabled(true);
    final km = s.distanceKmTo(3.1569, 101.7123)!;
    expect(km, greaterThan(1));
    expect(km, lessThan(3));
    expect(s.distanceKmTo(_hereLat, _hereLng), 0.1);
    s.dispose();
  });

  test('a hospital sees distance only for donors who shared', () async {
    await db.collection('donorDirectory').doc('near').set({
      'name': 'Near N.',
      'bloodGroup': 'O+',
      'isActive': true,
      'lat': 3.17,
      'lng': 101.7,
    });
    await db.collection('donorDirectory').doc('far').set({
      'name': 'Far F.',
      'bloodGroup': 'O+',
      'isActive': true,
      'lat': 3.30,
      'lng': 101.9,
    });
    // Ali (donor-1) shares nothing.
    final p = HospitalProvider(
      hospitalId: 'hkl', // on our map
      donorDirectory: FirestoreDonorDirectory(firestore: db),
    )..connect();
    await _settle();

    final byName = {
      for (final d in p.matchingDonors('O+', maxKm: 100)) d.name: d,
    };
    expect(byName['Near N.']!.distanceKm, greaterThan(0));
    expect(
      byName['Near N.']!.distanceKm,
      lessThan(byName['Far F.']!.distanceKm),
    );
    expect(byName['Ali W.']!.distanceKm, 0); // unknown
    expect(p.hasDistances, true);

    // A 10 km search keeps the near donor and drops the far one.
    final names = p.matchingDonors('O+', maxKm: 10).map((d) => d.name);
    expect(names, contains('Near N.'));
    expect(names, isNot(contains('Far F.')));
    // Nearest first.
    expect(p.matchingDonors('O+', maxKm: 100).first.name, isNot('Far F.'));
    p.dispose();
  });

  test('a hospital that is not on our map shows no distance', () async {
    await db.collection('donorDirectory').doc('near').set({
      'name': 'Near N.',
      'bloodGroup': 'O+',
      'isActive': true,
      'lat': 3.17,
      'lng': 101.7,
    });
    final p = HospitalProvider(
      hospitalId: 'brand-new-hospital',
      donorDirectory: FirestoreDonorDirectory(firestore: db),
    )..connect();
    await _settle();
    expect(p.hasDistances, false);
    expect(p.matchingDonors('O+').every((d) => d.distanceKm == 0), true);
    p.dispose();
  });

  test('the public record keeps no donation or private fields', () {
    expect(DonorDirectoryEntry.signUpFields, [
      'name',
      'bloodGroup',
      'isActive',
    ]);
  });

  testWidgets('Profile switch asks, shares and shows the area note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await db.collection('donorDirectory').doc('dev-001').set(
        {'name': 'Jayson W.', 'bloodGroup': 'O+', 'isActive': true});
    final auth = AuthProvider();
    await auth.loginWithMockUser();
    final sharing = LocationSharing(repo, service: _FakeLocation());
    sharing.attach(auth.user);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<LocationSharing>.value(value: sharing),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
      ),
    );
    await tester.pump();
    expect(find.textContaining('never your exact spot'), findsOneWidget);
    expect(sharing.enabled, false);
    expect(find.textContaining("can't find requests near you"), findsOneWidget);

    await tester.ensureVisible(find.text('Location Sharing'));
    await tester.tap(find.text('Location Sharing'));
    await tester.runAsync(_settle);
    await tester.pump(const Duration(milliseconds: 200));
    expect(sharing.enabled, true);
    expect(find.textContaining("can't find requests near you"), findsNothing);

    await tester.pumpWidget(const SizedBox());
    sharing.dispose();
  });

  testWidgets('Emergency tab shows the distance once the donor shares', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final requests = FirestoreRequestRepository(firestore: db);
    await requests.post(
      HospitalRequest(
        id: 'r1',
        hospitalId: 'hkl',
        hospitalName: 'Hospital Kuala Lumpur',
        bloodGroup: 'O+',
        donorsNeeded: 2,
        urgency: Urgency.high,
        postedAt: DateTime.now(),
      ),
    );
    final feed = EmergencyFeed(requests)..attach(_donor);
    final sharing = LocationSharing(repo, service: _FakeLocation())
      ..attach(_donor);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EmergencyFeed>.value(value: feed),
          ChangeNotifierProvider<LocationSharing>.value(value: sharing),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EmergencyScreen(showMap: false),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Away'), findsNothing); // not shared yet

    await tester.runAsync(() => sharing.setEnabled(true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Away'), findsOneWidget);
    expect(find.text('Drive'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    feed.dispose();
    sharing.dispose();
  });
}
