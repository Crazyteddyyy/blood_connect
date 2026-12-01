import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/location_service.dart';
import '../../../core/services/routing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../centre_model.dart';
import '../navigation_progress.dart';
import '../widgets/map_widgets.dart';

enum _Phase { preview, navigating, arrived }

/// Blood Connect's own directions: route on the map, then turn-by-turn.
/// Opening Waze or Google Maps is only a backup button.
///
/// Route argument (optional): a centre id, e.g. 'hkl'. Overrides [centreId].
class DirectionsScreen extends StatefulWidget {
  final String centreId;
  final String title;
  final LocationService service;
  final RoutingService routing;

  /// Tests pass false so no map tiles are downloaded.
  final bool showMap;

  const DirectionsScreen({
    super.key,
    this.centreId = 'hkl',
    this.title = 'Directions',
    this.service = const LocationService(),
    this.routing = const RoutingService(),
    this.showMap = true,
  });

  @override
  State<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends State<DirectionsScreen>
    with WidgetsBindingObserver {
  /// Further than this from the line means the driver took a wrong turn.
  static const _offRouteM = 50.0;
  static const _rerouteGap = Duration(seconds: 15);

  final _map = MapController();
  final _mapKey = GlobalKey();
  bool _mapReady = false;

  // Route sheet before driving, as a share of the screen height.
  // It opens at _sheetStart. Pulling up moves the whole sheet, like Nearby
  // Centres, but only until all its content shows, so there's never empty
  // space under it covering the map.
  static const _sheetMin = 0.2; // name and first route still peek out
  static const _sheetStart = 0.42;
  static const _sheetCap = 0.88;
  final _sheet = DraggableScrollableController();
  double _sheetSize = _sheetStart;

  /// Tallest size that is still filled by content. Measured on the fly,
  /// since it grows when the route steps are opened.
  double _sheetFit = _sheetStart;

  late CentreModel _centre;
  bool _readArgs = false;

  LocationAccess? _access;
  Position? _position;

  List<RouteResult>? _routes;
  int _selected = 0;
  String? _error;
  bool _loading = false;

  _Phase _phase = _Phase.preview;
  NavigationProgress? _progress;
  NavSnapshot? _snap;
  StreamSubscription<Position>? _sub;
  bool _follow = true;
  DateTime _lastReroute = DateTime(2000);

  LatLng get _dest => LatLng(_centre.lat, _centre.lng);
  LatLng? get _me => _position == null
      ? null
      : LatLng(_position!.latitude, _position!.longitude);
  RouteResult? get _route => _routes?[_selected];

  @override
  void initState() {
    super.initState();
    _centre = CentreModel.byId(widget.centreId) ?? CentreModel.mock.first;
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_readArgs) {
      _readArgs = true;
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (arg is String) _centre = CentreModel.byId(arg) ?? _centre;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _map.dispose();
    _sheet.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _access != LocationAccess.granted) {
      _check();
    }
  }

  // ── Location ───────────────────────────────────────────────────────────────
  Future<void> _check() async {
    final access = await widget.service.check();
    if (!mounted) return;
    setState(() => _access = access);
    if (access == LocationAccess.granted) _loadRoute();
  }

  Future<void> _ask() async {
    switch (_access) {
      case LocationAccess.denied:
        final access = await widget.service.request();
        if (!mounted) return;
        setState(() => _access = access);
        if (access == LocationAccess.granted) _loadRoute();
      case LocationAccess.deniedForever:
        await widget.service.openAppSettings();
      case LocationAccess.serviceOff:
        await widget.service.openLocationSettings();
      default:
        break;
    }
  }

