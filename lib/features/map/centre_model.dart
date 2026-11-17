import 'package:flutter/foundation.dart';

/// A blood donation centre. The list of centres is fixed in the app.
class CentreModel {
  final String id;
  final String name;
  final String address;
  final String hours;
  final double lat;
  final double lng;
  final bool open24h;

  const CentreModel({
    required this.id,
    required this.name,
    required this.address,
    required this.hours,
    required this.lat,
    required this.lng,
    this.open24h = false,
  });

  /// Opens the phone's maps app. On Android this shows a picker
  /// (Waze, Google Maps, …). Elsewhere it falls back to OpenStreetMap.
  Uri directionsUri(TargetPlatform platform) => switch (platform) {
        TargetPlatform.android => Uri.parse(
            'geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(name)})'),
        TargetPlatform.iOS => Uri.https(
            'maps.apple.com', '/', {'daddr': '$lat,$lng', 'dirflg': 'd'}),
        _ => Uri.https('www.openstreetmap.org', '/directions',
            {'route': ';$lat,$lng'}),
      };

  static const mock = <CentreModel>[
    CentreModel(
      id: 'pdn',
      name: 'Pusat Darah Negara',
      address: 'Jalan Tun Razak, Kuala Lumpur',
      hours: '8:00 AM – 4:30 PM',
      lat: 3.1717,
      lng: 101.7090,
    ),
    CentreModel(
      id: 'hkl',
      name: 'Hospital Kuala Lumpur',
      address: 'Jalan Pahang, Kuala Lumpur',
      hours: 'Open 24 hours',
      lat: 3.1716,
      lng: 101.7020,
      open24h: true,
    ),
    CentreModel(
      id: 'hukm',
      name: 'Hospital Canselor Tuanku Muhriz (HUKM)',
      address: 'Jalan Yaacob Latif, Cheras',
      hours: '8:00 AM – 5:00 PM',
      lat: 3.0990,
      lng: 101.7255,
    ),
    CentreModel(
      id: 'selayang',
      name: 'Hospital Selayang',
      address: 'Lebuhraya Selayang-Kepong, Batu Caves',
      hours: '8:00 AM – 5:00 PM',
      lat: 3.2425,
      lng: 101.6466,
    ),
    CentreModel(
      id: 'sgbuloh',
      name: 'Hospital Sungai Buloh',
      address: 'Jalan Hospital, Sungai Buloh',
      hours: '8:00 AM – 5:00 PM',
      lat: 3.2196,
      lng: 101.5822,
    ),
  ];

  static CentreModel? byId(String? id) {
    for (final c in mock) {
      if (c.id == id) return c;
    }
    return null;
  }
}
