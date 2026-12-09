import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../auth/auth_provider.dart';
import '../../emergency/emergency_feed.dart';
import '../../appointments/appointment_feed.dart';
import '../../appointments/appointment_model.dart';
import '../../map/centre_model.dart';
import '../donor_progress.dart';
import '../widgets/donor_status_cards.dart';
import '../widgets/featured_campaigns.dart';
import '../widgets/nearby_centre_card.dart';
import 'home_screen.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  /// True while a request this donor's blood can help is live. Offline
  /// (no live feed), the Emergency tab shows a sample, so the card stays.
  static bool _hasEmergency(BuildContext context) {
    try {
      final feed = Provider.of<EmergencyFeed>(context);
      return feed.loaded && feed.current != null;
    } on ProviderNotFoundException {
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final name = user?.name.split(' ').first ?? 'Donor';
    final donations = donationsOf(context);
    final litres = donations.fold<int>(0, (sum, d) => sum + d.volumeMl) / 1000;
    final eligibility = EligibilityStatus(donations);
    final upcoming = nextAppointment(
      appointmentFeedOf(context, listen: true)?.upcoming ??
          AppointmentModel.mockUpcoming,
    );

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting
          Text(
            'Hello, $name 👋',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ready to save a life today?',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),

          // Emergency card: opens the Emergency tab, so the nav bar stays.
          // Shown only while a request this donor can help is live.
          if (_hasEmergency(context)) ...[
            _EmergencyBanner(
              onTap: () {
                if (!HomeScreen.switchTab(context, HomeScreen.emergencyTab)) {
                  Navigator.pushNamed(context, AppConstants.routeEmergency);
                }
              },
            ),
            const SizedBox(height: 16),
          ],

          // Next appointment, then when they can donate again
          NextAppointmentCard(appointment: upcoming),
          const SizedBox(height: 12),
          EligibilityCard(status: eligibility, hasBooking: upcoming != null),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('openEligibilityQuiz'),
              onPressed: () => Navigator.pushNamed(
                context,
                AppConstants.routeEligibilityQuiz,
              ),
              icon: const Icon(Icons.fact_check_outlined, size: 18),
              label: const Text('Am I eligible? Take the quick quiz'),
            ),
          ),
          const SizedBox(height: 16),

          // Quick actions
          Text(
            'Quick Actions',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          // IntrinsicHeight + stretch: all tiles match the tallest one,
          // so a one-line label ("Campaigns") isn't shorter than two-line ones.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.calendar_today_outlined,
                    label: 'Book\nAppointment',
                    color: AppColors.infoLight,
                    iconColor: AppColors.info,
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppConstants.routeBookAppointment,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.history,
                    label: 'Donation\nHistory',
                    color: AppColors.successLight,
                    iconColor: AppColors.success,
                    onTap: () =>
                        Navigator.pushNamed(context, AppConstants.routeHistory),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.campaign_outlined,
                    label: 'Campaigns',
                    color: AppColors.warningLight,
                    iconColor: AppColors.warning,
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppConstants.routeCampaigns,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Featured campaigns (blood-type matches first)
          FeaturedCampaigns(bloodGroup: user?.bloodGroup),
          const SizedBox(height: 24),

          // Your impact: donor level + stats (counted like History and Profile)
          Text(
            'Your Impact',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          DonorBadgeCard(donations: donations.length),
          const SizedBox(height: 12),
          _StatsCard(
            donations: donations.length,
            livesSaved: donations.length * 3,
            litres: litres,
          ),
          const SizedBox(height: 24),

          // Nearby centres
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Nearby Centres',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pushNamed(context, AppConstants.routeNearbyMap),
                child: Text(
                  'View map',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Name and hours come from the same centre list the map uses.
          NearbyCentreCard(
            centre: CentreModel.byId('hkl')!,
            distance: '2.4 km',
          ),
          const SizedBox(height: 8),
          NearbyCentreCard(
            centre: CentreModel.byId('pdn')!,
            distance: '4.1 km',
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _EmergencyBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _EmergencyBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.primaryDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Emergency Request',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'A patient needs your blood type urgently.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.chevron_right, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: iconColor,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final int donations;
  final int livesSaved;
  final double litres;

  const _StatsCard({
    required this.donations,
    required this.livesSaved,
    required this.litres,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _Stat(value: '$donations', label: 'Donations'),
          _divider(),
          _Stat(value: '$livesSaved', label: 'Lives Saved'),
          _divider(),
          _Stat(value: '${litres.toStringAsFixed(1)} L', label: 'Donated'),
        ],
      ),
    );
  }

  Widget _divider() => Container(
    width: 1,
    height: 40,
    color: AppColors.divider,
    margin: const EdgeInsets.symmetric(horizontal: 16),
  );
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
