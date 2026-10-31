import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/app/routes.dart';
import 'package:blood_connect/core/services/photo_picker.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/core/widgets/user_avatar.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/profile/screens/edit_profile_screen.dart';
import 'package:blood_connect/features/profile/screens/profile_screen.dart';

/// Stands in for the phone's camera and photo library.
class FakePicker extends PhotoPicker {
  final bool hasCamera;
  final bool blocked;
  bool? usedCamera;

  FakePicker({this.hasCamera = true, this.blocked = false});

  @override
  bool get canTakePhoto => hasCamera;

  @override
  Future<String?> pick({required bool camera}) async {
    usedCamera = camera;
    if (blocked) throw PlatformException(code: 'photo_access_denied');
    return '/fake/photo.jpg';
  }
}

void main() {
  Future<AuthProvider> pumpProfile(WidgetTester tester,
      {PhotoPicker? picker}) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    FlutterSecureStorage.setMockInitialValues({});
    final auth = AuthProvider();
    await auth.loginWithMockUser();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
          // All app routes except '/' (Splash timer). Login is a stub so the
          // test font can't trip a layout overflow there.
          routes: {...AppRoutes.routes}
            ..remove(AppRoutes.splash)
            ..[AppRoutes.login] = ((_) => const Scaffold(body: Text('LOGIN')))
            ..[AppRoutes.editProfile] = ((_) => picker == null
                ? const EditProfileScreen()
                : EditProfileScreen(picker: picker)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  testWidgets('shows user and stats', (tester) async {
    await pumpProfile(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Jayson Wong'), findsOneWidget);
    expect(find.text('Blood type O+'), findsOneWidget);
    expect(find.text('Can donate now'), findsOneWidget);
    expect(find.text('Donations'), findsOneWidget);
    expect(find.text('Silver Donor'), findsOneWidget);
    // No back arrow: the bottom nav is the way out.
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('fits a small phone with the real font', (tester) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    await pumpProfile(tester);
    tester.view.physicalSize = const Size(960, 1920); // 320 x 640
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Log Out'), 300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a setting row flips its switch', (tester) async {
    await pumpProfile(tester);
    expect(find.textContaining('may miss urgent requests'), findsNothing);

    await tester.tap(find.text('Emergency Alerts'));
    await tester.pump();
    expect(find.textContaining('may miss urgent requests'), findsOneWidget);

    await tester.tap(find.text('Emergency Alerts'));
    await tester.pump();
    expect(find.textContaining('may miss urgent requests'), findsNothing);
  });

  testWidgets('tapping the photo opens Edit Profile', (tester) async {
    await pumpProfile(tester);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    expect(find.text('Save Changes'), findsOneWidget);
  });

  testWidgets('edit name updates profile', (tester) async {
    final auth = await pumpProfile(tester);
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Jay Wong');
    await tester.pump(); // rebuild so Save turns on
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(auth.user!.name, 'Jay Wong');
    expect(find.text('Jay Wong'), findsOneWidget);
    expect(find.text('Profile updated'), findsOneWidget);
  });

  group('profile photo', () {
    Finder avatarWith(String? url) => find.byWidgetPredicate(
        (w) => w is UserAvatar && w.photoUrl == url && w.size == 84);

    testWidgets('add one from the gallery, then remove it', (tester) async {
      final picker = FakePicker();
      final auth = await pumpProfile(tester, picker: picker);
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Photo'));
      await tester.pumpAndSettle();
      expect(find.text('Take Photo'), findsOneWidget);
      expect(find.text('Remove Photo'), findsNothing); // nothing to remove yet
      await tester.tap(find.text('Choose from Gallery'));
      await tester.pumpAndSettle();
      expect(picker.usedCamera, isFalse);
      expect(find.text('Change Photo'), findsOneWidget);

      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(auth.user!.photoUrl, '/fake/photo.jpg');
      expect(avatarWith('/fake/photo.jpg'), findsOneWidget); // Profile page

      // Now remove it.
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove Photo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(auth.user!.photoUrl, isNull);
      expect(avatarWith(null), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no Take Photo where there is no camera', (tester) async {
      await pumpProfile(tester, picker: FakePicker(hasCamera: false));
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Photo'));
      await tester.pumpAndSettle();
      expect(find.text('Take Photo'), findsNothing);
      expect(find.text('Choose from Gallery'), findsOneWidget);
    });

    testWidgets('blocked camera explains how to allow it', (tester) async {
      final auth =
          await pumpProfile(tester, picker: FakePicker(blocked: true));
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take Photo'));
      await tester.pumpAndSettle();

      expect(find.textContaining("Couldn't open the camera"), findsOneWidget);
      expect(find.text('Add Photo'), findsOneWidget); // photo unchanged
      expect(auth.user!.photoUrl, isNull);
    });
  });

  testWidgets('logout clears user and goes to login', (tester) async {
    final auth = await pumpProfile(tester);
    await tester.ensureVisible(find.text('Log Out'));
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log Out'));
    await tester.pumpAndSettle();

    expect(auth.user, isNull);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(find.text('LOGIN'), findsOneWidget);
  });
}
