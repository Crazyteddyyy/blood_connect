import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/peek_menu.dart';
import '../../map/centre_model.dart';
import '../../map/widgets/map_widgets.dart';

const _font = 'Inter';

/// A centre on the Home page. Tap opens it on the map.
/// Long-press shows a mini map with quick Directions.
class NearbyCentreCard extends StatelessWidget {
  final CentreModel centre;
  final String distance;

  /// Tests turn the mini map off, since it loads tiles from the internet.
  final bool showMap;

  const NearbyCentreCard({
    super.key,
    required this.centre,
    required this.distance,
    this.showMap = true,
  });

  void _openMap(BuildContext context) => Navigator.pushNamed(
    context,
    AppConstants.routeNearbyMap,
    arguments: centre.id,
  );

  @override
  Widget build(BuildContext context) {
    return PeekMenu(
      radius: 12,
      preview: _CentrePreview(
        centre: centre,
        distance: distance,
        showMap: showMap,
      ),
      actions: [
        PeekAction(
          label: 'Directions',
          icon: CupertinoIcons.location_fill,
          isDefault: true,
          onPressed: () => Navigator.pushNamed(
            context,
            AppConstants.routeDirections,
            arguments: centre.id,
          ),
        ),
        PeekAction(
          label: 'View on Map',
          icon: CupertinoIcons.map,
          onPressed: () => _openMap(context),
        ),
      ],
      child: GestureDetector(
        onTap: () => _openMap(context),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.local_hospital_outlined,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      centre.name,
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      centre.hours,
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _DistancePill(distance: distance),
            ],
          ),
        ),
      ),
    );
  }
}

class _CentrePreview extends StatelessWidget {
  final CentreModel centre;
  final String distance;
  final bool showMap;

  const _CentrePreview({
    required this.centre,
    required this.distance,
    required this.showMap,
  });

  @override
  Widget build(BuildContext context) {
    final point = LatLng(centre.lat, centre.lng);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 160,
          child: showMap
              ? Stack(
                  children: [
                    FlutterMap(
                      options: MapOptions(
                        initialCenter: point,
                        initialZoom: 15,
                        // A still picture. The actions below do the rest.
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.none,
                        ),
                      ),
                      children: [
                        osmTileLayer(),
                        MarkerLayer(
                          rotate: true,
                          markers: [
                            Marker(
                              point: point,
                              width: 40,
                              height: 40,
                              alignment: Alignment.topCenter,
                              child: Icon(
                                Icons.location_on,
                                size: 40,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    // Required OpenStreetMap credit.
                    Positioned(
                      right: 6,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        color: Colors.white.withValues(alpha: 0.8),
                        child: Text(
                          '© OpenStreetMap contributors',
                          style: TextStyle(
                            fontFamily: _font,
                            fontSize: 9,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : ColoredBox(
                  color: AppColors.infoLight,
                  child: Center(
                    child: Icon(
                      Icons.map_outlined,
                      size: 40,
                      color: AppColors.info,
                    ),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                centre.name,
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                centre.address,
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _DistancePill(distance: distance),
                  _HoursPill(centre: centre),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DistancePill extends StatelessWidget {
  final String distance;
  const _DistancePill({required this.distance});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.infoLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        distance,
        style: TextStyle(
          fontFamily: _font,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.info,
        ),
      ),
    );
  }
}

class _HoursPill extends StatelessWidget {
  final CentreModel centre;
  const _HoursPill({required this.centre});

  @override
  Widget build(BuildContext context) {
    final fg = centre.open24h ? AppColors.success : AppColors.textSecondary;
    final bg = centre.open24h ? AppColors.successLight : AppColors.background;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            centre.hours,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
