// ignore_for_file: prefer_initializing_formals
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_colors.dart';
import 'app_theme.dart';

/// Which look the person chose: follow the phone, always light, or always dark.
/// The choice is kept on the device, so it is the same next time.
class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  ThemeController({
    ThemeMode mode = ThemeMode.system,
    FlutterSecureStorage? storage,
    bool listenToSystem = true,
  }) : _mode = mode,

       _storage = storage,
       _listenToSystem = listenToSystem {
    _apply();
    if (listenToSystem) WidgetsBinding.instance.addObserver(this);
  }

  static const _key = 'theme_mode';

  final FlutterSecureStorage? _storage;
  final bool _listenToSystem;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// True when the dark colours are showing now.
  bool get isDark => switch (_mode) {
    ThemeMode.dark => true,
    ThemeMode.light => false,
    ThemeMode.system =>
      PlatformDispatcher.instance.platformBrightness == Brightness.dark,
  };

  /// The theme to give MaterialApp. Built from the colours for [isDark].
  ThemeData get theme {
    _apply();
    return AppTheme.current;
  }

  void _apply() => AppColors.dark = isDark;

  /// Reads the saved choice. Quiet if nothing is saved or storage fails.
  Future<void> load() async {
    try {
      final saved = await _storage?.read(key: _key);
      final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
      if (mode != null && mode != _mode) {
        _mode = mode;
        _apply();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    notifyListeners();
    try {
      await _storage?.write(key: _key, value: mode.name);
    } catch (_) {}
  }

  @override
  void didChangePlatformBrightness() {
    if (_mode != ThemeMode.system) return;
    _apply();
    notifyListeners();
  }

  @override
  void dispose() {
    if (_listenToSystem) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Sits above MaterialApp. When the look changes, it rebuilds the whole app,
/// because colours are read from [AppColors] and not from the theme alone.
class ThemeScope extends StatefulWidget {
  final ThemeController controller;
  final Widget Function(BuildContext context, ThemeData theme) builder;

  const ThemeScope({
    super.key,
    required this.controller,
    required this.builder,
  });

  @override
  State<ThemeScope> createState() => _ThemeScopeState();
}

class _ThemeScopeState extends State<ThemeScope> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(ThemeScope old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // Every screen reads its colours from AppColors, so mark them all to
    // redraw. State, scroll positions and the page stack are kept.
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.controller.theme);
}
