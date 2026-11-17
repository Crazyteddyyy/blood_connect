import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_models.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/appointments/appointment_model.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/home/donor_progress.dart';
import '../../features/map/centre_model.dart';
import '../admin_shell.dart';
import '../widgets/request_widgets.dart';
import '../widgets/stat_card.dart';
import 'outcome_pill.dart';
import 'publish_request_dialog.dart';
import '../widgets/page_banner.dart';

/// The admin's first page: the key numbers, what needs doing, today's
/// bookings, and what changed lately.
class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  static AdminPage _pageFor(AttentionKind kind) => switch (kind) {
    AttentionKind.requestNeedsDonors => AdminPage.requests,
    AttentionKind.appointmentsToMark => AdminPage.appointments,
    AttentionKind.appointmentWarnings => AdminPage.appointments,
  };

  static (IconData, Color) _iconFor(AttentionKind kind) => switch (kind) {
    AttentionKind.requestNeedsDonors => (
      Icons.emergency_outlined,
      AppColors.error,
    ),
    AttentionKind.appointmentsToMark => (
      Icons.event_busy_outlined,
      AppColors.warning,
    ),
    AttentionKind.appointmentWarnings => (
      Icons.warning_amber_rounded,
      AppColors.warning,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final user = context.watch<AuthProvider>().user;
    final bank = CentreModel.byId(bloodBankCentreId)?.name ?? '';
    void go(AdminPage p) => AdminShell.goTo(context, p);

    final attention = admin.attentionItems;
    final today = admin.todaysAppointments;
    final activity = admin.recentActivity.take(6).toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageBanner(
          icon: Icons.waving_hand,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, ${user?.name ?? ''}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(bank),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => publishAndAnnounce(context),
                icon: const Icon(Icons.add),
                label: const Text('Publish Request'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            StatCard(
              label: 'Registered donors',
              icon: Icons.favorite_border,
              value: '${admin.totalDonors}',
              onTap: () => go(AdminPage.donors),
            ),
            StatCard(
              label: 'Eligible to donate now',
              icon: Icons.verified_outlined,
              color: AppColors.success,
              value: '${admin.countWhere(DonorStatus.eligible)}',
              onTap: () => go(AdminPage.donors),
            ),
            StatCard(
              label: 'Open emergency requests',
              icon: Icons.notifications_active_outlined,
              value: '${admin.activeRequestCount}',
              onTap: () => go(AdminPage.requests),
            ),
            StatCard(
              label: 'Upcoming appointments',
              icon: Icons.event_available_outlined,
              color: AppColors.info,
              value: '${admin.upcomingAppointments.length}',
              onTap: () => go(AdminPage.appointments),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _Section(
          title: 'Needs attention',
          child: attention.isEmpty
              ? const ListTile(
                  leading: Icon(Icons.check_circle, color: AppColors.success),
                  title: Text('All clear'),
                  subtitle: Text('Nothing needs you right now.'),
                )
              : Column(
                  children: [
                    for (final item in attention)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _iconFor(item.kind).$2
                              .withValues(alpha: 0.12),
                          child: Icon(
                            _iconFor(item.kind).$1,
                            color: _iconFor(item.kind).$2,
                          ),
                        ),
                        title: Text(item.message),
                        trailing: TextButton(
                          onPressed: () => go(_pageFor(item.kind)),
                          child: const Text('View'),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _Section(
          title: "Today's appointments",
          trailing: TextButton(
            onPressed: () => go(AdminPage.appointments),
            child: const Text('Open all'),
          ),
          child: today.isEmpty
              ? const ListTile(title: Text('No appointments today.'))
              : Column(
                  children: [
                    for (final a in today)
                      ListTile(
                        title: Text(
                          admin.donorById(a.donorId)?.name ?? a.donorId,
                        ),
                        subtitle: Text(
                          '${timeLabel(a.dateTime)} · '
                          '${a.type.label} · '
                          '${CentreModel.byId(a.centreId)?.name ?? a.centreId}',
                        ),
                        trailing: AppointmentOutcomePill(a.status),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'Recent activity',
          child: activity.isEmpty
              ? const ListTile(
                  title: Text('Nothing yet.'),
                  subtitle: Text('Changes you make will show up here.'),
                )
              : Column(
                  children: [
                    for (final e in activity)
                      ListTile(
                        title: Text(_activityText(admin, e)),
                        subtitle: Text('by ${e.by} · ${timeAgo(e.at)}'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  /// "Jayson Wong: Account disabled", or just the message.
  static String _activityText(AdminProvider admin, AuditEntry e) {
    final donor = e.donorId == null ? null : admin.donorById(e.donorId!);
    return donor == null ? e.message : '${donor.name}: ${e.message}';
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;
  const _Section({required this.title, this.trailing, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          const Divider(height: 1),
          child,
        ],
      ),
    );
  }
}
