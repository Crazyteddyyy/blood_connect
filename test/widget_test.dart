import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/app/blood_connect_app.dart';
import 'package:blood_connect/features/auth/screens/login_screen.dart';

void main() {
  testWidgets('App launches and lands on Login', (WidgetTester tester) async {
    // No saved token, so the splash should send us to Login.
    FlutterSecureStorage.setMockInitialValues({});
    // Phone-sized screen, so Login lays out like it does on a device.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // Tests use a blocky placeholder font by default; load real Inter so
    // text is measured like on a device.
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();

    await tester.pumpWidget(const BloodConnectApp());
    // Wait out the 2-second splash delay.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
