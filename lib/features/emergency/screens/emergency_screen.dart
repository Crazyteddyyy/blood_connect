import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../home/screens/home_screen.dart';
import '../../map/centre_model.dart';
import '../../map/widgets/map_widgets.dart';
import '../../appointments/appointment_feed.dart';
import '../../home/donor_progress.dart';
import '../../hospital/hospital_models.dart';
import '../eligibility_check_model.dart';
import '../../profile/location_sharing.dart';
import '../emergency_feed.dart';
import '../emergency_request_model.dart';

const _font = 'Inter';

/// The Emergency tab. No back button: the bottom nav is the way out.
class EmergencyScreen extends StatelessWidget {
  /// Tests turn the live map off, since it loads tiles from the internet.
  final bool showMap;

  const EmergencyScreen({super.key, this.showMap = true});

  /// The live feed, or null when there is none (tests, offline work).
  static EmergencyFeed? _feedOf(BuildContext context) {
    try {
      return Provider.of<EmergencyFeed>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feedOf(context);
    if (feed == null) return _page(context, EmergencyRequest.mock);
    if (!feed.loaded) {
      return _plain(const Center(child: CircularProgressIndicator()));
    }
    final live = feed.current;
    if (live == null) {
      return _plain(const _EmptyEmergency());
    }
    return _page(
      context,
      EmergencyRequest.fromRequest(
        live,
        distanceKm: _distanceTo(context, live) ?? 0,
      ),
      live: live,
      feed: feed,
      eligibility: _eligibilityFor(context, feed),
    );
  }

  /// Km from the donor to this hospital, if the donor shares a location and
  /// the hospital is on our map. Null otherwise.
  static double? _distanceTo(
    BuildContext context,
    HospitalRequest r, {
    bool listen = true,
  }) {
    final centre = CentreModel.byId(r.hospitalId);
    if (centre == null) return null;
    return locationSharingOf(
      context,
      listen: listen,
    )?.distanceKmTo(centre.lat, centre.lng);
  }

  Widget _plain(Widget child) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: AppColors.surface,
      centerTitle: false,
      title: const Text(
        'Emergency',
        style: TextStyle(
          fontFamily: _font,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    ),
    body: Padding(padding: const EdgeInsets.all(20), child: child),
  );

  /// The real checklist: rest period from the donor's completed donations,
  /// and age from their birthday. (Blood type already matched to show the
  /// request at all.)
  static EligibilityCheck _eligibilityFor(
    BuildContext context,
    EmergencyFeed feed,
  ) {
    final rest = EligibilityStatus(donationsOf(context, fallback: const []));
    final dob = DateTime.tryParse(feed.donor?.dateOfBirth ?? '');
    var ageOk = true;
    if (dob != null) {
      final now = DateTime.now();
      var age = now.year - dob.year;
      if (now.month < dob.month ||
          (now.month == dob.month && now.day < dob.day)) {
        age--;
      }
      ageOk = age >= 18 && age <= 65;
    }
    final next = rest.nextDate;
    return EligibilityCheck(
      bloodTypeMatch: true,
      cooldownPassed: rest.canDonate,
      ageEligible: ageOk,
      cooldownFailReason: rest.canDonate || next == null
          ? null
          : 'Last donation: ${rest.daysSinceLast} days ago. '
                'Eligible again on ${shortDate(next)} ${next.year}.',
    );
  }

  Widget _page(
    BuildContext context,
    EmergencyRequest request, {
    HospitalRequest? live,
    EmergencyFeed? feed,
    EligibilityCheck eligibility = EligibilityCheck.eligible,
  }) {
    final mine = (live != null && feed != null) ? feed.myResponse(live) : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        centerTitle: false,
        title: const Text(
          'Emergency',
          style: TextStyle(
            fontFamily: _font,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeroCard(request: request),
            const SizedBox(height: 16),
            if (request.centreId.isNotEmpty) ...[
              _MapPreview(request: request, showMap: showMap),
              const SizedBox(height: 12),
            ],
            if (request.distanceKm > 0) ...[
              _QuickFacts(request: request),
              const SizedBox(height: 16),
            ],
            _EligibilityCard(eligibility: eligibility),
            const SizedBox(height: 20),
            if (mine != null)
              ..._answeredActions(context, live!, feed!, mine)
            else if (eligibility.isEligible)
              ..._eligibleActions(context, live, feed)
            else
              ..._ineligibleActions(context),
          ],
        ),
      ),
    );
  }

  Future<void> _donate(
    BuildContext context,
    HospitalRequest? live,
    EmergencyFeed? feed,
  ) async {
    if (live == null || feed == null) {
      Navigator.pushNamed(context, AppRoutes.donateConfirmed);
      return;
    }
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await feed.donate(
      live,
      distanceKm: _distanceTo(context, live, listen: false) ?? 0,
    );
    if (ok) {
      nav.pushNamed(AppRoutes.donateConfirmed);
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(feed.error ?? 'Could not save your answer.')),
      );
    }
  }

  List<Widget> _answeredActions(
    BuildContext context,
    HospitalRequest live,
    EmergencyFeed feed,
    DonorResponse mine,
  ) {
    final (title, body) = switch (mine.status) {
      ResponseStatus.onTheWay => (
        'You have confirmed your donation',
        'The hospital has been told you are on the way. Thank you.',
      ),
      ResponseStatus.arrived => (
        'The hospital has you as arrived',
        'Please follow the hospital staff. Thank you.',
      ),
      ResponseStatus.donated => (
        'Thank you for donating',
        'The hospital recorded your donation.',
      ),
      ResponseStatus.cancelled => (
        'You have cancelled your response',
        'Thank you for letting us know. We will notify you of the next '
            'request.',
      ),
    };
    return [
      _NoticeCard(title: title, body: body),
      if (mine.status == ResponseStatus.onTheWay) ...[
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await feed.cancel(live);
              if (!ok) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(feed.error ?? 'Could not save your answer.'),
                  ),
                );
              }
            },
            child: const Text('Cancel My Response'),
          ),
        ),
      ],
    ];
  }

  List<Widget> _eligibleActions(
    BuildContext context, [
    HospitalRequest? live,
    EmergencyFeed? feed,
  ]) => [
    SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: () => _donate(context, live, feed),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.success,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: const Text('I Will Donate'),
      ),
    ),
    const SizedBox(height: 10),
    SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: () => _decline(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: const Text('Not This Time'),
      ),
    ),
  ];

  List<Widget> _ineligibleActions(BuildContext context) => [
    const _NoticeCard(
      title: 'You can\'t donate right now',
      body:
          'You are still in your rest period after your last donation. '
          'Donating too soon is unsafe for you.',
    ),
    const SizedBox(height: 16),
    SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Text('Not Eligible Right Now'),
      ),
    ),
    const SizedBox(height: 10),
    TextButton(
      onPressed: () => _goHome(context),
      child: const Text('Back to Home'),
    ),
  ];

  void _decline(BuildContext context) {
    _goHome(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Thank you for letting us know. We will notify you of the next '
            'request.',
          ),
        ),
      );
  }

  /// Back to the Home tab, or Home screen if this was opened on its own.
  void _goHome(BuildContext context) {
    if (!HomeScreen.switchTab(context, HomeScreen.homeTab)) {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (r) => false);
    }
  }
}

