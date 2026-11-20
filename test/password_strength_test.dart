import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/core/utils/validators.dart';
import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/web/settings_page.dart';

void main() {
  group('Validators', () {
    test('login only needs something typed', () {
      expect(Validators.password(''), 'Password is required');
      expect(Validators.password('abc'), isNull); // an older, short password
    });

    test('a new donor password: 8+, a letter and a number', () {
      expect(Validators.newPassword('short1'), contains('at least 8'));
      expect(Validators.newPassword('abcdefgh'), contains('letter and one'));
      expect(Validators.newPassword('12345678'), contains('letter and one'));
      expect(Validators.newPassword('abcd1234'), isNull);
    });

    test('a staff password: 10+, small, capital, number and symbol', () {
      expect(Validators.staffPassword('Short1!'), contains('at least 10'));
      expect(Validators.staffPassword('alllowercase1!'), contains('capital'));
      expect(Validators.staffPassword('NOLOWERCASE1!'), contains('small'));
      expect(Validators.staffPassword('NoNumberHere!!'), contains('number'));
      expect(Validators.staffPassword('NoSymbol12345'), contains('symbol'));
      expect(Validators.staffPassword('Str0ng-Passw0rd'), isNull);
    });
  });

  group('changePassword', () {
    FirebaseAuthBackend backend(MockFirebaseAuth auth) =>
        FirebaseAuthBackend(auth: auth, firestore: FakeFirebaseFirestore());

    test('changes it for the logged-in person', () async {
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u1', email: 'a@b.com'),
      );
      await backend(auth).changePassword(
        currentPassword: 'old-pass',
        newPassword: 'Str0ng-Passw0rd',
      );
    });

    test('a wrong current password gets a readable message', () async {
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u1', email: 'a@b.com'),
      );
      whenCalling(Invocation.method(#reauthenticateWithCredential, null))
          .on(auth.currentUser!)
          .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
      await expectLater(
        backend(auth).changePassword(
          currentPassword: 'nope',
          newPassword: 'Str0ng-Passw0rd',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.message,
            'message',
            'Your current password is wrong.',
          ),
        ),
      );
    });

    test('nobody logged in is refused', () async {
      await expectLater(
        backend(
          MockFirebaseAuth(),
        ).changePassword(currentPassword: 'x', newPassword: 'Str0ng-Passw0rd'),
        throwsA(isA<AuthFailure>()),
      );
    });
  });

  testWidgets('Settings: Change password checks the new password first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SettingsPage(workplace: 'Hospital KL', roleLabel: 'Staff'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Change password').first);
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'old-pass');
    await tester.enterText(fields.at(1), 'weakpass');
    await tester.enterText(fields.at(2), 'weakpass');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.textContaining('at least 10'), findsOneWidget);

    await tester.enterText(fields.at(1), 'Str0ng-Passw0rd');
    await tester.enterText(fields.at(2), 'Different-Passw0rd');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);

    await tester.enterText(fields.at(2), 'Str0ng-Passw0rd');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Password changed.'), findsOneWidget);
  });
}
