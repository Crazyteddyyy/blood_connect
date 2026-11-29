import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_colors.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/core/theme/theme_controller.dart';
import 'package:blood_connect/core/widgets/theme_mode_picker.dart';

/// Reads AppColors directly, like most screens do. It has no link to the
/// theme, so only the "rebuild everything" step can redraw it.
class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('probe'),
    width: 10,
    height: 10,
    color: AppColors.surface,
  );
}

void main() {
  tearDown(() => AppColors.dark = false);

  Widget app(ThemeController c) => ChangeNotifierProvider.value(
    value: c,
    child: ThemeScope(
      controller: c,
      builder: (_, theme) => MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: Column(children: [_Probe(), ThemeModePicker()]),
        ),
      ),
    ),
  );

  Color probeColor(WidgetTester t) =>
      (t.widget<Container>(find.byKey(const Key('probe'))).decoration
              as BoxDecoration?)
          ?.color ??
      t.widget<Container>(find.byKey(const Key('probe'))).color!;

  testWidgets('choosing Dark redraws every screen in dark colours', (
    tester,
  ) async {
    final c = ThemeController(mode: ThemeMode.light, listenToSystem: false);
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    expect(probeColor(tester), const Color(0xFFFFFFFF));

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(c.mode, ThemeMode.dark);
    expect(AppColors.dark, isTrue);
    expect(probeColor(tester), const Color(0xFF1E1E1E));
    expect(
      Theme.of(tester.element(find.byKey(const Key('probe')))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(AppColors.dark, isFalse);
    expect(probeColor(tester), const Color(0xFFFFFFFF));
  });

  test('the dark theme has a dark page and light text', () {
    ThemeController(mode: ThemeMode.dark, listenToSystem: false).theme;
    final t = AppTheme.current;
    expect(t.brightness, Brightness.dark);
    expect(t.scaffoldBackgroundColor, AppColors.background);
    expect(AppColors.textPrimary.computeLuminance(), greaterThan(0.5));
    expect(AppColors.background.computeLuminance(), lessThan(0.1));
  });

  test('the choice is saved and loaded again', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const store = FlutterSecureStorage();
    final a = ThemeController(storage: store, listenToSystem: false);
    await a.setMode(ThemeMode.dark);
    final b = ThemeController(storage: store, listenToSystem: false);
    await b.load();
    expect(b.mode, ThemeMode.dark);
  });
}
