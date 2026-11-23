import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/services/photo_picker.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/core/widgets/user_avatar.dart';
import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/profile/screens/edit_profile_screen.dart';

/// A 1x1 transparent PNG, as the picker would hand it back.
const _photo =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAA'
    'DUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

class _TooBigPicker extends PhotoPicker {
  const _TooBigPicker();

  @override
  bool get canTakePhoto => false;

  @override
  Future<String?> pick({required bool camera}) async =>
      throw const PhotoTooBigException();
}

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseAuth auth;
  late FirebaseAuthBackend backend;

  setUp(() async {
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'u1', email: 'a@b.com'),
    );
    backend = FirebaseAuthBackend(auth: auth, firestore: db);
    await db.collection('users').doc('u1').set({
      'name': 'Ali Wong',
      'email': 'a@b.com',
      'phone': '011',
      'icNumber': '',
      'bloodGroup': 'O+',
      'dateOfBirth': '2000-01-01',
      'role': 'donor',
      'isActive': true,
    });
  });

  Future<Map<String, dynamic>> profile() async =>
      (await db.collection('users').doc('u1').get()).data()!;

  test('a new photo is saved in the profile and comes back at login', () async {
    final provider = AuthProvider(backend: backend);
    await provider.login(email: 'a@b.com', password: 'x');
    expect(provider.user!.photoUrl, isNull);

    expect(
      await provider.updateProfile(
        name: 'Ali Wong',
        phone: '011',
        photoUrl: _photo,
      ),
      true,
    );
    expect((await profile())['photoUrl'], _photo);

    // Another device: log in again, the photo is there.
    await provider.logout();
    final other = AuthProvider(backend: backend);
    await other.login(email: 'a@b.com', password: 'x');
    expect(other.user!.photoUrl, _photo);
  });

  test('removing the photo removes it online', () async {
    final provider = AuthProvider(backend: backend);
    await provider.login(email: 'a@b.com', password: 'x');
    await provider.updateProfile(
      name: 'Ali Wong',
      phone: '011',
      photoUrl: _photo,
    );
    await provider.updateProfile(
      name: 'Ali Wong',
      phone: '011',
      removePhoto: true,
    );
    expect((await profile()).containsKey('photoUrl'), false);
    expect(provider.user!.photoUrl, isNull);
  });

  test('a name change alone does not touch the photo', () async {
    final provider = AuthProvider(backend: backend);
    await provider.login(email: 'a@b.com', password: 'x');
    await provider.updateProfile(
      name: 'Ali Wong',
      phone: '011',
      photoUrl: _photo,
    );
    await provider.updateProfile(
      name: 'Ali W',
      phone: '011',
      photoUrl: provider.user!.photoUrl,
    );
    final p = await profile();
    expect(p['name'], 'Ali W');
    expect(p['photoUrl'], _photo);
  });

  test('an old phone file path in the profile is ignored', () async {
    await db.collection('users').doc('u1').update({
      'photoUrl': '/data/user/0/photo.jpg',
    });
    final provider = AuthProvider(backend: backend);
    await provider.login(email: 'a@b.com', password: 'x');
    expect(provider.user!.photoUrl, isNull);
  });

  test('the round picture can show a saved photo', () {
    final image = UserAvatar.imageFor(_photo);
    expect(image, isA<MemoryImage>());
    // The same photo again is not decoded twice.
    expect(identical(UserAvatar.imageFor(_photo), image), true);
    expect(UserAvatar.imageFor('data:image/png;base64,%%%'), isNull);
  });

  testWidgets('a photo that is too big gets a clear message', (tester) async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final provider = AuthProvider();
    await provider.loginWithMockUser();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EditProfileScreen(picker: _TooBigPicker()),
        ),
      ),
    );
    await tester.tap(find.text('Add Photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from Gallery'));
    await tester.pumpAndSettle();
    expect(
      find.text('That photo is too big. Please pick a smaller one.'),
      findsOneWidget,
    );
  });
}
