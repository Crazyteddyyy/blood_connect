import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class RouteScreen extends StatefulWidget {
  const RouteScreen({super.key});

  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen> {
  int _selectedRoute = 0; // 0 = fastest, 1 = alternate

  static const _routes = [
    _RouteOption(
      label: 'Fastest Route',
      detail: 'Via Jalan Pahang · Light traffic',
      minutes: 8,
    ),
    _RouteOption(
      label: 'Alternate Route',
      detail: 'Via MRR2 · Avoid toll',
      minutes: 12,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Route to Hospital'),
      ),
      body: Column(
        children: [
          // ── Map mock ──
          Container(
            height: 200,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9), Color(0xFFA5D6A7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                // Animated route line
                Center(
                  child: CustomPaint(
                    size: const Size(double.infinity, 200),
                    painter: _RoutePainter(),
                  ),
                ),
                // Hospital pin
                const Positioned(
                  top: 30,
                  left: 120,
                  child: Icon(Icons.local_hospital_rounded,
                      color: Color(0xFF2E7D32), size: 28),
                ),
                // User pin
                const Positioned(
                  bottom: 24,
                  right: 48,
                  child: Icon(Icons.location_on_rounded,
                      color: Color(0xFFD32F2F), size: 26),
                ),
                // ETA label
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08), blurRadius: 4)
                      ],
                    ),
                    child: Text(
                      '${_routes[_selectedRoute].minutes} min ETA',
                      style: AppTextStyles.labelSmall.copyWith(
                          color: const Color(0xFF1B5E20), fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Details ──
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Stats row
                  Row(
                    children: [
                      _StatBox(value: '2.4', label: 'km'),
                      const SizedBox(width: 10),
                      _StatBox(value: '${_routes[_selectedRoute].minutes}', label: 'min'),
                      const SizedBox(width: 10),
                      _StatBox(value: 'Via', label: 'Jln Pahang'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Notice
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.infoLight,
                      border: Border.all(color: AppColors.infoBorder),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded,
                            color: AppColors.info, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Live navigation',
                                  style: AppTextStyles.labelMedium.copyWith(
                                      color: AppColors.info, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(
                                'In the app, this launches Waze or Google Maps with the hospital coordinates pre-loaded.',
                                style: AppTextStyles.bodySmall
                                    .copyWith(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Route options
                  ..._routes.asMap().entries.map((e) {
                    final i = e.key;
                    final r = e.value;
                    final selected = _selectedRoute == i;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedRoute = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.errorLight : Colors.white,
                          border: Border.all(
                            color: selected ? AppColors.primary : AppColors.border,
                            width: selected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              i == 0 ? Icons.directions_car_rounded : Icons.route_rounded,
                              size: 24,
                              color: selected ? AppColors.primary : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.label,
                                      style: AppTextStyles.labelMedium.copyWith(
                                          fontWeight: FontWeight.w700)),
                                  Text(r.detail,
                                      style: AppTextStyles.bodySmall
                                          .copyWith(color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            Text('${r.minutes} min',
                                style: AppTextStyles.titleMedium.copyWith(
                                    color: AppColors.primary, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 4),
                  ElevatedButton.icon(
                    // In production: launches url_launcher with maps deeplink
                    onPressed: () {},
                    icon: const Icon(Icons.navigation_rounded),
                    label: const Text('Start Navigation'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      textStyle: AppTextStyles.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value;
  final String label;
  const _StatBox({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(value,
                style: AppTextStyles.headlineSmall
                    .copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
            Text(label,
                style: AppTextStyles.labelSmall
                    .copyWith(color: AppColors.textMuted, letterSpacing: 0.3)),
          ],
        ),
      ),
    );
  }
}

class _RouteOption {
  final String label;
  final String detail;
  final int minutes;
  const _RouteOption({required this.label, required this.detail, required this.minutes});
}

/// Simple mock painter for the route line on the map.
class _RoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD32F2F).withValues(alpha: 0.7)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(size.width * 0.75, size.height * 0.8)
      ..lineTo(size.width * 0.55, size.height * 0.8)
      ..lineTo(size.width * 0.55, size.height * 0.45)
      ..lineTo(size.width * 0.35, size.height * 0.45)
      ..lineTo(size.width * 0.35, size.height * 0.18);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
