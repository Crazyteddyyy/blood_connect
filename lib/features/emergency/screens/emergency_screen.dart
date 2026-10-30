import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../app/routes.dart';
import '../emergency_request_model.dart';
import '../eligibility_check_model.dart';

class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // In production, these come from the route args / Provider.
    // For now, use mock data so the UI is fully testable.
    final request = EmergencyRequest.mock;
    final eligibility = EligibilityCheck.eligible; // switch to .ineligible to preview that state

    return eligibility.isEligible
        ? _EligibleView(request: request, eligibility: eligibility)
        : _IneligibleView(request: request, eligibility: eligibility);
  }
}

// ─────────────────────────────────────────────
// ELIGIBLE STATE
// ─────────────────────────────────────────────
class _EligibleView extends StatelessWidget {
  final EmergencyRequest request;
  final EligibilityCheck eligibility;

  const _EligibleView({required this.request, required this.eligibility});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Emergency Request'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context, AppRoutes.home, (r) => false),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _UrgentBanner(request: request),
            const SizedBox(height: 14),
            _HospitalCard(request: request),
            const SizedBox(height: 14),
            _MapMock(),
            const SizedBox(height: 14),
            _EligibilityCard(eligibility: eligibility),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.donateConfirmed),
              icon: const Icon(Icons.favorite_rounded),
              label: const Text('I Will Donate'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                  context, AppRoutes.home, (r) => false),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primary),
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text('Decline', style: AppTextStyles.labelLarge),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// INELIGIBLE STATE
// ─────────────────────────────────────────────
class _IneligibleView extends StatelessWidget {
  final EmergencyRequest request;
  final EligibilityCheck eligibility;

  const _IneligibleView({required this.request, required this.eligibility});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Emergency Request'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context, AppRoutes.home, (r) => false),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _UrgentBanner(request: request),
            const SizedBox(height: 14),
            _HospitalCard(request: request),
            const SizedBox(height: 14),
            _EligibilityCard(eligibility: eligibility),
            const SizedBox(height: 14),
            _NoticeCard(
              icon: Icons.warning_amber_rounded,
              iconColor: AppColors.warning,
              backgroundColor: const Color(0xFFFFF3E0),
              borderColor: const Color(0xFFFFE0B2),
              title: 'Cannot donate right now',
              body: 'You are in the 56-day recovery period. Donating before it ends is unsafe.',
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: null, // disabled
              icon: const Icon(Icons.block_rounded),
              label: const Text('Cannot Donate — Not Eligible'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary.withValues(alpha: 0.4),
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
                disabledForegroundColor: Colors.white.withValues(alpha: 0.7),
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                  context, AppRoutes.home, (r) => false),
              child: Text('Back to Home',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.textSecondary,
                  )),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────

class _UrgentBanner extends StatelessWidget {
  final EmergencyRequest request;
  const _UrgentBanner({required this.request});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        border: Border.all(color: AppColors.errorBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.emergency_rounded, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'URGENT: ${request.bloodGroup} Blood Needed',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${request.hospitalName} · Posted ${request.minutesAgoLabel}',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HospitalCard extends StatelessWidget {
  final EmergencyRequest request;
  const _HospitalCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(request.hospitalName, style: AppTextStyles.titleMedium),
            const SizedBox(height: 4),
            Text(request.hospitalAddress,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                _Chip(request.bloodGroup, AppColors.errorLight, AppColors.primary),
                _Chip('${request.distanceKm} km', AppColors.infoLight, AppColors.info),
                if (request.isUrgent)
                  _Chip('Urgent', const Color(0xFFFFF3E0), const Color(0xFFE65100)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  const _Chip(this.label, this.bg, this.fg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(label,
          style: AppTextStyles.labelSmall.copyWith(color: fg, fontWeight: FontWeight.w700)),
    );
  }
}

class _MapMock extends StatelessWidget {
  const _MapMock();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9), Color(0xFFA5D6A7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC8E6C9)),
      ),
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_hospital_rounded, color: Color(0xFF2E7D32), size: 32),
                const SizedBox(height: 4),
                Text('Map preview',
                    style: AppTextStyles.bodySmall.copyWith(color: const Color(0xFF2E7D32))),
                Text('(Live map uses Google Maps)',
                    style: AppTextStyles.labelSmall.copyWith(color: const Color(0xFF4CAF50))),
              ],
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('2.4 km',
                  style: AppTextStyles.labelSmall.copyWith(
                      color: const Color(0xFF1B5E20), fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EligibilityCard extends StatelessWidget {
  final EligibilityCheck eligibility;
  const _EligibilityCard({required this.eligibility});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('YOUR ELIGIBILITY',
                style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                    letterSpacing: 0.5,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _EligRow(
              passed: eligibility.bloodTypeMatch,
              label: 'Blood type match (${eligibility.bloodTypeMatch ? 'O−' : 'mismatch'})',
            ),
            const Divider(height: 1),
            _EligRow(
              passed: eligibility.cooldownPassed,
              label: '56-day cooldown passed',
              failReason: eligibility.cooldownFailReason,
            ),
            const Divider(height: 1),
            _EligRow(
              passed: eligibility.ageEligible,
              label: 'Age eligible (18–65)',
            ),
          ],
        ),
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: passed ? AppColors.successLight : AppColors.errorLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              passed ? Icons.check_rounded : Icons.close_rounded,
              size: 16,
              color: passed ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600)),
                if (failReason != null) ...[
                  const SizedBox(height: 2),
                  Text(failReason!,
                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.primary)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final Color borderColor;
  final String title;
  final String body;

  const _NoticeCard({
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTextStyles.labelMedium
                        .copyWith(color: iconColor, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(body,
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
