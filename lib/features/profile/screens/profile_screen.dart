import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/theme_mode_picker.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/services/location_service.dart';
import '../../auth/auth_provider.dart';
import '../location_sharing.dart';
import '../widgets/delete_account_dialog.dart';
import '../../auth/user_model.dart';
import '../../appointments/appointment_feed.dart';
import '../../home/donor_progress.dart';
import '../../home/widgets/donor_status_cards.dart';

const _font = 'Inter';

/// The Profile tab. No back button: the bottom nav is the way out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Mock settings — kept in memory until the backend stores them.
  bool _locationSharing = true;

  /// The Location Sharing switch. Online it asks for permission and shares
  /// an area with hospitals. Offline it is just a local switch.
  Future<void> _toggleSharing(bool on) async {
    final sharing = locationSharingOf(context, listen: false);
    if (sharing == null) {
      setState(() => _locationSharing = on);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final ok = await sharing.setEnabled(on);
    if (!ok && on) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (sharing.problem) {
            LocationAccess.deniedForever => 'Location is blocked. Allow it in your phone or browser settings.',
            LocationAccess.serviceOff =>
              'Location is switched off on this device.',
            _ =>
              'We could not get your location. Please allow it and try again.',
          }),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    // Find out if the email is verified yet. Quiet if it cannot be asked.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthProvider>().refreshEmailVerified();
    });
  }

  Future<void> _sendVerification() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await auth.sendVerificationEmail();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Email sent. Open the link, then tap "I have verified".'
              : auth.errorMessage ?? 'Could not send the email.',
        ),
      ),
    );
  }

  Future<void> _checkVerified() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await auth.refreshEmailVerified();
    if (auth.emailVerified != true) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Not verified yet. Open the link in the email first.'),
        ),
      );
    }
  }

  void _editProfile() => Navigator.pushNamed(context, AppRoutes.editProfile);
  void _history() => Navigator.pushNamed(context, AppRoutes.history);

  Future<void> _deleteAccount() async {
    final deleted = await DeleteAccountDialog.show(context);
    if (deleted != true || !mounted) return;
    final nav = Navigator.of(context);
    nav.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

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

  /// Saves a Profile switch. The switch moves at once. If saving fails it
  /// moves back and says why.
  Future<void> _savePreference({bool? alertsOn, bool? remindersOn}) async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await auth.setPreferences(
      alertsOn: alertsOn,
      remindersOn: remindersOn,
    );
    if (!ok && mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage ?? 'Could not save the setting.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final records = donationsOf(context);
    final totalMl = records.fold<int>(0, (sum, r) => sum + r.volumeMl);
    final sharing = locationSharingOf(context);
    final shareOn = sharing?.enabled ?? _locationSharing;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        centerTitle: false,
        title: Text(
          'Profile',
          style: TextStyle(
            fontFamily: _font,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _IdentityCard(
            user: user,
            eligibility: EligibilityStatus(records),
            onEdit: _editProfile,
          ),
          if (context.watch<AuthProvider>().emailVerified == false) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('verifyEmailCard'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Verify your email',
                    style: TextStyle(
                      fontFamily: _font,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'We sent a link to your email. Open it to prove the '
                    'address is yours.',
                    style: TextStyle(fontFamily: _font, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: _sendVerification,
                        child: const Text('Send again'),
                      ),
                      TextButton(
                        onPressed: _checkVerified,
                        child: const Text('I have verified'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              _StatTile(
                icon: Icons.bloodtype_outlined,
                color: AppColors.primary,
                value: '${records.length}',
                label: 'Donations',
                onTap: _history,
              ),
              const SizedBox(width: 10),
              _StatTile(
                icon: Icons.water_drop_outlined,
                color: AppColors.info,
                value: '${(totalMl / 1000).toStringAsFixed(1)} L',
                label: 'Donated',
                onTap: _history,
              ),
              const SizedBox(width: 10),
              _StatTile(
                icon: Icons.favorite_outline,
                color: AppColors.success,
                // One donation can help up to 3 patients.
                value: '${records.length * 3}',
                label: 'Lives helped',
                onTap: _history,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Same card as Home. Tap it to see every level.
          DonorBadgeCard(donations: records.length),

          const _SectionHeader('Account'),
          _Group(
            children: [
              _NavRow(
                icon: Icons.person_outline,
                color: AppColors.info,
                label: 'Edit Profile',
                subtitle: 'Photo, name and phone',
                onTap: _editProfile,
              ),
              _NavRow(
                icon: Icons.history,
                color: AppColors.success,
                label: 'Donation History',
                trailing: '${records.length}',
                onTap: _history,
              ),
            ],
          ),

          const _SectionHeader('Appearance'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: const ThemeModePicker(),
          ),

          const _SectionHeader('Notifications'),
          _Group(
            children: [
              _SwitchRow(
                icon: Icons.notifications_active_outlined,
                color: AppColors.primary,
                label: 'Emergency Alerts',
                subtitle: 'When a patient near you needs your blood type',
                value: user.alertsOn,
                onChanged: (v) => _savePreference(alertsOn: v),
              ),
              _SwitchRow(
                icon: Icons.event_outlined,
                color: AppColors.warning,
                label: 'Appointment Reminders',
                subtitle: 'The day before each booking',
                value: user.remindersOn,
                onChanged: (v) => _savePreference(remindersOn: v),
              ),
            ],
          ),
          if (!user.alertsOn)
            const _Warning('With alerts off, you may miss urgent requests.'),

          const _SectionHeader('Privacy'),
          _Group(
            children: [
              _SwitchRow(
                icon: Icons.location_on_outlined,
                color: AppColors.success,
                label: 'Location Sharing',
                subtitle: sharing == null
                    ? 'Matches you with requests and centres near you'
                    : 'Hospitals see your area (about 1 km), never your '
                          'exact spot',
                value: shareOn,
                onChanged: _toggleSharing,
              ),
            ],
          ),
          if (!shareOn)
            const _Warning(
              'With location off, we can\'t find requests near you.',
            ),

          const SizedBox(height: 24),
          _Group(
            children: [
              _NavRow(
                icon: Icons.logout,
                color: AppColors.error,
                label: 'Log Out',
                destructive: true,
                onTap: _logout,
              ),
              _NavRow(
                icon: Icons.delete_forever_outlined,
                color: AppColors.error,
                label: 'Delete My Account',
                subtitle: 'Removes your profile and data for good',
                destructive: true,
                onTap: _deleteAccount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Top card: photo, name, blood type, can donate or not ────────────────────
class _IdentityCard extends StatelessWidget {
  final UserModel user;
  final EligibilityStatus eligibility;
  final VoidCallback onEdit;

  const _IdentityCard({
    required this.user,
    required this.eligibility,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final ready = eligibility.canDonate;
    final next = eligibility.nextDate;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Tap the photo to change it.
          Semantics(
            button: true,
            label: 'Edit profile photo',
            excludeSemantics: true,
            child: InkWell(
              onTap: onEdit,
              customBorder: const CircleBorder(),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  UserAvatar(
                    name: user.name,
                    photoUrl: user.photoUrl,
                    size: 84,
                    background: AppColors.errorLight,
                    foreground: AppColors.primary,
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(
                        Icons.photo_camera_outlined,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            user.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            user.email,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _Chip(
                icon: Icons.bloodtype,
                text: 'Blood type ${user.bloodGroup}',
                fg: AppColors.primary,
                bg: AppColors.errorLight,
              ),
              ready || next == null
                  ? _Chip(
                      icon: Icons.check_circle,
                      text: 'Can donate now',
                      fg: AppColors.success,
                      bg: AppColors.successLight,
                    )
                  : _Chip(
                      icon: Icons.schedule,
                      text: 'Donate again ${shortDate(next)}',
                      fg: AppColors.warning,
                      bg: AppColors.warningLight,
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color fg;
  final Color bg;

  const _Chip({
    required this.icon,
    required this.text,
    required this.fg,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            text,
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

// ── Stats ────────────────────────────────────────────────────────────────────
class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback onTap;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: TextStyle(
                    fontFamily: _font,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: _font,
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Grouped rows ─────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: _font,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

/// A white card of rows with thin lines between them.
class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(height: 1, indent: 62, color: AppColors.border),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _RowIcon(this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _RowText extends StatelessWidget {
  final String label;
  final String? subtitle;
  final Color? color;

  const _RowText({required this.label, this.subtitle, this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: _font,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color ?? AppColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 1),
          Text(
            subtitle!,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }
}

class _NavRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String? subtitle;

  /// Small grey value on the right, like a count.
  final String? trailing;
  final bool destructive;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              _RowIcon(icon, color),
              const SizedBox(width: 14),
              Expanded(
                child: _RowText(
                  label: label,
                  subtitle: subtitle,
                  color: destructive ? AppColors.error : AppColors.textPrimary,
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    trailing!,
                    style: TextStyle(
                      fontFamily: _font,
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              if (!destructive)
                Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tap anywhere on the row to flip the switch, not just the switch itself.
class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              _RowIcon(icon, color),
              const SizedBox(width: 14),
              Expanded(
                child: _RowText(label: label, subtitle: subtitle),
              ),
              const SizedBox(width: 8),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.success,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  final String text;
  const _Warning(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.warning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: _font,
                fontSize: 12,
                color: AppColors.warning,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