// ─── Hero: what's needed, how urgent, how many donors so far ─────────────────

class _HeroCard extends StatelessWidget {
  final EmergencyRequest request;
  const _HeroCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final progress = r.donorsNeeded == 0
        ? 1.0
        : r.donorsConfirmed / r.donorsNeeded;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _LiveBadge(label: 'LIVE · ${r.minutesAgoLabel}'),
              const Spacer(),
              if (r.isUrgent)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'URGENT',
                    style: TextStyle(
                      fontFamily: _font,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _BloodDrop(group: r.bloodGroup),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${r.bloodGroup} blood needed',
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.hospitalName,
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      r.hospitalAddress,
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (r.note.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 16, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.note,
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: Colors.white,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.people_alt_outlined,
                size: 16,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                r.isLive
                    ? '${r.donorsNeeded} donors needed'
                    : '${r.donorsConfirmed} of ${r.donorsNeeded} donors on the way',
                style: const TextStyle(
                  fontFamily: _font,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Text(
                r.isLive
                    ? ''
                    : r.donorsStillNeeded == 0
                    ? 'Fully covered'
                    : '${r.donorsStillNeeded} more needed',
                style: const TextStyle(
                  fontFamily: _font,
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          if (!r.isLive) const SizedBox(height: 8),
          if (!r.isLive)
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

class _BloodDrop extends StatelessWidget {
  final String group;
  const _BloodDrop({required this.group});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.water_drop, size: 64, color: Colors.white),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              group,
              style: const TextStyle(
                fontFamily: _font,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A softly pulsing dot that says the request is still open.
class _LiveBadge extends StatefulWidget {
  final String label;
  const _LiveBadge({required this.label});

  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the phone's "reduce motion" setting.
    if (MediaQuery.of(context).disableAnimations) {
      _pulse.stop();
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween(begin: 0.35, end: 1.0).animate(_pulse),
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            widget.label,
            style: const TextStyle(
              fontFamily: _font,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Map preview: the hospital on our own map, tap for directions ────────────

class _MapPreview extends StatelessWidget {
  final EmergencyRequest request;
  final bool showMap;
  const _MapPreview({required this.request, required this.showMap});

  @override
  Widget build(BuildContext context) {
    final centre = CentreModel.mock.firstWhere(
      (c) => c.id == request.centreId,
      orElse: () => CentreModel.mock.first,
    );
    final point = LatLng(centre.lat, centre.lng);
    void openDirections() => Navigator.pushNamed(context, AppRoutes.route);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          color: AppColors.infoLight,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            if (showMap)
              FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: 15,
                  // A still preview: tapping opens full directions instead.
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                  onTap: (_, _) => openDirections(),
                ),
                children: [
                  osmTileLayer(),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on,
                          size: 44,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  osmAttribution(),
                ],
              )
            else
              const Center(
                child: Icon(
                  Icons.map_outlined,
                  size: 40,
                  color: AppColors.info,
                ),
              ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Material(
                color: AppColors.surface,
                elevation: 2,
                borderRadius: BorderRadius.circular(99),
                child: InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: openDirections,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions, size: 18, color: AppColors.info),
                        SizedBox(width: 6),
                        Text(
                          'Get Directions',
                          style: TextStyle(
                            fontFamily: _font,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.info,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickFacts extends StatelessWidget {
  final EmergencyRequest request;
  const _QuickFacts({required this.request});

  @override
  Widget build(BuildContext context) {
    final centre = CentreModel.mock
        .where((c) => c.id == request.centreId)
        .firstOrNull;
    return Row(
      children: [
        _Fact(
          icon: Icons.near_me_outlined,
          value: '${request.distanceKm} km',
          label: 'Away',
        ),
        const SizedBox(width: 10),
        _Fact(
          icon: Icons.directions_car_outlined,
          value: '~${request.driveMinutes} min',
          label: 'Drive',
        ),
        const SizedBox(width: 10),
        _Fact(
          icon: Icons.schedule,
          value: centre?.open24h == true ? '24 hours' : 'Open',
          label: 'Hours',
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _Fact({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontFamily: _font,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontFamily: _font,
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Eligibility checklist ───────────────────────────────────────────────────

class _EligibilityCard extends StatelessWidget {
  final EligibilityCheck eligibility;
  const _EligibilityCard({required this.eligibility});

  @override
  Widget build(BuildContext context) {
    final ok = eligibility.isEligible;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ok ? AppColors.successBorder : AppColors.errorBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.verified_rounded : Icons.error_outline_rounded,
                color: ok ? AppColors.success : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                ok ? "You're a match!" : 'Not a match right now',
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ok ? AppColors.success : AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'We checked these for you:',
            style: TextStyle(
              fontFamily: _font,
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          _EligRow(
            passed: eligibility.bloodTypeMatch,
            label: 'Your blood type matches',
          ),
          _EligRow(
            passed: eligibility.cooldownPassed,
            label: 'Rest period since last donation is over',
            failReason: eligibility.cooldownFailReason,
          ),
          _EligRow(
            passed: eligibility.ageEligible,
            label: 'Age is between 18 and 65',
          ),
        ],
      ),
    );
  }
}

class _EligRow extends StatelessWidget {
  final bool passed;
  final String label;
  final String? failReason;
  const _EligRow({required this.passed, required this.label, this.failReason});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: passed ? AppColors.successLight : AppColors.errorLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              passed ? Icons.check_rounded : Icons.close_rounded,
              size: 15,
              color: passed ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontFamily: _font,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (!passed && failReason != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    failReason!,
                    style: const TextStyle(
                      fontFamily: _font,
                      fontSize: 12,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown when no request needs this donor. A calm, centred message.
class _EmptyEmergency extends StatelessWidget {
  const _EmptyEmergency();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
              color: AppColors.successLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 44,
              color: AppColors.success,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'No emergencies right now',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'When a hospital needs your blood type, it shows up here. '
            'Thank you for being ready.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final String title;
  final String body;
  const _NoticeCard({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        border: Border.all(color: AppColors.warningBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.warning,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: _font,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontFamily: _font,
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
