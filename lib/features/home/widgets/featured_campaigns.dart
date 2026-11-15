import 'package:flutter/material.dart';
import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'package:provider/provider.dart';
import '../../campaigns/campaign_feed.dart';
import '../../campaigns/campaign_model.dart';
import '../../campaigns/widgets/campaign_widgets.dart';

/// Home page swipe row. Campaigns that need the donor's blood type come first.
const double _cardWidth = 240;
class FeaturedCampaigns extends StatelessWidget {
  final String? bloodGroup;
  const FeaturedCampaigns({super.key, this.bloodGroup});

  @override
  Widget build(BuildContext context) {
    CampaignFeed? feed;
    try {
      feed = Provider.of<CampaignFeed>(context);
    } on ProviderNotFoundException {
      feed = null;
    }
    final campaigns = [...(feed?.campaigns ?? CampaignModel.mock)]
      ..removeWhere((c) => c.status == CampaignStatus.closed)
      ..sort((a, b) {
        final am = a.needsBloodGroup(bloodGroup) ? 0 : 1;
        final bm = b.needsBloodGroup(bloodGroup) ? 0 : 1;
        return am - bm;
      });
    if (campaigns.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Featured Campaigns', style: AppTextStyles.titleLarge),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.campaigns),
              child: Text('See all',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: AppColors.primary)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          // 16:9 cover on a 240-wide card (135) + 58 for the date/button row.
          height: _cardWidth / CampaignCover.aspectRatio + 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            // Bleed past the page padding so cards scroll edge to edge.
            clipBehavior: Clip.none,
            itemCount: campaigns.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _FeaturedCard(
              campaign: campaigns[i],
              matches: campaigns[i].needsBloodGroup(bloodGroup),
              bloodGroup: bloodGroup,
            ),
          ),
        ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  final CampaignModel campaign;
  final bool matches;
  final String? bloodGroup;
  const _FeaturedCard(
      {required this.campaign, required this.matches, this.bloodGroup});

  @override
  Widget build(BuildContext context) {
    // Long-press for a quick preview. Taps work as before.
    return CampaignPeek(campaign: campaign, child: _card(context));
  }

  Widget _card(BuildContext context) {
    return SizedBox(
      width: _cardWidth,
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.campaignDetail,
            arguments: campaign,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  CampaignCover(
                    campaign: campaign,
                    titleSize: 13,
                    showStatus: false,
                  ),
                  if (matches && bloodGroup != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text('🩸 Needs $bloodGroup',
                            style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      // Up to 2 lines so the full date always shows.
                      Expanded(
                        child: Text(
                          campaign.dateRange,
                          maxLines: 2,
                          style: AppTextStyles.bodySmall.copyWith(height: 1.3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Natural width, sits flush on the right edge.
                      CampaignActionButton(campaign: campaign),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
