import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/screens/login_screen.dart';
import 'package:blood_connect/features/home/screens/home_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('demo account logs in, wrong password does not', () async {
    final auth = AuthProvider();
    expect(await auth.login(email: 'test@gmail.com', password: 'nope1234'),
        isFalse);
    expect(auth.errorMessage, 'Wrong email or password.');

    expect(await auth.login(email: 'Test@Gmail.com', password: 'test1234'),
        isTrue);
    expect(auth.user!.email, 'test@gmail.com');
    expect(auth.errorMessage, isNull);
  });

  test('sign up saves the account so it can log in again', () async {
    final auth = AuthProvider();
    Future<bool> signUp() => auth.register(
          name: 'Ali',
          email: 'ali@mail.com',
          password: 'secret123',
          phone: '0123456789',
          icNumber: '990101101234',
          bloodGroup: 'A+',
          dateOfBirth: '1999-01-01',
        );
    expect(await signUp(), isTrue);
    expect(auth.user!.name, 'Ali');

    await auth.logout();
    final again = AuthProvider();
    expect(await again.login(email: 'ali@mail.com', password: 'secret123'),
        isTrue);
    expect(again.user!.bloodGroup, 'A+');

    // Same email twice is refused.
    expect(await signUp(), isFalse);
    expect(auth.errorMessage, 'This email already has an account.');
  });

  testWidgets('logging in on the Login screen opens Home', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Real font, so Home measures text like on a phone.
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await inter.load();
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: MaterialApp(
        home: const LoginScreen(),
        routes: {'/home': (_) => const Scaffold(body: Text('HOME'))},
      ),
    ));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'test@gmail.com');
    await tester.enterText(fields.at(1), 'test1234');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 800)));
    // Welcome screen, then Home zooms in.
    // Home fades in.
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
