import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../auth/auth_provider.dart';
import '../../auth/user_model.dart';
import '../../history/donation_record_model.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Mock settings — kept in memory until the backend stores them.
  bool _locationSharing = true;
  bool _emergencyAlerts = true;
  bool _appointmentReminders = true;

  Future<void> _logout() async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Log out?',
      message: 'You will stop getting emergency alerts until you log in again.',
      confirmLabel: 'Log Out',
      isDestructive: true,
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    await context.read<AuthProvider>().logout();
    // Clear the whole stack so Back can't return to the logged-in app.
    nav.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final records = DonationRecord.mock;
    final totalMl = records.fold<int>(0, (sum, r) => sum + r.volumeMl);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Hero(user: user),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              children: [
                _StatBox(value: '${records.length}', label: 'DONATIONS'),
                const SizedBox(width: 10),
                _StatBox(
                  value: '${(totalMl / 1000).toStringAsFixed(1)}L',
                  label: 'DONATED',
                ),
                const SizedBox(width: 10),
                _StatBox(value: '${records.length * 3}', label: 'LIVES'),
              ],
            ),
          ),
          const _SectionHeader('Account'),
          _Card(
            children: [
              _NavRow(
                icon: Icons.person_outline,
                tint: AppColors.infoLight,
                iconColor: AppColors.info,
                label: 'Edit Profile',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.editProfile),
              ),
              _NavRow(
                icon: Icons.history,
                tint: AppColors.successLight,
                iconColor: AppColors.success,
                label: 'Donation History',
                onTap: () => Navigator.pushNamed(context, AppRoutes.history),
                last: true,
              ),
            ],
          ),
          const _SectionHeader('Settings'),
          _Card(
            children: [
              _SwitchRow(
                icon: Icons.location_on_outlined,
                tint: AppColors.successLight,
                iconColor: AppColors.success,
                label: 'Location Sharing',
                subtitle: 'Used to match you with nearby requests',
                value: _locationSharing,
                onChanged: (v) => setState(() => _locationSharing = v),
              ),
              _SwitchRow(
                icon: Icons.notifications_active_outlined,
                tint: AppColors.errorLight,
                iconColor: AppColors.primary,
                label: 'Emergency Alerts',
                value: _emergencyAlerts,
                onChanged: (v) => setState(() => _emergencyAlerts = v),
              ),
              _SwitchRow(
                icon: Icons.event_outlined,
                tint: AppColors.infoLight,
                iconColor: AppColors.info,
                label: 'Appointment Reminders',
                value: _appointmentReminders,
                onChanged: (v) => setState(() => _appointmentReminders = v),
                last: true,
              ),
            ],
          ),
          if (!_locationSharing || !_emergencyAlerts)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.warningBorder),
                ),
                child: Text(
                  'With this off, you may miss urgent requests near you.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Log Out'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error, width: 1.5),
                  textStyle: AppTextStyles.titleMedium,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Hero ─────────────────────────────────────────────────────────────────────
class _Hero extends StatelessWidget {
  final UserModel user;
  const _Hero({required this.user});

  @override
  Widget build(BuildContext context) {
    final initial = user.name.isNotEmpty ? user.name[0].toUpperCase() : '?';
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 28,
        20,
        28,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.2),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(
              initial,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            user.name,
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineLarge.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            user.email,
            style: AppTextStyles.bodySmall.copyWith(
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _HeroChip('🩸 ${user.bloodGroup} Donor'),
              _HeroChip(user.isEligible ? '✓ Eligible' : '✕ Not eligible yet'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final String text;
  const _HeroChip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: AppTextStyles.labelMedium.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ── Building blocks ──────────────────────────────────────────────────────────
class _StatBox extends StatelessWidget {
  final String value;
  final String label;
  const _StatBox({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTextStyles.displayMedium.copyWith(
                fontSize: 22,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Text(
        text.toUpperCase(),
        style: AppTextStyles.labelSmall.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(children: children),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color color;
  const _RowIcon(this.icon, this.tint, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

BoxDecoration _rowBorder(bool last) => BoxDecoration(
  border: last
      ? null
      : const Border(bottom: BorderSide(color: AppColors.border)),
);

class _NavRow extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;
  final bool last;

  const _NavRow({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.label,
    required this.onTap,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: _rowBorder(last),
        child: Row(
          children: [
            _RowIcon(icon, tint, iconColor),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: AppTextStyles.titleMedium)),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  const _SwitchRow({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: _rowBorder(last),
      child: Row(
        children: [
          _RowIcon(icon, tint, iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.titleMedium),
                if (subtitle != null)
                  Text(subtitle!, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.success,
          ),
        ],
      ),
    );
  }
}
