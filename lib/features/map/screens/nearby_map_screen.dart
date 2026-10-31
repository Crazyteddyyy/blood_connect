import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../centre_model.dart';
import '../widgets/map_widgets.dart';

/// OpenStreetMap of donation centres. No API key or billing needed.
/// Needs location access first.
///
/// Route argument (optional): a centre id to focus on, e.g. 'hkl'.
class NearbyMapScreen extends StatefulWidget {
  final LocationService service;

  /// Tests pass false so no map tiles are downloaded.
  final bool showMap;

  const NearbyMapScreen({
    super.key,
    this.service = const LocationService(),
    this.showMap = true,
  });

  @override
  State<NearbyMapScreen> createState() => _NearbyMapScreenState();
}

class _NearbyMapScreenState extends State<NearbyMapScreen>
    with WidgetsBindingObserver {
  static const _klCentre = LatLng(3.1390, 101.6869);

  final _map = MapController();
  bool _mapReady = false;

  LocationAccess? _access; // null while checking
  Position? _position;
  String? _selectedId;
  bool _readArgs = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_readArgs) {
      _readArgs = true;
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (arg is String) _selectedId = CentreModel.byId(arg)?.id;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _map.dispose();
    super.dispose();
  }

  /// Coming back from the phone's Settings: check again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _access != LocationAccess.granted) {
      _check();
    }
  }

  Future<void> _check() async {
    final access = await widget.service.check();
    if (!mounted) return;
    setState(() => _access = access);
    if (access == LocationAccess.granted) _loadPosition();
  }

  Future<void> _ask() async {
    switch (_access) {
      case LocationAccess.denied:
        final access = await widget.service.request();
        if (!mounted) return;
        setState(() => _access = access);
        if (access == LocationAccess.granted) _loadPosition();
      case LocationAccess.deniedForever:
        await widget.service.openAppSettings();
      case LocationAccess.serviceOff:
        await widget.service.openLocationSettings();
      default:
        break;
    }
  }

  Future<void> _loadPosition() async {
    try {
      final p = await widget.service.currentPosition();
      if (!mounted) return;
      setState(() => _position = p);
      if (_selectedId == null) _moveTo(LatLng(p.latitude, p.longitude), 12);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Couldn't find your location. Distances are hidden."),
      ));
    }
  }

  void _moveTo(LatLng point, double zoom) {
    if (_mapReady) _map.move(point, zoom);
  }

  double? _distanceKm(CentreModel c) {
    final p = _position;
    if (p == null) return null;
    return LocationService.distanceMetres(
            p.latitude, p.longitude, c.lat, c.lng) /
        1000;
  }

  List<CentreModel> get _sortedCentres {
    final list = [...CentreModel.mock];
    if (_position != null) {
      list.sort((a, b) => _distanceKm(a)!.compareTo(_distanceKm(b)!));
    }
    return list;
  }

  void _select(CentreModel c) {
    setState(() => _selectedId = c.id);
    _moveTo(LatLng(c.lat, c.lng), 15);
  }

  void _recentre() {
    final p = _position;
    if (p == null) {
      _loadPosition();
      return;
    }
    _moveTo(LatLng(p.latitude, p.longitude), 14);
  }

  /// Opens Blood Connect's own directions screen.
  void _directions(CentreModel c) => Navigator.pushNamed(
        context,
        AppConstants.routeDirections,
        arguments: c.id,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Nearby Centres')),
      body: switch (_access) {
        null => const LoadingIndicator(message: 'Checking location access…'),
        LocationAccess.granted => _buildMapView(),
        final access =>
          LocationPermissionPrompt(access: access, onAction: _ask),
      },
    );
  }

  Widget _buildMapView() {
    final centres = _sortedCentres;
    return Column(
      children: [
        Expanded(flex: 5, child: _buildMap()),
        Expanded(
          flex: 4,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: centres.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final c = centres[i];
              return _CentreTile(
                centre: c,
                distanceKm: _distanceKm(c),
                selected: c.id == _selectedId,
                onTap: () => _select(c),
                onDirections: () => _directions(c),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMap() {
    if (!widget.showMap) {
      return Container(color: AppColors.infoLight);
    }
    final focus = CentreModel.byId(_selectedId);
    final me = _position;

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter:
                focus != null ? LatLng(focus.lat, focus.lng) : _klCentre,
            initialZoom: focus != null ? 15 : 11,
            minZoom: 5,
            maxZoom: 18,
            onMapReady: () => _mapReady = true,
            onTap: (_, _) => setState(() => _selectedId = null),
          ),
          children: [
            osmTileLayer(),
            MarkerLayer(
              markers: [
                if (me != null)
                  Marker(
                    point: LatLng(me.latitude, me.longitude),
                    width: 24,
                    height: 24,
                    child: const MeDot(),
                  ),
                for (final c in CentreModel.mock)
                  Marker(
                    point: LatLng(c.lat, c.lng),
                    width: 160,
                    height: 72,
                    // Pin tip sits on the point, not the pin's middle.
                    alignment: Alignment.topCenter,
                    child: _CentrePin(
                      centre: c,
                      selected: c.id == _selectedId,
                      onTap: () => _select(c),
                    ),
                  ),
              ],
            ),
            osmAttribution(),
          ],
        ),
        Positioned(
          right: 12,
          top: 12,
          child: FloatingActionButton.small(
            heroTag: 'recentre',
            tooltip: 'My location',
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.info,
            onPressed: _recentre,
            child: const Icon(Icons.my_location),
          ),
        ),
      ],
    );
  }
}

// ── Map markers ──────────────────────────────────────────────────────────────
class _CentrePin extends StatelessWidget {
  final CentreModel centre;
  final bool selected;
  final VoidCallback onTap;

  const _CentrePin({
    required this.centre,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Name label only on the selected pin, so the map stays clean.
          if (selected)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4),
                ],
              ),
              child: Text(
                centre.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          Icon(
            Icons.location_on,
            size: selected ? 44 : 36,
            color: selected ? AppColors.primaryDark : AppColors.primary,
            shadows: const [Shadow(color: Colors.black38, blurRadius: 4)],
          ),
        ],
      ),
    );
  }
}

// ── Centre tile ──────────────────────────────────────────────────────────────
class _CentreTile extends StatelessWidget {
  final CentreModel centre;
  final double? distanceKm;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDirections;

  const _CentreTile({
    required this.centre,
    required this.distanceKm,
    required this.selected,
    required this.onTap,
    required this.onDirections,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.errorLight : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_hospital_outlined,
                    color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(centre.name, style: AppTextStyles.titleMedium),
                    Text(centre.hours, style: AppTextStyles.bodySmall),
                    if (distanceKm != null)
                      Text(
                        '${distanceKm!.toStringAsFixed(1)} km away',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.info,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Directions',
                onPressed: onDirections,
                icon: const Icon(Icons.directions, color: AppColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
