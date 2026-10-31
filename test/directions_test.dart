import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:blood_connect/core/services/location_service.dart';
import 'package:blood_connect/core/services/routing_service.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/map/navigation_progress.dart';
import 'package:blood_connect/features/map/screens/directions_screen.dart';

/// A small OSRM reply: east along Jalan A, turn left, north up Jalan B.
final _osrmJson = jsonEncode({
  'code': 'Ok',
  'routes': [
    {
      'distance': 2220.0,
      'duration': 300.0,
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          [101.7000, 3.1400],
          [101.7100, 3.1400],
          [101.7100, 3.1500],
        ],
      },
      'legs': [
        {
          'summary': 'Jalan A, Jalan B',
          'steps': [
            {
              'distance': 1110.0,
              'name': 'Jalan A',
              'maneuver': {
                'type': 'depart',
                'location': [101.7000, 3.1400]
              },
            },
            {
              'distance': 1110.0,
              'name': 'Jalan B',
              'maneuver': {
                'type': 'turn',
                'modifier': 'left',
                'location': [101.7100, 3.1400]
              },
            },
            {
              'distance': 0.0,
              'name': 'Jalan B',
              'maneuver': {
                'type': 'arrive',
                'location': [101.7100, 3.1500]
              },
            },
          ],
        },
      ],
    },
  ],
});

Position _pos(double lat, double lng) => Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime(2026),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

class FakeLocation extends LocationService {
  final moves = StreamController<Position>();

  @override
  Future<LocationAccess> check() async => LocationAccess.granted;

  @override
  Future<Position> currentPosition() async => _pos(3.1400, 101.7000);

  @override
  Stream<Position> positionStream() => moves.stream;
}

class FakeRouting extends RoutingService {
  int calls = 0;

  @override
  Future<List<RouteResult>> route(LatLng from, LatLng to) async {
    calls++;
    return RoutingService.parse(_osrmJson);
  }
}