  // ── Route ──────────────────────────────────────────────────────────────────
  Future<void> _loadRoute() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.service.currentPosition();
      if (!mounted) return;
      _position = p;
      final routes = await widget.routing.route(_me!, _dest);
      if (!mounted) return;
      setState(() {
        _routes = routes;
        _selected = 0;
        _loading = false;
      });
      _fitRoute();
    } on RoutingException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            "Couldn't find your location. Try again outside or "
            'check that GPS is on.';
        _loading = false;
      });
    }
  }

  void _pickRoute(int i) {
    setState(() => _selected = i);
    _fitRoute();
  }

  void _fitRoute() {
    final r = _route;
    if (!_mapReady || r == null || r.points.length < 2) return;
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: r.points,
        padding: const EdgeInsets.fromLTRB(40, 40, 40, 40),
      ),
    );
  }

  // ── Navigation ─────────────────────────────────────────────────────────────
  void _start() {
    final r = _route;
    if (r == null) return;
    setState(() {
      _progress = NavigationProgress(r);
      _phase = _Phase.navigating;
      _follow = true;
      // Drop the other routes once driving.
      _routes = [r];
      _selected = 0;
    });
    if (_position != null) _onPosition(_position!);
    _sub = widget.service.positionStream().listen(_onPosition);
  }

  void _onPosition(Position p) {
    if (!mounted || _phase != _Phase.navigating) return;
    final progress = _progress!;
    final snap = progress.update(LatLng(p.latitude, p.longitude));
    setState(() {
      _position = p;
      _snap = snap;
    });
    if (snap.arrived) {
      _arrive();
      return;
    }
    if (_follow) _moveToMe();
    if (snap.offRouteM > _offRouteM &&
        DateTime.now().difference(_lastReroute) > _rerouteGap) {
      _reroute();
    }
  }

  Future<void> _reroute() async {
    _lastReroute = DateTime.now();
    try {
      final routes = await widget.routing.route(_me!, _dest);
      if (!mounted || _phase != _Phase.navigating) return;
      setState(() {
        _routes = [routes.first];
        _selected = 0;
        _progress = NavigationProgress(routes.first);
        _snap = _progress!.update(_me!);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('New route found')));
    } catch (_) {
      // Keep the old route. We try again after the gap.
    }
  }

  void _moveToMe() {
    final me = _me;
    if (_mapReady && me != null) _map.move(me, 17);
  }

  void _arrive() {
    _sub?.cancel();
    _sub = null;
    setState(() => _phase = _Phase.arrived);
  }

  /// Stops guidance and leaves, back to the screen that opened Directions
  /// (Nearby Centres, Home, Emergency or Appointments).
  /// Phone back while driving does the same.
  void _end() {
    _sub?.cancel();
    _sub = null;
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    // Opened as the only screen (only happens in tests): show the routes again.
    setState(() {
      _phase = _Phase.preview;
      _progress = null;
      _snap = null;
    });
    _loadRoute(); // fresh options from where the driver is now
  }

  void _recentre() {
    if (_phase == _Phase.navigating) {
      setState(() => _follow = true);
      _moveToMe();
    } else {
      _fitRoute();
    }
  }

  /// Backup: hand the trip to Waze, Google Maps or Apple Maps.
  Future<void> _openOtherApp() async {
    final ok = await launchUrl(
      _centre.directionsUri(defaultTargetPlatform),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't open a maps app.")),
      );
    }
  }

  // ── UI ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.navigating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _end();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(widget.title)),
        body: switch (_access) {
          null => const LoadingIndicator(message: 'Checking location access…'),
          LocationAccess.granted =>
            _phase == _Phase.preview
                ? _buildPreviewLayout()
                : Column(
                    children: [
                      Expanded(child: _keyedMap()),
                      _buildPanel(),
                    ],
                  ),
          final access => LocationPermissionPrompt(
            access: access,
            onAction: _ask,
            reason:
                'Blood Connect needs your location to plan the route '
                'and guide you there turn by turn.',
          ),
        },
      ),
    );
  }

  /// Same map widget in both layouts, so it isn't rebuilt on Start.
  Widget _keyedMap() => KeyedSubtree(key: _mapKey, child: _buildMap());

  /// Before driving: map with a pull-up sheet, like Nearby Centres.
  Widget _buildPreviewLayout() {
    return LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          // The map ends where the sheet starts, so the route, the 🎯
          // button and the OpenStreetMap credit are never hidden.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            // Tuck 20 px under the sheet's rounded corners.
            bottom: (box.maxHeight * _sheetSize - 20).clamp(0, box.maxHeight),
            child: _keyedMap(),
          ),
          NotificationListener<DraggableScrollableNotification>(
            onNotification: (n) {
              setState(() => _sheetSize = n.extent);
              return false;
            },
            child: DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: _sheetStart,
              minChildSize: _sheetMin,
              maxChildSize: _sheetFit,
              snap: true,
              // Snap back to the start size too, once there's room above it.
              snapSizes: _sheetFit > _sheetStart + 0.01
                  ? const [_sheetStart]
                  : null,
              builder: (context, scroll) => Material(
                color: AppColors.surface,
                elevation: 8,
                clipBehavior: Clip.antiAlias,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: (n) {
                    _fitSheet(n.metrics, box.maxHeight);
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Grab bar. Drag anywhere on the sheet to move it.
                          Center(
                            child: Container(
                              key: const Key('directions-sheet-handle'),
                              margin: const EdgeInsets.only(
                                top: 10,
                                bottom: 12,
                              ),
                              width: 40,
                              height: 5,
                              decoration: BoxDecoration(
                                color: AppColors.border,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                          _buildPreview(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Lets the sheet grow just tall enough to show all its content.
  void _fitSheet(ScrollMetrics m, double height) {
    if (height <= 0) return;
    final content = m.maxScrollExtent + m.viewportDimension;
    final fit = (content / height).clamp(_sheetStart, _sheetCap);
    if ((fit - _sheetFit).abs() > 0.005) setState(() => _sheetFit = fit);
  }

  Widget _buildMap() {
    final me = _me;
    final routes = _routes ?? const <RouteResult>[];
    return Stack(
      children: [
        if (widget.showMap)
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _dest,
              initialZoom: 13,
              minZoom: 5,
              maxZoom: 19,
              onMapReady: () {
                _mapReady = true;
                if (_phase == _Phase.navigating) {
                  _moveToMe();
                } else {
                  _fitRoute();
                }
              },
              onPositionChanged: (_, hasGesture) {
                // The driver dragged the map: stop following until 🎯.
                if (hasGesture && _follow && _phase == _Phase.navigating) {
                  setState(() => _follow = false);
                }
              },
            ),
            children: [
              osmTileLayer(),
              PolylineLayer(
                polylines: [
                  for (var i = 0; i < routes.length; i++)
                    if (i != _selected)
                      Polyline(
                        points: routes[i].points,
                        strokeWidth: 5,
                        color: AppColors.textMuted.withValues(alpha: 0.7),
                      ),
                  if (_route != null)
                    Polyline(
                      points: _route!.points,
                      strokeWidth: 6,
                      color: AppColors.info,
                      borderStrokeWidth: 2,
                      borderColor: Colors.white,
                    ),
                ],
              ),
              MarkerLayer(
                rotate: true,
                markers: [
                  Marker(
                    point: _dest,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      Icons.location_on,
                      size: 44,
                      color: AppColors.primary,
                      shadows: [Shadow(color: Colors.black38, blurRadius: 4)],
                    ),
                  ),
                  if (me != null)
                    Marker(
                      point: me,
                      width: 24,
                      height: 24,
                      child: const MeDot(),
                    ),
                ],
              ),
              osmAttribution(),
            ],
          )
        else
          Container(color: AppColors.infoLight),
        // Top of the map: turn banner while driving, then the 🎯 button
        // on the right. Kept off the bottom so it never covers the
        // OpenStreetMap credit or touches the sheet.
        Positioned(
          left: 12,
          right: 12,
          top: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_phase == _Phase.navigating && _snap != null) ...[
                _TurnBanner(snap: _snap!),
                const SizedBox(height: 10),
              ],
              FloatingActionButton.small(
                heroTag: 'directions-recentre',
                tooltip: _phase == _Phase.navigating
                    ? 'Follow me'
                    : 'Show route',
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.info,
                onPressed: _recentre,
                child: Icon(
                  _phase == _Phase.navigating
                      ? Icons.my_location
                      : Icons.zoom_out_map,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPanel() {
    final child = switch (_phase) {
      _Phase.preview => _buildPreview(),
      _Phase.navigating => _buildDriving(),
      _Phase.arrived => _buildArrived(),
    };
    return Material(
      color: AppColors.surface,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: double.infinity,
          maxHeight: MediaQuery.sizeOf(context).height * 0.45,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final routes = _routes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_centre.name, style: AppTextStyles.titleMedium),
        Text(
          _centre.address,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        if (_loading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            'Finding the best route…',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ] else if (_error != null) ...[
          Row(
            children: [
              Icon(Icons.error_outline, color: AppColors.error, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _error!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _loadRoute,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ] else if (routes != null) ...[
          for (var i = 0; i < routes.length; i++) ...[
            _RouteOptionTile(
              route: routes[i],
              fastest: i == 0,
              selected: i == _selected,
              onTap: () => _pickRoute(i),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          ElevatedButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.navigation_rounded),
            label: const Text('Start Navigation'),
          ),
          _StepsList(steps: _route!.steps),
        ],
        TextButton.icon(
          onPressed: _openOtherApp,
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Open in another maps app'),
        ),
      ],
    );
  }

  Widget _buildDriving() {
    final snap = _snap;
    final remainingS = snap?.remainingS ?? _route?.durationS ?? 0;
    final remainingM = snap?.remainingM ?? _route?.distanceM ?? 0;
    final eta = DateTime.now().add(Duration(seconds: remainingS.round()));
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formatDuration(remainingS),
                style: AppTextStyles.headlineLarge.copyWith(
                  color: AppColors.success,
                ),
              ),
              Text(
                '${formatDistance(remainingM)} · arrive '
                '${DateFormat.jm().format(eta)}',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: _end,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: BorderSide(color: AppColors.error),
            minimumSize: const Size(88, 44),
          ),
          child: const Text('End'),
        ),
      ],
    );
  }

  Widget _buildArrived() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle, color: AppColors.success, size: 48),
        const SizedBox(height: 8),
        Text(
          "You've arrived",
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineLarge,
        ),
        Text(
          _centre.name,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () => Navigator.maybePop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

// ── Pieces ───────────────────────────────────────────────────────────────────
class _TurnBanner extends StatelessWidget {
  final NavSnapshot snap;
  const _TurnBanner({required this.snap});

  @override
  Widget build(BuildContext context) {
    final next = snap.next;
    if (next == null) return const SizedBox.shrink();
    final after = snap.after;
    return Material(
      color: AppColors.primaryDark,
      elevation: 6,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(stepIcon(next), color: Colors.white, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatDistance(snap.toNextM),
                        style: AppTextStyles.headlineLarge.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        next.instruction,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (after != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Then',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(stepIcon(after), color: Colors.white70, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      after.instruction,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RouteOptionTile extends StatelessWidget {
  final RouteResult route;
  final bool fastest;
  final bool selected;
  final VoidCallback onTap;

  const _RouteOptionTile({
    required this.route,
    required this.fastest,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.infoLight : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.info : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(
                Icons.directions_car_rounded,
                color: selected ? AppColors.info : AppColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fastest ? 'Fastest route' : 'Other route',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      [
                        formatDistance(route.distanceM),
                        if (route.summary.isNotEmpty) 'via ${route.summary}',
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatDuration(route.durationS),
                style: AppTextStyles.titleMedium.copyWith(
                  color: selected ? AppColors.info : AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepsList extends StatelessWidget {
  final List<RouteStep> steps;
  const _StepsList({required this.steps});

  @override
  Widget build(BuildContext context) {
    return Theme(
      // No divider lines around the expansion tile.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
          'Route steps (${steps.length})',
          style: AppTextStyles.labelMedium,
        ),
        children: [
          for (final s in steps)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(stepIcon(s), color: AppColors.textSecondary),
              title: Text(s.instruction, style: AppTextStyles.bodySmall),
              trailing: s.distanceM > 0
                  ? Text(
                      formatDistance(s.distanceM),
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textMuted,
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}
