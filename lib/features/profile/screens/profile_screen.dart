import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/auth_provider.dart';
import '../../auth/user_model.dart';
import '../../history/donation_record_model.dart';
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
  bool _emergencyAlerts = true;
  bool _appointmentReminders = true;

  void _editProfile() => Navigator.pushNamed(context, AppRoutes.editProfile);
  void _history() => Navigator.pushNamed(context, AppRoutes.history);

  Future<void> _pickLanguage() async {
    final picked = await showModalBottomSheet<Locale>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (_) => _LanguageSheet(
        current: Localizations.localeOf(context),
      ),
    );
    if (picked == null || !mounted) return;
    await context.read<LocaleProvider>().setLocale(picked);
  }

  Future<void> _logout() async {
    final ok = await ConfirmationDialog.show(
      context,
      title: context.l10n.logOutTitle,
      message: context.l10n.logOutMessage,
      confirmLabel: context.l10n.logOut,
      cancelLabel: context.l10n.cancel,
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
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        centerTitle: false,
        title: Text(
          context.l10n.profileTitle,
          style: const TextStyle(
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
          const SizedBox(height: 12),
          Row(
            children: [
              _StatTile(
                icon: Icons.bloodtype_outlined,
                color: AppColors.primary,
                value: '${records.length}',
                label: context.l10n.statDonations,
                onTap: _history,
              ),
              const SizedBox(width: 10),
              _StatTile(
                icon: Icons.water_drop_outlined,
                color: AppColors.info,
                value: '${(totalMl / 1000).toStringAsFixed(1)} L',
                label: context.l10n.statDonated,
                onTap: _history,
              ),
              const SizedBox(width: 10),
              _StatTile(
                icon: Icons.favorite_outline,
                color: AppColors.success,
                // One donation can help up to 3 patients.
                value: '${records.length * 3}',
                label: context.l10n.statLivesHelped,
                onTap: _history,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Same card as Home. Tap it to see every level.
          DonorBadgeCard(donations: records.length),

          _SectionHeader(context.l10n.sectionAccount),
          _Group(
            children: [
              _NavRow(
                icon: Icons.person_outline,
                color: AppColors.info,
                label: context.l10n.editProfile,
                subtitle: context.l10n.editProfileSub,
                onTap: _editProfile,
              ),
              _NavRow(
                icon: Icons.history,
                color: AppColors.success,
                label: context.l10n.donationHistory,
                trailing: '${records.length}',
                onTap: _history,
              ),
              _NavRow(
                icon: Icons.language,
                color: AppColors.primary,
                label: context.l10n.language,
                trailing:
                    LocaleProvider.nameFor(Localizations.localeOf(context)),
                onTap: _pickLanguage,
              ),
            ],
          ),

          _SectionHeader(context.l10n.sectionNotifications),
          _Group(
            children: [
              _SwitchRow(
                icon: Icons.notifications_active_outlined,
                color: AppColors.primary,
                label: context.l10n.emergencyAlerts,
                subtitle: context.l10n.emergencyAlertsSub,
                value: _emergencyAlerts,
                onChanged: (v) => setState(() => _emergencyAlerts = v),
              ),
              _SwitchRow(
                icon: Icons.event_outlined,
                color: AppColors.warning,
                label: context.l10n.appointmentReminders,
                subtitle: context.l10n.appointmentRemindersSub,
                value: _appointmentReminders,
                onChanged: (v) => setState(() => _appointmentReminders = v),
              ),
            ],
          ),
          if (!_emergencyAlerts)
            _Warning(context.l10n.warnAlertsOff),

          _SectionHeader(context.l10n.sectionPrivacy),
          _Group(
            children: [
              _SwitchRow(
                icon: Icons.location_on_outlined,
                color: AppColors.success,
                label: context.l10n.locationSharing,
                subtitle: context.l10n.locationSharingSub,
                value: _locationSharing,
                onChanged: (v) => setState(() => _locationSharing = v),
              ),
            ],
          ),
          if (!_locationSharing)
            _Warning(context.l10n.warnLocationOff),

          const SizedBox(height: 24),
          _Group(
            children: [
              _NavRow(
                icon: Icons.logout,
                color: AppColors.error,
                label: context.l10n.logOut,
                destructive: true,
                onTap: _logout,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "26 Nov" in English, and the local style in other languages.
String _dayMonth(BuildContext context, DateTime d) {
  final code = Localizations.localeOf(context).languageCode;
  return code == 'en' ? shortDate(d) : DateFormat.MMMd(code).format(d);
}

/// Bottom sheet with one row per language. Pops the chosen [Locale].
class _LanguageSheet extends StatelessWidget {
  final Locale current;
  const _LanguageSheet({required this.current});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              context.l10n.languageSheetTitle,
              style: const TextStyle(
                fontFamily: _font,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          for (final lang in LocaleProvider.languages)
            Builder(builder: (context) {
              final selected = lang.locale.languageCode == current.languageCode;
              return ListTile(
                selected: selected,
                selectedColor: AppColors.primary,
                title: Text(
                  lang.name,
                  style: TextStyle(
                    fontFamily: _font,
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                trailing: selected
                    ? const Icon(Icons.check_circle, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(context, lang.locale),
              );
            }),
          const SizedBox(height: 8),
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
            label: context.l10n.editPhoto,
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
                      child: const Icon(Icons.photo_camera_outlined,
                          size: 16, color: AppColors.textSecondary),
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
            style: const TextStyle(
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
            style: const TextStyle(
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
                text: context.l10n.bloodTypeChip(user.bloodGroup),
                fg: AppColors.primary,
                bg: AppColors.errorLight,
              ),
              ready || next == null
                  ? _Chip(
                      icon: Icons.check_circle,
                      text: context.l10n.canDonateNow,
                      fg: AppColors.success,
                      bg: AppColors.successLight,
                    )
                  : _Chip(
                      icon: Icons.schedule,
                      text: context.l10n.donateAgain(_dayMonth(context, next)),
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
                  style: const TextStyle(
                    fontFamily: _font,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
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
        style: const TextStyle(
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
                const Divider(height: 1, indent: 62, color: AppColors.border),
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
  final Color color;

  const _RowText({
    required this.label,
    this.subtitle,
    this.color = AppColors.textPrimary,
  });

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
            color: color,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 1),
          Text(
            subtitle!,
            style: const TextStyle(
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
                    style: const TextStyle(
                      fontFamily: _font,
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              if (!destructive)
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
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
              Expanded(child: _RowText(label: label, subtitle: subtitle)),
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
          const Icon(Icons.warning_amber_rounded,
              size: 16, color: AppColors.warning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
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
