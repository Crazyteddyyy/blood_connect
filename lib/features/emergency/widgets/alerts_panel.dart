import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../hospital/hospital_models.dart';
import '../emergency_feed.dart';
import '../emergency_request_model.dart';

/// Opens the alerts list as a drop-down card under the bell, like the
/// notification panel in most apps. Opening it marks every alert as seen.
///
/// [onOpen] runs when the donor taps an alert (or "See all"), after the card
/// closes. It gets the request, or null for "See all".
Future<void> showAlertsPanel(
  BuildContext context, {
  required EmergencyFeed feed,
  required void Function(HospitalRequest? request) onOpen,
}) async {
  // Remember what was new before marking it seen, so the dots still show.
  final newIds = {
    for (final r in feed.alerts)
      if (feed.isUnseen(r)) r.id,
  };
  feed.markAllSeen();

  final picked = await showGeneralDialog<_Pick>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close alerts',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, _) => _PanelFrame(feed: feed, newIds: newIds),
    transitionBuilder: (ctx, animation, _, child) {
      if (MediaQuery.disableAnimationsOf(ctx)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.95, end: 1.0).animate(curved),
          alignment: Alignment.topRight,
          child: child,
        ),
      );
    },
  );
  if (picked != null) onOpen(picked.request);
}

/// What the donor tapped. A null request means "See all".
class _Pick {
  final HospitalRequest? request;
  const _Pick(this.request);
}

/// Places the card under the app bar, on the right, where the bell is.
class _PanelFrame extends StatelessWidget {
  final EmergencyFeed feed;
  final Set<String> newIds;
  const _PanelFrame({required this.feed, required this.newIds});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight - 4;
    final width = (size.width - 24).clamp(0.0, 380.0);
    return Stack(
      children: [
        Positioned(
          top: top,
          right: 12,
          width: width,
          child: Material(
            color: AppColors.surface,
            elevation: 8,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: size.height * 0.6),
              // Stays live: a request that arrives now shows up here too.
              child: ListenableBuilder(
                listenable: feed,
                builder: (context, _) =>
                    _PanelBody(alerts: feed.alerts, feed: feed, newIds: newIds),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PanelBody extends StatelessWidget {
  final List<HospitalRequest> alerts;
  final EmergencyFeed feed;
  final Set<String> newIds;
  const _PanelBody({
    required this.alerts,
    required this.feed,
    required this.newIds,
  });

  @override
  Widget build(BuildContext context) {
    final fresh = alerts.where((r) => newIds.contains(r.id)).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
          child: Row(
            children: [
              const Text(
                'Alerts',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              if (fresh > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorLight,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '$fresh new',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Close',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        if (alerts.isEmpty)
          const _Empty()
        else
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: alerts.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 68),
              itemBuilder: (context, i) => _AlertRow(
                request: alerts[i],
                isNew: newIds.contains(alerts[i].id),
                mine: feed.myResponse(alerts[i]),
                onTap: () => Navigator.pop(context, _Pick(alerts[i])),
              ),
            ),
          ),
        if (alerts.isNotEmpty) ...[
          const Divider(height: 1),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              foregroundColor: AppColors.primary,
            ),
            onPressed: () => Navigator.pop(context, const _Pick(null)),
            child: const Text('Open Emergency tab'),
          ),
        ],
      ],
    );
  }
}

class _AlertRow extends StatelessWidget {
  final HospitalRequest request;
  final bool isNew;
  final DonorResponse? mine;
  final VoidCallback onTap;

  const _AlertRow({
    required this.request,
    required this.isNew,
    required this.mine,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = request;
    final shown = EmergencyRequest.fromRequest(r);
    final (urgencyFg, urgencyBg) = switch (r.urgency) {
      Urgency.critical => (AppColors.error, AppColors.errorLight),
      Urgency.high => (AppColors.warning, AppColors.warningLight),
      Urgency.today => (AppColors.info, AppColors.infoLight),
    };
    final answer = switch (mine?.status) {
      ResponseStatus.onTheWay => 'You said you will go',
      ResponseStatus.arrived => 'You arrived',
      ResponseStatus.donated => 'You donated. Thank you',
      ResponseStatus.cancelled => 'You pulled out',
      null => null,
    };

    return Material(
      color: isNew ? const Color(0xFFFFF6F6) : AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.errorLight,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  r.bloodGroup,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${r.bloodGroup} blood needed',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: isNew ? FontWeight.w800 : FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${shown.hospitalName} · ${shown.minutesAgoLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _Tag(r.urgency.label, urgencyFg, urgencyBg),
                        if (answer != null)
                          _Tag(
                            answer,
                            AppColors.success,
                            AppColors.successLight,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isNew)
                Container(
                  margin: const EdgeInsets.only(top: 6, left: 8),
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  const _Tag(this.text, this.fg, this.bg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(24, 28, 24, 32),
      child: Column(
        children: [
          Icon(Icons.notifications_none, size: 40, color: AppColors.textHint),
          SizedBox(height: 8),
          Text(
            'No alerts right now',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'When a hospital needs your blood type, it shows up here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
