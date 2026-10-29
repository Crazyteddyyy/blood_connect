import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../campaign_model.dart';

/// Photo cover with category + title on a dark fade.
/// Box is 16:9 — same shape as the photos — so the full photo shows,
/// with no zoom-crop and no stretching.
class CampaignCover extends StatelessWidget {
  static const double aspectRatio = 16 / 9;

  final CampaignModel campaign;
  final double titleSize;
  final bool showStatus;
  const CampaignCover({
    super.key,
    required this.campaign,
    this.titleSize = 14,
    this.showStatus = true,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            campaign.coverImage,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: campaign.coverGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xB3000000), Colors.transparent],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  campaign.category.toUpperCase(),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  campaign.title,
                  style: AppTextStyles.titleLarge.copyWith(
                    color: Colors.white,
                    fontSize: titleSize,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          if (showStatus)
            Positioned(
              top: 10,
              right: 10,
              child: CampaignStatusBadge(status: campaign.status),
            ),
        ],
      ),
    );
  }
}

class CampaignStatusBadge extends StatelessWidget {
  final CampaignStatus status;
  const CampaignStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (status) {
      CampaignStatus.open =>
        (AppColors.successLight, AppColors.success, AppColors.successBorder),
      CampaignStatus.upcoming =>
        (AppColors.warningLight, AppColors.warning, AppColors.warningBorder),
      CampaignStatus.closed =>
        (AppColors.background, AppColors.textMuted, AppColors.border),
    };
    return CampaignPill(label: status.label, bg: bg, fg: fg, border: border);
  }
}

class CampaignPill extends StatelessWidget {
  final String label;
  final Color bg, fg, border;
  const CampaignPill(
      {super.key,
      required this.label,
      required this.bg,
      required this.fg,
      required this.border});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(label,
          style: AppTextStyles.labelSmall
              .copyWith(color: fg, fontWeight: FontWeight.w700)),
    );
  }
}

/// Join (open) / Remind Me (upcoming) / Closed. Reads shared mock state
/// so list and detail stay in sync.
class CampaignActionButton extends StatelessWidget {
  final CampaignModel campaign;
  final bool large;
  const CampaignActionButton(
      {super.key, required this.campaign, this.large = false});

  // Shared compact sizing — reuse on any button that sits beside this one.
  static const compactPadding =
      EdgeInsets.symmetric(vertical: 8, horizontal: 12);
  static const compactMinSize = Size(0, 40);
  static final compactTextStyle =
      AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final padding =
        large ? const EdgeInsets.symmetric(vertical: 14) : compactPadding;
    // App theme sets minimumSize = full width (Size.fromHeight). That breaks
    // small buttons inside rows/cards, so compact buttons size to their text.
    final minSize = large ? const Size.fromHeight(52) : compactMinSize;
    final textStyle = large ? AppTextStyles.labelLarge : compactTextStyle;

    if (campaign.status == CampaignStatus.closed) {
      return ElevatedButton(
        onPressed: null,
        style: ElevatedButton.styleFrom(padding: padding, minimumSize: minSize, textStyle: textStyle),
        child: const Text('Closed'),
      );
    }

    final isUpcoming = campaign.status == CampaignStatus.upcoming;
    final notifier =
        isUpcoming ? CampaignModel.reminders : CampaignModel.joined;

    return ValueListenableBuilder<Set<String>>(
      valueListenable: notifier,
      builder: (context, ids, _) {
        final active = ids.contains(campaign.id);
        final label = isUpcoming
            ? (active ? 'Reminder Set' : 'Remind Me')
            : (active ? 'Joined' : (large ? 'Join Campaign' : 'Join'));

        void onTap() {
          CampaignModel.toggle(notifier, campaign.id);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(isUpcoming
                  ? (active
                      ? 'Reminder removed'
                      : 'We will remind you before ${campaign.title}')
                  : (active
                      ? 'You left ${campaign.title}'
                      : 'You joined ${campaign.title}')),
            ));
        }

        if (active) {
          return OutlinedButton.icon(
            onPressed: onTap,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.success,
              side: const BorderSide(color: AppColors.success),
              padding: padding, minimumSize: minSize,
              textStyle: textStyle,
            ),
          );
        }
        return ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(padding: padding, minimumSize: minSize, textStyle: textStyle),
          child: Text(label),
        );
      },
    );
  }
}

/// Joined count that ticks up by one when the user joins.
class CampaignJoinedCount extends StatelessWidget {
  final CampaignModel campaign;
  const CampaignJoinedCount({super.key, required this.campaign});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: CampaignModel.joined,
      builder: (_, ids, _) {
        final count =
            campaign.joinedCount + (ids.contains(campaign.id) ? 1 : 0);
        return CampaignPill(
          label: '$count joined',
          bg: AppColors.infoLight,
          fg: AppColors.info,
          border: AppColors.infoBorder,
        );
      },
    );
  }
}
