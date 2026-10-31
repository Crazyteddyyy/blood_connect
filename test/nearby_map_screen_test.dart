import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:blood_connect/core/services/location_service.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/map/centre_model.dart';
import 'package:blood_connect/features/map/screens/nearby_map_screen.dart';

/// Fake location service: no real GPS or system prompts in tests.
class FakeLocation extends LocationService {
  LocationAccess access;
  final LocationAccess afterRequest;
  int settingsOpened = 0;

  FakeLocation(this.access, {this.afterRequest = LocationAccess.granted});

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async => access = afterRequest;

  @override
  Future<Position> currentPosition() async => Position(
        // Bukit Bintang, KL
        latitude: 3.1466,
        longitude: 101.7113,
        timestamp: DateTime(2026),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );

  @override
  Future<bool> openAppSettings() async {
    settingsOpened++;
    return true;
  }
}

void main() {
  Future<void> pump(WidgetTester tester, FakeLocation fake) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: NearbyMapScreen(service: fake, showMap: false),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('asks for location before showing the map', (tester) async {
    final fake = FakeLocation(LocationAccess.denied);
    await pump(tester, fake);
    expect(find.text('Allow location access'), findsOneWidget);
    expect(find.text(CentreModel.mock.first.name), findsNothing);

    await tester.tap(find.text('Allow Location Access'));
    await tester.pumpAndSettle();

    // Granted: centre list shows, nearest first, with distances.
    expect(find.text('Allow location access'), findsNothing);
    expect(find.textContaining('km away'), findsWidgets);
    final first = tester.getTopLeft(find.text('Pusat Darah Negara')).dy;
    final far = tester.getTopLeft(find.text('Hospital Sungai Buloh')).dy;
    expect(first, lessThan(far));
  });

  testWidgets('centre list sheet drags up and down', (tester) async {
    await pump(tester, FakeLocation(LocationAccess.granted));
    final handle = find.text('5 centres nearby');
    final start = tester.getTopLeft(handle).dy;

    // Pull down: the sheet shrinks, the map gets bigger.
    await tester.drag(handle, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(handle).dy, greaterThan(start));

    // Push up: the sheet covers most of the screen.
    await tester.drag(handle, const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(handle).dy, lessThan(start));
  });

  testWidgets('blocked for good sends user to Settings', (tester) async {
    final fake = FakeLocation(LocationAccess.deniedForever);
    await pump(tester, fake);
    expect(find.text('Location access is blocked'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();
    expect(fake.settingsOpened, 1);
  });
}
