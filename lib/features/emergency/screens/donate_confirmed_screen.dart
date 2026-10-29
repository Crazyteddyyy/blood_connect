import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../app/routes.dart';

class DonateConfirmedScreen extends StatelessWidget {
  const DonateConfirmedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Donation Confirmed'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          // Back from Donate Confirmed always goes to Home, not back into the emergency flow.
          onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context, AppRoutes.home, (r) => false),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Success ring ──
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.successBorder, width: 3),
                ),
                child: const Icon(Icons.favorite_rounded,
                    color: AppColors.success, size: 44),
              ),
            ),
            const SizedBox(height: 16),
            Text('Thank You!', style: AppTextStyles.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              'Hospital Kuala Lumpur has been notified you are on your way.',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // ── What happens next ──
            Card(
              elevation: 1,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('WHAT HAPPENS NEXT',
                        style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                            letterSpacing: 0.5,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 14),
                    ..._steps.map((s) => _StepItem(number: s.$1, text: s.$2)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ── Before you go notice ──
            _NoticeBox(
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFE65100),
              bg: const Color(0xFFFFF3E0),
              border: const Color(0xFFFFE0B2),
              title: 'Before you go',
              body: 'Drink water · Eat a light meal · Bring your IC or passport',
            ),
            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.route),
              icon: const Icon(Icons.map_rounded),
              label: const Text('Get Directions to Hospital'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                  context, AppRoutes.home, (r) => false),
              child: Text('Back to Home',
                  style: AppTextStyles.labelLarge.copyWith(color: AppColors.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }

  static const _steps = [
    (1, 'Head to Hospital KL — Emergency Blood Unit, Ground Floor.'),
    (2, 'Show your Blood Connect ID at the reception counter.'),
    (3, 'A nurse will screen you (5 min) before proceeding.'),
    (4, 'Donation takes ~10 min. Rest for 15 min after.'),
  ];
}

class _StepItem extends StatelessWidget {
  final int number;
  final String text;
  const _StepItem({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text('$number',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  final Color border;
  final String title;
  final String body;

  const _NoticeBox({
    required this.icon,
    required this.color,
    required this.bg,
    required this.border,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTextStyles.labelMedium
                        .copyWith(color: color, fontWeight: FontWeight.w700)),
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
