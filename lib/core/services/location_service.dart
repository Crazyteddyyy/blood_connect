import 'package:geolocator/geolocator.dart';

/// Where the app stands with location access.
enum LocationAccess {
  /// Allowed. The map can show the user's position.
  granted,

  /// Not asked yet, or the user tapped "Don't allow" once. We can ask again.
  denied,

  /// The user blocked it for good. Only the phone's Settings can undo it.
  deniedForever,

  /// The phone's location (GPS) is switched off.
  serviceOff,
}

/// Thin wrapper over geolocator, so screens and tests don't call it directly.
class LocationService {
  const LocationService();

  Future<LocationAccess> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    return _map(await Geolocator.checkPermission());
  }

  /// Shows the system "Allow location?" prompt when it is still allowed to.
  Future<LocationAccess> request() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    return _map(p);
  }

  Future<Position> currentPosition() => Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

  /// Live position while navigating. Fires every 5 m of movement.
  Stream<Position> positionStream() => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 5,
        ),
      );

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  /// Straight-line distance in metres.
  static double distanceMetres(
          double lat1, double lng1, double lat2, double lng2) =>
      Geolocator.distanceBetween(lat1, lng1, lat2, lng2);

  static LocationAccess _map(LocationPermission p) => switch (p) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        _ => LocationAccess.denied,
      };
}
