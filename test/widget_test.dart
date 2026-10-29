import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/app/blood_connect_app.dart';

void main() {
  testWidgets('App launches without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const BloodConnectApp());
  });
}
