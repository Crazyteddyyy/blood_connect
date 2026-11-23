import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cover_photo_view.dart';
import '../../../core/widgets/peek_menu.dart';
import 'package:provider/provider.dart';
import '../campaign_feed.dart';
import '../campaign_model.dart';

Widget _fallbackCover(CampaignModel campaign) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: campaign.coverGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );

/// The live feed, or null when there is none (tests, offline work).
CampaignFeed? campaignFeedOf(BuildContext context) {
  try {
    return Provider.of<CampaignFeed>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}

/// Join or leave (open campaign), or set or remove a reminder (upcoming).
/// Shows a snackbar. Used by the Join button and the long-press menu.
void toggleCampaign(BuildContext context, CampaignModel campaign) {
  final isUpcoming = campaign.status == CampaignStatus.upcoming;
  final notifier = isUpcoming ? CampaignModel.reminders : CampaignModel.joined;
  final active = notifier.value.contains(campaign.id);
  final feed = campaignFeedOf(context);
  if (feed == null) {
    CampaignModel.toggle(notifier, campaign.id);
  } else {
    final messenger = ScaffoldMessenger.of(context);
    feed.toggle(campaign).then((ok) {
      if (!ok) {
        messenger.showSnackBar(
            SnackBar(content: Text(feed.error ?? 'Could not save.')));
      }
    });
  }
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

/// Long-press a campaign card to preview it and join without opening it.
class CampaignPeek extends StatelessWidget {
  final CampaignModel campaign;
  final Widget child;
  final double radius;

  const CampaignPeek({
    super.key,
    required this.campaign,
    required this.child,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    final isUpcoming = c.status == CampaignStatus.upcoming;
    final notifier = isUpcoming ? CampaignModel.reminders : CampaignModel.joined;

    // Rebuilds on join, so the menu always shows the current choice.
    return ValueListenableBuilder<Set<String>>(
      valueListenable: notifier,
      builder: (context, ids, _) {
        final active = ids.contains(c.id);
        return PeekMenu(
          radius: radius,
          preview: CampaignPreview(campaign: c),
          actions: [
            if (c.status != CampaignStatus.closed)
              PeekAction(
                label: isUpcoming
                    ? (active ? 'Remove Reminder' : 'Remind Me')
                    : (active ? 'Leave Campaign' : 'Join Campaign'),
                icon: isUpcoming
                    ? (active ? CupertinoIcons.bell_slash : CupertinoIcons.bell)
                    : (active
                        ? CupertinoIcons.person_badge_minus
                        : CupertinoIcons.person_add),
                isDefault: !active,
                isDestructive: active,
                onPressed: () => toggleCampaign(context, c),
              ),
            PeekAction(
              label: 'View Details',
              icon: CupertinoIcons.info_circle,
              onPressed: () => Navigator.pushNamed(
                context,
                AppConstants.routeCampaignDetail,
                arguments: c,
              ),
            ),
          ],
          child: child,
        );
      },
    );
  }
}

/// The bigger card in the long-press preview: what the list card leaves out.
class CampaignPreview extends StatelessWidget {
  final CampaignModel campaign;
  const CampaignPreview({super.key, required this.campaign});

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampaignCover(campaign: c, titleSize: 17),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('By ${c.organiser}', style: AppTextStyles.bodySmall),
              const SizedBox(height: 10),
              _InfoLine(icon: Icons.event_outlined, text: c.dateRange),
              _InfoLine(icon: Icons.schedule, text: c.timeRange),
              _InfoLine(icon: Icons.location_on_outlined, text: c.location),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Needs',
                      style: AppTextStyles.labelMedium
                          .copyWith(fontWeight: FontWeight.w600)),
                  for (final g in c.bloodGroupsNeeded)
                    CampaignPill(
                      label: g,
                      bg: AppColors.errorLight,
                      fg: AppColors.primary,
                      border: AppColors.errorBorder,
                    ),
                  CampaignJoinedCount(campaign: c),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                c.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary, height: 1.45),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppTextStyles.bodyMedium)),
        ],
      ),
    );
  }
}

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
          if (campaign.coverBytes != null)
            // An uploaded photo can be any shape: show all of it, centered.
            CoverPhotoView(
              bytes: campaign.coverBytes!,
              errorBuilder: (_) => _fallbackCover(campaign),
            )
          else
            Image.asset(
              campaign.coverImage,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallbackCover(campaign),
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

        void onTap() => toggleCampaign(context, campaign);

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
    if (!campaign.showJoinedCount) return const SizedBox.shrink();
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
