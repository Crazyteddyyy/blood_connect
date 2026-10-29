import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/home/widgets/featured_campaigns.dart';

void main() {
  setUpAll(() async {
    // Tests use a blocky placeholder font by default; load real Inter so
    // "is the date cut off?" is measured like on a phone.
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  testWidgets('featured campaigns renders with the real app theme',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [FeaturedCampaigns(bloodGroup: 'O+')],
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('World Blood Donor Day Drive'), findsOneWidget);
    expect(find.text('Join'), findsWidgets);

    // Toggle every button to its wider state (Joined / Reminder Set).
    for (final label in ['Join', 'Remind Me']) {
      for (final f in find.text(label).evaluate().toList()) {
        await tester.tap(find.byWidget(f.widget), warnIfMissed: false);
        await tester.pump();
      }
    }
    await tester.pump(const Duration(seconds: 5)); // let snackbars clear
    expect(tester.takeException(), isNull);

    // No date may be cut off.
    for (final e in find.textContaining('2026').evaluate()) {
      final p = e.renderObject as RenderParagraph;
      expect(p.didExceedMaxLines, isFalse,
          reason: '${(e.widget as Text).data} is cut off');
    }
  });
}