void main() {
  group('RoutingService.parse', () {
    test('reads the line, totals and steps', () {
      final r = RoutingService.parse(_osrmJson).single;
      expect(r.points, hasLength(3));
      expect(r.points.first, const LatLng(3.1400, 101.7000));
      expect(r.durationS, 300);
      expect(r.summary, 'Jalan A, Jalan B');
      expect(r.steps.map((s) => s.instruction), [
        'Start on Jalan A',
        'Turn left onto Jalan B',
        'Arrive at your destination',
      ]);
    });

    test('no route is a clear error', () {
      expect(
        () => RoutingService.parse('{"code":"NoRoute","routes":[]}'),
        throwsA(isA<RoutingException>()),
      );
    });

    test('roundabout and U-turn wording', () {
      const at = LatLng(0, 0);
      expect(
        const RouteStep(
                type: 'roundabout',
                modifier: 'right',
                road: 'Jalan C',
                exit: 2,
                distanceM: 0,
                location: at)
            .instruction,
        'At the roundabout, take exit 2 onto Jalan C',
      );
      expect(
        const RouteStep(
                type: 'turn',
                modifier: 'uturn',
                road: '',
                distanceM: 0,
                location: at)
            .instruction,
        'Make a U-turn',
      );
    });
  });

  group('NavigationProgress', () {
    final route = RoutingService.parse(_osrmJson).single;

    test('at the start, the next turn is the left onto Jalan B', () {
      final snap = NavigationProgress(route).update(const LatLng(3.1400, 101.7000));
      expect(snap.next!.instruction, 'Turn left onto Jalan B');
      expect(snap.toNextM, closeTo(1110, 15));
      expect(snap.offRouteM, lessThan(1));
      expect(snap.arrived, isFalse);
    });

    test('after the turn, the next step is arriving', () {
      final snap = NavigationProgress(route).update(const LatLng(3.1450, 101.7100));
      expect(snap.next!.type, 'arrive');
      expect(snap.remainingM, closeTo(555, 15));
    });

    test('far from the line counts as off route', () {
      final snap = NavigationProgress(route).update(const LatLng(3.1300, 101.7050));
      expect(snap.offRouteM, greaterThan(1000));
    });

    test('at the end counts as arrived', () {
      final snap = NavigationProgress(route).update(const LatLng(3.1500, 101.7100));
      expect(snap.arrived, isTrue);
    });
  });

  testWidgets('route sheet drags down to show more map', (tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: DirectionsScreen(
        service: FakeLocation(),
        routing: FakeRouting(),
        showMap: false,
      ),
    ));
    await tester.pumpAndSettle();

    final handle = find.byKey(const Key('directions-sheet-handle'));
    final start = tester.getTopLeft(handle).dy;

    await tester.drag(handle, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(handle).dy, greaterThan(start));

    await tester.drag(handle, const Offset(0, -1400));
    await tester.pumpAndSettle();
    // Can't go higher than where it started.
    expect(tester.getTopLeft(handle).dy, moreOrLessEquals(start, epsilon: 1));
  });

  testWidgets('pulling up moves the whole sheet, and stops at its content',
      (tester) async {
    // A normal phone, where the sheet's content is taller than its start size.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: DirectionsScreen(
        service: FakeLocation(),
        routing: FakeRouting(),
        showMap: false,
      ),
    ));
    await tester.pumpAndSettle();

    final handle = find.byKey(const Key('directions-sheet-handle'));
    final start = tester.getTopLeft(handle).dy;

    await tester.drag(handle, const Offset(0, -1400));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(handle).dy;
    // The sheet itself went up, with the grab bar still at its top edge,
    // not scrolled away inside a sheet that stayed put.
    final sheetTop = tester
        .getTopLeft(find.ancestor(of: handle, matching: find.byType(Material)).first)
        .dy;
    expect(top, lessThan(start - 20));
    expect(top - sheetTop, moreOrLessEquals(0, epsilon: 1));
    // Everything in the sheet shows, so nothing is cut off at the bottom.
    expect(tester.getBottomLeft(find.text('Open in another maps app')).dy,
        lessThanOrEqualTo(640));

    // It stops there: no empty space under the content.
    await tester.drag(handle, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(handle).dy, moreOrLessEquals(top, epsilon: 1));
    expect(tester.takeException(), isNull);
  });

  group('leaving while driving goes back to the screen that opened it', () {
    Future<void> openAndStart(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DirectionsScreen(
                      centreId: 'hkl',
                      service: FakeLocation(),
                      routing: FakeRouting(),
                      showMap: false,
                    ),
                  ),
                ),
                child: const Text('Nearby Centres'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Nearby Centres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Navigation'));
      await tester.pumpAndSettle();
      expect(find.text('End'), findsOneWidget);
    }

    testWidgets('End button', (tester) async {
      await openAndStart(tester);
      await tester.tap(find.text('End'));
      await tester.pumpAndSettle();
      expect(find.byType(DirectionsScreen), findsNothing);
      expect(find.text('Nearby Centres'), findsOneWidget);
    });

    testWidgets('phone back button', (tester) async {
      await openAndStart(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(DirectionsScreen), findsNothing);
      expect(find.text('Nearby Centres'), findsOneWidget);
    });
  });

  testWidgets('plans a route, guides turn by turn, then arrives',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final location = FakeLocation();
    final routing = FakeRouting();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: DirectionsScreen(
        centreId: 'hkl',
        service: location,
        routing: routing,
        showMap: false,
      ),
    ));
    await tester.pumpAndSettle();

    // Preview: our own route, with Google/Waze only as a backup.
    expect(find.text('Fastest route'), findsOneWidget);
    expect(find.text('5 min'), findsOneWidget);
    expect(find.text('Open in another maps app'), findsOneWidget);

    await tester.tap(find.text('Start Navigation'));
    await tester.pumpAndSettle();

    // Turn-by-turn banner.
    expect(find.text('Turn left onto Jalan B'), findsOneWidget);
    expect(find.text('End'), findsOneWidget);

    // Drive to the end.
    location.moves.add(_pos(3.1500, 101.7100));
    await tester.pumpAndSettle();
    expect(find.text("You've arrived"), findsOneWidget);
    expect(routing.calls, 1);
  });
}
