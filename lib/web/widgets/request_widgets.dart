import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/hospital/hospital_models.dart';

/// "Just now", "4 min ago", "2 hours ago", "Yesterday", "3 days ago".
String timeAgo(DateTime then, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(then);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) {
    return diff.inHours == 1 ? '1 hour ago' : '${diff.inHours} hours ago';
  }
  if (diff.inDays == 1) return 'Yesterday';
  return '${diff.inDays} days ago';
}

/// Open / Partly filled / Fulfilled / Closed, coloured.
class StatusPill extends StatelessWidget {
  final RequestStatus status;
  const StatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (status) {
      RequestStatus.open => (AppColors.error, AppColors.errorLight),
      RequestStatus.partlyFilled => (AppColors.warning, AppColors.warningLight),
      RequestStatus.fulfilled => (AppColors.success, AppColors.successLight),
      RequestStatus.closed => (AppColors.textSecondary, AppColors.background),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(
        status.label,
        style:
            TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// The blood type in a small red tag.
class BloodTypeTag extends StatelessWidget {
  final String type;
  const BloodTypeTag(this.type, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(vertical: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        type,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

/// A thin bar plus "2/5".
class RequestProgress extends StatelessWidget {
  final HospitalRequest request;
  const RequestProgress(this.request, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${request.donated} of ${request.donorsNeeded} donated',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 90,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: request.progress,
                minHeight: 6,
                backgroundColor: AppColors.divider,
                valueColor: AlwaysStoppedAnimation(
                  request.status == RequestStatus.closed
                      ? AppColors.textHint
                      : AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text('${request.donated}/${request.donorsNeeded}'),
        ],
      ),
    );
  }
}
