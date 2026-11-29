import 'package:flutter/material.dart';

/// The app's colours. Each one has a light and a dark value, and answers with
/// the one for the current mode. [dark] is switched by `ThemeController`, which
/// then rebuilds every screen. Because the answer changes, these cannot be used
/// where Dart needs a `const` value.
class AppColors {
  AppColors._();

  /// True while the dark theme is showing.
  static bool dark = false;

  static Color _pick(Color light, Color darkValue) => dark ? darkValue : light;

  // Primary
  static Color get primary =>
      _pick(const Color(0xFFC62828), const Color(0xFFE5524F));
  static Color get primaryDark =>
      _pick(const Color(0xFF8E0000), const Color(0xFFB71C1C));
  static Color get primaryLight =>
      _pick(const Color(0xFFFF5F52), const Color(0xFFFF8A80));

  // Background / surface
  static Color get background =>
      _pick(const Color(0xFFF9F9F9), const Color(0xFF121212));
  static Color get surface =>
      _pick(const Color(0xFFFFFFFF), const Color(0xFF1E1E1E));
  static Color get cardBackground =>
      _pick(const Color(0xFFFFFFFF), const Color(0xFF1E1E1E));

  // Text
  static Color get textPrimary =>
      _pick(const Color(0xFF1A1A1A), const Color(0xFFEDEDED));
  static Color get textSecondary =>
      _pick(const Color(0xFF6B7280), const Color(0xFFA1A8B3));
  static Color get textHint =>
      _pick(const Color(0xFFB0B0B0), const Color(0xFF6E7681));
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // Status
  static Color get success =>
      _pick(const Color(0xFF2E7D32), const Color(0xFF66BB6A));
  static Color get successLight =>
      _pick(const Color(0xFFE8F5E9), const Color(0xFF16301A));
  static Color get error =>
      _pick(const Color(0xFFC62828), const Color(0xFFEF5350));
  static Color get errorLight =>
      _pick(const Color(0xFFFFEBEE), const Color(0xFF3A1C1C));
  static Color get warning =>
      _pick(const Color(0xFFF57C00), const Color(0xFFFFA726));
  static Color get warningLight =>
      _pick(const Color(0xFFFFF3E0), const Color(0xFF3A2B12));
  static Color get info =>
      _pick(const Color(0xFF1565C0), const Color(0xFF64B5F6));
  static Color get infoLight =>
      _pick(const Color(0xFFE3F2FD), const Color(0xFF12283C));

  // Status borders
  static Color get successBorder =>
      _pick(const Color(0xFFC8E6C9), const Color(0xFF2F5C34));
  static Color get errorBorder =>
      _pick(const Color(0xFFFFCDD2), const Color(0xFF6B2B2B));
  static Color get infoBorder =>
      _pick(const Color(0xFFBBDEFB), const Color(0xFF1F4A6E));
  static Color get warningBorder =>
      _pick(const Color(0xFFFFE0B2), const Color(0xFF6B4A1A));

  // Aliases
  static Color get textMuted => textHint;

  // Extra surfaces
  static Color get field =>
      _pick(const Color(0xFFF2F2F5), const Color(0xFF2A2A2E));
  static Color get pageBackground =>
      _pick(const Color(0xFFF4F5F7), const Color(0xFF0E0E10));
  static Color get tableHeader =>
      _pick(const Color(0xFFFFF1F1), const Color(0xFF2B1A1B));
  static Color get rowHover =>
      _pick(const Color(0xFFFFF8F8), const Color(0xFF241A1B));

  // Disabled / divider
  static Color get disabled =>
      _pick(const Color(0xFFBDBDBD), const Color(0xFF4A4A4A));
  static Color get divider =>
      _pick(const Color(0xFFE0E0E0), const Color(0xFF2C2C2C));
  static Color get border =>
      _pick(const Color(0xFFE5E7EB), const Color(0xFF30363D));
}
