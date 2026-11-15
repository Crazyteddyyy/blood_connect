import 'package:flutter/material.dart';
import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state.dart';
import 'package:provider/provider.dart';
import '../campaign_feed.dart';
import '../campaign_model.dart';
import '../widgets/campaign_widgets.dart';

class CampaignsScreen extends StatelessWidget {
  const CampaignsScreen({super.key});

  static CampaignFeed? _feed(BuildContext context) {
    try {
      return Provider.of<CampaignFeed>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed(context);
    if (feed != null && !feed.loaded) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Campaigns')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final List<CampaignModel> campaigns =
        feed == null ? CampaignModel.mock : feed.campaigns;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Campaigns')),
      body: campaigns.isEmpty
          ? const EmptyState(
              icon: Icons.campaign_outlined,
              title: 'No campaigns nearby',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              itemCount: campaigns.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _CampaignCard(campaign: campaigns[i]),
            ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  final CampaignModel campaign;
  const _CampaignCard({required this.campaign});

  void _openDetail(BuildContext context) => Navigator.pushNamed(
        context,
        AppRoutes.campaignDetail,
        arguments: campaign,
      );

  @override
  Widget build(BuildContext context) {
    // Long-press for a quick preview. Taps work as before.
    return CampaignPeek(
      campaign: campaign,
      radius: 16,
      child: _card(context),
    );
  }

  Widget _card(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cover is display-only. Only "View Details" opens the detail screen.
          CampaignCover(campaign: campaign),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${campaign.location} · ${campaign.dateRange}',
                    style: AppTextStyles.bodySmall),
                const SizedBox(height: 6),
                CampaignJoinedCount(campaign: campaign),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openDetail(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: CampaignActionButton.compactPadding,
                      minimumSize: CampaignActionButton.compactMinSize,
                      textStyle: CampaignActionButton.compactTextStyle,
                    ),
                    child: const Text('View Details'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: CampaignActionButton(campaign: campaign)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
