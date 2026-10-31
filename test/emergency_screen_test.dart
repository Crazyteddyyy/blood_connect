import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/emergency/screens/emergency_screen.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  testWidgets('emergency tab: no back button, plain donate button',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const EmergencyScreen(showMap: false),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // No back arrow: the bottom nav is the way out.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);

    // Donate button has no heart.
    expect(find.text('I Will Donate'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);

    // The livelier bits are there.
    expect(find.text('O− blood needed'), findsOneWidget);
    expect(find.text('2 of 5 donors on the way'), findsOneWidget);
    expect(find.text('Get Directions'), findsOneWidget);
    expect(find.text("You're a match!"), findsOneWidget);

    // Stop the pulsing dot so the test can end cleanly.
    await tester.pumpWidget(const SizedBox());
  });
}
