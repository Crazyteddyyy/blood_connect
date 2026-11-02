import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../l10n/app_localizations.dart';

/// One language the app can show.
class AppLanguage {
  final Locale locale;

  /// Written in its own language, so people can find theirs.
  final String name;

  const AppLanguage(this.locale, this.name);
}

/// Holds the language the user picked and remembers it on the phone.
/// `null` means "follow the phone's language".
class LocaleProvider extends ChangeNotifier {
  LocaleProvider({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'app_language';

  static const languages = [
    AppLanguage(Locale('en'), 'English'),
    AppLanguage(Locale('ms'), 'Bahasa Melayu'),
    AppLanguage(Locale('zh'), '中文'),
  ];

  final FlutterSecureStorage _storage;
  Locale? _locale;

  Locale? get locale => _locale;

  /// Name of the language in use, for the Profile row.
  static String nameFor(Locale shown) => languages
      .firstWhere(
        (l) => l.locale.languageCode == shown.languageCode,
        orElse: () => languages.first,
      )
      .name;

  /// Called once at app start.
  Future<void> load() async {
    try {
      final code = await _storage.read(key: _key);
      if (code == null) return;
      final found = languages.where((l) => l.locale.languageCode == code);
      if (found.isEmpty) return;
      _locale = found.first.locale;
      notifyListeners();
    } catch (_) {
      // Unreadable storage: keep following the phone's language.
    }
  }

  Future<void> setLocale(Locale locale) async {
    if (_locale?.languageCode == locale.languageCode) return;
    _locale = locale;
    notifyListeners();
    try {
      await _storage.write(key: _key, value: locale.languageCode);
    } catch (_) {
      // Still applies for this session if saving fails.
    }
  }
}

/// `context.l10n.profileTitle`. Falls back to English when the screen runs
/// without the app's translation setup (for example in a small test).
extension AppL10n on BuildContext {
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
}
