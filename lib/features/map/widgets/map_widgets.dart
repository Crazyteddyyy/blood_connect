import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/location_service.dart';
import '../../../core/services/routing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// OpenStreetMap streets. No API key needed.
TileLayer osmTileLayer() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      // OpenStreetMap asks every app to identify itself.
      userAgentPackageName: 'com.example.blood_connect',
    );

/// Required credit for using OpenStreetMap data.
Widget osmAttribution() => RichAttributionWidget(
      attributions: [
        TextSourceAttribution(
          'OpenStreetMap contributors',
          onTap: () => launchUrl(
            Uri.parse('https://www.openstreetmap.org/copyright'),
            mode: LaunchMode.externalApplication,
          ),
        ),
      ],
    );

/// Blue "you are here" dot.
class MeDot extends StatelessWidget {
  const MeDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.info,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: AppColors.info.withValues(alpha: 0.35),
            blurRadius: 8,
            spreadRadius: 4,
          ),
        ],
      ),
    );
  }
}

/// Arrow icon for a turn instruction.
IconData stepIcon(RouteStep s) {
  final left = s.modifier.contains('left');
  switch (s.type) {
    case 'arrive':
      return Icons.flag_rounded;
    case 'depart':
      return Icons.navigation_rounded;
    case 'roundabout':
    case 'rotary':
    case 'roundabout turn':
    case 'exit roundabout':
    case 'exit rotary':
      return left ? Icons.roundabout_left : Icons.roundabout_right;
    case 'merge':
      return Icons.merge;
    case 'on ramp':
    case 'off ramp':
      return left ? Icons.ramp_left : Icons.ramp_right;
    case 'fork':
      return left ? Icons.fork_left : Icons.fork_right;
  }
  return switch (s.modifier) {
    'left' => Icons.turn_left,
    'right' => Icons.turn_right,
    'slight left' => Icons.turn_slight_left,
    'slight right' => Icons.turn_slight_right,
    'sharp left' => Icons.turn_sharp_left,
    'sharp right' => Icons.turn_sharp_right,
    'uturn' => Icons.u_turn_left,
    _ => Icons.straight,
  };
}

/// "350 m" or "2.4 km".
String formatDistance(double m) => m < 1000
    ? '${(m / 10).round() * 10} m'
    : '${(m / 1000).toStringAsFixed(1)} km';

/// "8 min" or "1 h 5 min".
String formatDuration(double s) {
  final min = (s / 60).round().clamp(1, 100000);
  if (min < 60) return '$min min';
  return '${min ~/ 60} h ${min % 60} min';
}

/// Explains why we need location, with the right button for each state.
class LocationPermissionPrompt extends StatelessWidget {
  final LocationAccess access;
  final VoidCallback onAction;

  /// Why this screen needs location.
  final String reason;

  const LocationPermissionPrompt({
    super.key,
    required this.access,
    required this.onAction,
    this.reason = 'Blood Connect uses your location to show nearby donation '
        'centres and match you with urgent requests close to you.',
  });

  @override
  Widget build(BuildContext context) {
    final (title, body, button) = switch (access) {
      LocationAccess.serviceOff => (
          'Location is turned off',
          'Turn on your phone\'s location so we can show donation centres '
              'near you.',
          'Turn On Location',
        ),
      LocationAccess.deniedForever => (
          'Location access is blocked',
          'You blocked location for Blood Connect. Open Settings, tap '
              'Permissions, then allow Location.',
          'Open Settings',
        ),
      _ => ('Allow location access', reason, 'Allow Location Access'),
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.infoLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.location_on_outlined,
                  size: 40, color: AppColors.info),
            ),
            const SizedBox(height: 20),
            Text(title,
                textAlign: TextAlign.center,
                style: AppTextStyles.headlineLarge),
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.my_location, size: 18),
                label: Text(button),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.maybePop(context),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}
