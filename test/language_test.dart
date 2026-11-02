import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:blood_connect/core/l10n/locale_provider.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/home/screens/home_screen.dart';
import 'package:blood_connect/features/profile/screens/profile_screen.dart';
import 'package:blood_connect/l10n/app_localizations.dart';

void main() {
  Future<LocaleProvider> pump(WidgetTester tester, Widget home,
      {double w = 1080, double h = 4800, bool settle = true}) async {
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Real font, so text is measured like on a phone.
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();

    final auth = AuthProvider();
    await auth.loginWithMockUser();
    final language = LocaleProvider();
    await language.load();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: language),
        ],
        child: Consumer<LocaleProvider>(
          builder: (_, lang, _) => MaterialApp(
            theme: AppTheme.light,
            locale: lang.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: home,
          ),
        ),
      ),
    );
    // Home has looping animations, so it never "settles".
    settle
        ? await tester.pumpAndSettle()
        : await tester.pump(const Duration(milliseconds: 500));
    return language;
  }

  Future<void> choose(WidgetTester tester, String name,
      {String row = 'Language'}) async {
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Profile has a Language row that opens the three choices',
      (tester) async {
    await pump(tester, const ProfileScreen());
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget); // current, on the row

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    expect(find.text('Choose language'), findsOneWidget);
    expect(find.text('Bahasa Melayu'), findsOneWidget);
    expect(find.text('中文'), findsOneWidget);
  });

  testWidgets('picking Chinese changes the page and is saved', (tester) async {
    await pump(tester, const ProfileScreen());
    await choose(tester, '中文');

    expect(find.text('个人资料'), findsOneWidget);
    expect(find.text('退出登录'), findsOneWidget);
    expect(find.text('血型 O+'), findsOneWidget);
    expect(find.text('Log Out'), findsNothing);
    expect(find.text('中文'), findsOneWidget); // now shown on the row

    expect(await const FlutterSecureStorage().read(key: 'app_language'), 'zh');
  });

  testWidgets('picking Bahasa Melayu changes the page', (tester) async {
    await pump(tester, const ProfileScreen());
    await choose(tester, 'Bahasa Melayu');

    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Log Keluar'), findsOneWidget);
    expect(find.text('Boleh menderma sekarang'), findsOneWidget);
    // The sheet and the row still read well after switching back.
    await choose(tester, 'English', row: 'Bahasa');
    expect(find.text('Log Out'), findsOneWidget);
  });

  testWidgets('Log out dialog follows the language', (tester) async {
    await pump(tester, const ProfileScreen());
    await choose(tester, 'Bahasa Melayu');
    await tester.tap(find.text('Log Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Log keluar?'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
  });

  test('a saved language comes back on the next start', () async {
    FlutterSecureStorage.setMockInitialValues({'app_language': 'ms'});
    final language = LocaleProvider();
    expect(language.locale, isNull); // before it has loaded
    await language.load();
    expect(language.locale, const Locale('ms'));
  });

  test('an unknown saved language is ignored', () async {
    FlutterSecureStorage.setMockInitialValues({'app_language': 'xx'});
    final language = LocaleProvider();
    await language.load();
    expect(language.locale, isNull);
  });

  testWidgets('bottom bar follows the language', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'app_language': 'zh'});
    await pump(tester, const HomeScreen(), settle: false);
    for (final label in ['首页', '紧急', '预约', '我的']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('long Malay text fits a small phone', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'app_language': 'ms'});
    await pump(tester, const ProfileScreen(), w: 960, h: 1920);
    await tester.scrollUntilVisible(find.text('Log Keluar'), 300);
    expect(tester.takeException(), isNull);
  });

  test('every language has exactly the same keys', () {
    Set<String> keys(String lang) =>
        (jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
                as Map<String, dynamic>)
            .keys
            .where((k) => !k.startsWith('@'))
            .toSet();
    final en = keys('en');
    expect(keys('ms'), en);
    expect(keys('zh'), en);
  });
}
