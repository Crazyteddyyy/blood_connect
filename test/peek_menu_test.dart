import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/app/routes.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/campaigns/campaign_model.dart';
import 'package:blood_connect/features/campaigns/screens/campaigns_screen.dart';
import 'package:blood_connect/features/campaigns/widgets/campaign_widgets.dart';
import 'package:blood_connect/features/home/widgets/featured_campaigns.dart';
import 'package:blood_connect/features/home/widgets/nearby_centre_card.dart';
import 'package:blood_connect/features/map/centre_model.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  // Join state is shared app-wide, so reset it between tests.
  tearDown(() {
    CampaignModel.joined.value = {};
    CampaignModel.reminders.value = {};
  });

  Finder action(String label) =>
      find.widgetWithText(CupertinoContextMenuAction, label);

  /// Press and hold until the menu is fully open, then let go.
  Future<void> longPressOpen(WidgetTester tester, Finder target) async {
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Future<void> pumpCampaigns(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const CampaignsScreen(),
      routes: {...AppRoutes.routes}..remove(AppRoutes.splash),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('campaign: long-press shows preview, View Details opens it',
      (tester) async {
    await pumpCampaigns(tester);
    await longPressOpen(tester, find.byType(CampaignCover).first);
    expect(tester.takeException(), isNull);

    expect(action('Join Campaign'), findsOneWidget);
    expect(action('View Details'), findsOneWidget);
    // The preview shows what the list card leaves out.
    expect(find.text(CampaignModel.mock.first.timeRange), findsOneWidget);

    await tester.tap(action('View Details'));
    await tester.pumpAndSettle();
    expect(find.text('Campaign Details'), findsOneWidget);
  });

  testWidgets('campaign: Join from the menu, then it offers Leave',
      (tester) async {
    await pumpCampaigns(tester);
    await longPressOpen(tester, find.byType(CampaignCover).first);
    await tester.tap(action('Join Campaign'));
    await tester.pumpAndSettle();

    expect(CampaignModel.joined.value, contains('camp-001'));
    expect(find.text('You joined World Blood Donor Day Drive'),
        findsOneWidget);
    expect(action('Join Campaign'), findsNothing); // menu closed

    await longPressOpen(tester, find.byType(CampaignCover).first);
    expect(action('Leave Campaign'), findsOneWidget);
  });

  testWidgets('campaign: a slow tap still presses the button', (tester) async {
    await pumpCampaigns(tester);
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('View Details').first));
    await tester.pump(const Duration(milliseconds: 300)); // card starts lifting
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(CupertinoContextMenuAction), findsNothing);
    expect(find.text('Campaign Details'), findsOneWidget);
  });

  testWidgets('featured row on Home: long-press works in the swipe row',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(24),
          child: FeaturedCampaigns(bloodGroup: 'O+'),
        ),
      ),
    ));
    await longPressOpen(tester, find.byType(CampaignCover).first);
    expect(tester.takeException(), isNull);
    expect(action('Join Campaign'), findsOneWidget);
  });

  group('nearby centre card', () {
    Future<void> pumpCard(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: NearbyCentreCard(
              centre: CentreModel.byId('hkl')!,
              distance: '2.4 km',
              showMap: false,
            ),
          ),
        ),
        // Any pushed screen just says where it went.
        onGenerateRoute: (s) => MaterialPageRoute(
          builder: (_) => Scaffold(body: Text('${s.name} ${s.arguments}')),
        ),
      ));
    }

    testWidgets('long-press: address preview, Directions opens directions',
        (tester) async {
      await pumpCard(tester);
      await longPressOpen(tester, find.text('Hospital Kuala Lumpur'));
      expect(tester.takeException(), isNull);

      expect(find.text('Jalan Pahang, Kuala Lumpur'), findsOneWidget);
      expect(action('View on Map'), findsOneWidget);

      await tester.tap(action('Directions'));
      await tester.pumpAndSettle();
      expect(find.text('/directions hkl'), findsOneWidget);
    });

    testWidgets('tap still opens the map', (tester) async {
      await pumpCard(tester);
      await tester.tap(find.text('Hospital Kuala Lumpur'));
      await tester.pumpAndSettle();
      expect(find.text('/nearby-map hkl'), findsOneWidget);
    });
  });
}
