import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/app/routes.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/campaigns/campaign_model.dart';
import 'package:blood_connect/features/campaigns/screens/campaigns_screen.dart';
import 'package:blood_connect/features/campaigns/widgets/campaign_widgets.dart';

void main() {
  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const CampaignsScreen(),
      // All app routes except '/', which would also build the Splash timer.
      routes: {...AppRoutes.routes}..remove(AppRoutes.splash),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Join and View Details are the same size', (tester) async {
    await pumpList(tester);
    expect(tester.takeException(), isNull);
    final view = tester.getSize(find.ancestor(
        of: find.text('View Details').first,
        matching: find.byType(OutlinedButton)));
    final join = tester.getSize(find.ancestor(
        of: find.text('Join').first, matching: find.byType(ElevatedButton)));
    expect(join, view);
  });

  testWidgets('tapping the cover does not open details', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byType(CampaignCover).first);
    await tester.pumpAndSettle();
    expect(find.text('Campaign Details'), findsNothing);

    await tester.tap(find.text('View Details').first);
    await tester.pumpAndSettle();
    expect(find.text('Campaign Details'), findsOneWidget);
    expect(find.text(CampaignModel.mock.first.organiser), findsOneWidget);
  });
}
