import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../../core/services/routing_service.dart';

/// Where the driver is on the route right now.
class NavSnapshot {
  /// How far the driver is from the route line, in metres.
  final double offRouteM;

  /// Road distance left to the destination, in metres.
  final double remainingM;

  /// Time left, scaled from the route's total time.
  final double remainingS;

  /// The next turn, and the one after it.
  final RouteStep? next;
  final RouteStep? after;

  /// Road distance to [next], in metres.
  final double toNextM;

  final bool arrived;

  const NavSnapshot({
    required this.offRouteM,
    required this.remainingM,
    required this.remainingS,
    required this.next,
    required this.after,
    required this.toNextM,
    required this.arrived,
  });
}

/// Tracks the driver along one route. Pure maths, no Flutter, easy to test.
class NavigationProgress {
  final RouteResult route;

  /// Metres from the start to each point on the line.
  late final List<double> _along;

  /// Metres from the start to each step's turn.
  late final List<double> _stepAlong;

  static const _distance = Distance();

  /// Closer than this to the end counts as arrived.
  static const arriveWithinM = 30.0;

  NavigationProgress(this.route) {
    final pts = route.points;
    _along = List.filled(pts.length, 0);
    for (var i = 1; i < pts.length; i++) {
      _along[i] = _along[i - 1] + _distance(pts[i - 1], pts[i]);
    }
    _stepAlong = [for (final s in route.steps) _along[_nearestPoint(s.location)]];
  }

  double get totalM => _along.isEmpty ? 0 : _along.last;

  NavSnapshot update(LatLng me) {
    final (offRoute, along) = _project(me);
    final remaining = math.max(0.0, totalM - along);
    final arrived = remaining < arriveWithinM ||
        (route.points.isNotEmpty &&
            _distance(me, route.points.last) < arriveWithinM);

    // Step 0 is "depart". The next turn is the first one still ahead.
    var nextI = -1;
    for (var i = 1; i < route.steps.length; i++) {
      if (_stepAlong[i] > along + 5) {
        nextI = i;
        break;
      }
    }
    if (nextI == -1 && route.steps.isNotEmpty) nextI = route.steps.length - 1;

    return NavSnapshot(
      offRouteM: offRoute,
      remainingM: remaining,
      remainingS: totalM == 0 ? 0 : route.durationS * remaining / totalM,
      next: nextI >= 0 ? route.steps[nextI] : null,
      after: nextI >= 0 && nextI + 1 < route.steps.length
          ? route.steps[nextI + 1]
          : null,
      toNextM: nextI >= 0 ? math.max(0.0, _stepAlong[nextI] - along) : 0,
      arrived: arrived,
    );
  }

  int _nearestPoint(LatLng p) {
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < route.points.length; i++) {
      final d = _distance(p, route.points[i]);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// Snaps [me] onto the closest piece of the line.
  /// Returns (metres away from the line, metres along the line).
  (double, double) _project(LatLng me) {
    final pts = route.points;
    if (pts.length < 2) return (0, 0);
    // Flat x/y in metres around the driver. Accurate enough at city scale.
    final kx = 111320 * math.cos(me.latitude * math.pi / 180);
    const ky = 110540.0;
    var bestD = double.infinity;
    var bestAlong = 0.0;
    for (var i = 0; i < pts.length - 1; i++) {
      final ax = (pts[i].longitude - me.longitude) * kx;
      final ay = (pts[i].latitude - me.latitude) * ky;
      final dx = (pts[i + 1].longitude - me.longitude) * kx - ax;
      final dy = (pts[i + 1].latitude - me.latitude) * ky - ay;
      final len2 = dx * dx + dy * dy;
      final t =
          len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
      final px = ax + t * dx;
      final py = ay + t * dy;
      final d = math.sqrt(px * px + py * py);
      if (d < bestD) {
        bestD = d;
        bestAlong = _along[i] + t * (_along[i + 1] - _along[i]);
      }
    }
    return (bestD, bestAlong);
  }
}
