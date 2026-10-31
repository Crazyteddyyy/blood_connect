import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Thrown when no route can be found or the route server can't be reached.
class RoutingException implements Exception {
  final String message;
  const RoutingException(this.message);

  @override
  String toString() => message;
}

/// One turn-by-turn instruction, e.g. "Turn left onto Jalan Pahang".
class RouteStep {
  /// OSRM maneuver type: depart, turn, roundabout, arrive, …
  final String type;

  /// OSRM direction: left, slight right, straight, uturn, … (may be empty)
  final String modifier;

  /// Road the step continues on. Empty when the road has no name.
  final String road;

  /// Roundabout exit number, when there is one.
  final int? exit;

  /// Length of this step in metres.
  final double distanceM;

  /// Where the maneuver happens.
  final LatLng location;

  const RouteStep({
    required this.type,
    required this.modifier,
    required this.road,
    required this.distanceM,
    required this.location,
    this.exit,
  });

  String get instruction {
    final onto = road.isEmpty ? '' : ' onto $road';
    final side = modifier.contains('left') ? 'left' : 'right';
    switch (type) {
      case 'depart':
        return road.isEmpty ? 'Start driving' : 'Start on $road';
      case 'arrive':
        return 'Arrive at your destination';
      case 'roundabout':
      case 'rotary':
      case 'roundabout turn':
        return exit != null
            ? 'At the roundabout, take exit $exit$onto'
            : 'Go through the roundabout$onto';
      case 'exit roundabout':
      case 'exit rotary':
        return 'Leave the roundabout$onto';
      case 'merge':
        return 'Merge $side$onto';
      case 'on ramp':
        return 'Take the ramp on the $side$onto';
      case 'off ramp':
        return 'Take the exit on the $side$onto';
      case 'fork':
        return 'Keep $side$onto';
    }
    // turn, end of road, new name, continue, notification
    if (modifier == 'uturn') return 'Make a U-turn$onto';
    if (modifier.isEmpty || modifier == 'straight') return 'Continue$onto';
    if (type == 'continue' || type == 'new name') return 'Keep $side$onto';
    final word = switch (modifier) {
      'slight left' => 'slightly left',
      'slight right' => 'slightly right',
      _ => modifier, // left, right, sharp left, sharp right
    };
    return 'Turn $word$onto';
  }
}

/// A full driving route from A to B.
class RouteResult {
  /// The road line to draw on the map.
  final List<LatLng> points;
  final double distanceM;
  final double durationS;

  /// Main roads used, e.g. "Jalan Tun Razak, Jalan Pahang".
  final String summary;
  final List<RouteStep> steps;

  const RouteResult({
    required this.points,
    required this.distanceM,
    required this.durationS,
    required this.summary,
    required this.steps,
  });
}

/// Finds driving routes with OSRM on OpenStreetMap roads.
/// No API key or billing. The public demo server is fine for an FYP;
/// a launched app should host its own OSRM server.
class RoutingService {
  const RoutingService();

  static const _host = 'router.project-osrm.org';

  /// Best route first, then up to 2 alternatives.
  Future<List<RouteResult>> route(LatLng from, LatLng to) async {
    final uri = Uri.https(
      _host,
      '/route/v1/driving/'
          '${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
      {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'true',
        'alternatives': 'true',
      },
    );
    final http.Response res;
    try {
      res = await http
          .get(uri,
              // OSRM asks apps to identify themselves. Browsers block this.
              headers: kIsWeb ? null : {'User-Agent': 'BloodConnect/1.0 (FYP)'})
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const RoutingException(
          "Couldn't reach the route server. Check your internet.");
    }
    if (res.statusCode != 200 && res.statusCode != 400) {
      throw RoutingException('Route server error (${res.statusCode}).');
    }
    return parse(res.body);
  }

  /// Turns an OSRM JSON reply into routes. Public so tests can use it.
  static List<RouteResult> parse(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    if (json['code'] != 'Ok') {
      throw const RoutingException('No driving route found.');
    }
    final routes = (json['routes'] as List).cast<Map<String, dynamic>>();
    if (routes.isEmpty) throw const RoutingException('No driving route found.');
    return [for (final r in routes) _route(r)];
  }

  static RouteResult _route(Map<String, dynamic> r) {
    final coords = (r['geometry']['coordinates'] as List).cast<List>();
    final legs = (r['legs'] as List).cast<Map<String, dynamic>>();
    final steps = <RouteStep>[];
    for (final leg in legs) {
      for (final s in (leg['steps'] as List).cast<Map<String, dynamic>>()) {
        final m = s['maneuver'] as Map<String, dynamic>;
        final loc = (m['location'] as List).cast<num>();
        steps.add(RouteStep(
          type: m['type'] as String? ?? '',
          modifier: m['modifier'] as String? ?? '',
          road: s['name'] as String? ?? '',
          exit: (m['exit'] as num?)?.toInt(),
          distanceM: (s['distance'] as num).toDouble(),
          location: LatLng(loc[1].toDouble(), loc[0].toDouble()),
        ));
      }
    }
    return RouteResult(
      points: [
        for (final c in coords)
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ],
      distanceM: (r['distance'] as num).toDouble(),
      durationS: (r['duration'] as num).toDouble(),
      summary: legs.isEmpty ? '' : (legs.first['summary'] as String? ?? ''),
      steps: steps,
    );
  }
}
