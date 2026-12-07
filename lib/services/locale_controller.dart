import 'package:material_ui/material_ui.dart';
import 'package:neodym/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Metadata for a selectable world language in Neodym's global language picker.
class WorldLanguageOption {
  const WorldLanguageOption({
    required this.code,
    required this.nativeName,
    required this.englishName,
    this.locale,
  });

  final String code;
  final String nativeName;
  final String englishName;
  final Locale? locale;
}

/// Manages global application language selection with `"system"` (Follow Device
/// Language) as the default, updating live whenever the user switches the
/// device OS language or selects any global language manually.
class LocaleController extends ChangeNotifier with WidgetsBindingObserver {
  LocaleController({String initialCode = systemCode})
    : _selectedCode = _normalizeCode(initialCode) {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}
  }

  static const String _kLocaleKey = 'neodym_app_locale';
  static const String systemCode = 'system';
  static const Locale defaultLocale = Locale('en');

  static const List<WorldLanguageOption> worldLanguages = <WorldLanguageOption>[
    WorldLanguageOption(
      code: systemCode,
      nativeName: 'System Default',
      englishName: 'Follow Device Language',
      locale: null,
    ),
    WorldLanguageOption(
      code: 'en',
      nativeName: 'English',
      englishName: 'English',
      locale: Locale('en'),
    ),
    WorldLanguageOption(
      code: 'id',
      nativeName: 'Bahasa Indonesia',
      englishName: 'Indonesian',
      locale: Locale('id'),
    ),
    WorldLanguageOption(
      code: 'ja',
      nativeName: '日本語',
      englishName: 'Japanese',
      locale: Locale('ja'),
    ),
    WorldLanguageOption(
      code: 'ko',
      nativeName: '한국어',
      englishName: 'Korean',
      locale: Locale('ko'),
    ),
    WorldLanguageOption(
      code: 'zh',
      nativeName: '简体中文',
      englishName: 'Chinese (Simplified)',
      locale: Locale('zh'),
    ),
    WorldLanguageOption(
      code: 'zh_TW',
      nativeName: '繁體中文',
      englishName: 'Chinese (Traditional)',
      locale: Locale('zh', 'TW'),
    ),
    WorldLanguageOption(
      code: 'ar',
      nativeName: 'العربية',
      englishName: 'Arabic',
      locale: Locale('ar'),
    ),
    WorldLanguageOption(
      code: 'es',
      nativeName: 'Español',
      englishName: 'Spanish',
      locale: Locale('es'),
    ),
    WorldLanguageOption(
      code: 'fr',
      nativeName: 'Français',
      englishName: 'French',
      locale: Locale('fr'),
    ),
    WorldLanguageOption(
      code: 'de',
      nativeName: 'Deutsch',
      englishName: 'German',
      locale: Locale('de'),
    ),
    WorldLanguageOption(
      code: 'pt',
      nativeName: 'Português',
      englishName: 'Portuguese',
      locale: Locale('pt'),
    ),
    WorldLanguageOption(
      code: 'ru',
      nativeName: 'Русский',
      englishName: 'Russian',
      locale: Locale('ru'),
    ),
    WorldLanguageOption(
      code: 'hi',
      nativeName: 'हिन्दी',
      englishName: 'Hindi',
      locale: Locale('hi'),
    ),
    WorldLanguageOption(
      code: 'th',
      nativeName: 'ไทย',
      englishName: 'Thai',
      locale: Locale('th'),
    ),
    WorldLanguageOption(
      code: 'vi',
      nativeName: 'Tiếng Việt',
      englishName: 'Vietnamese',
      locale: Locale('vi'),
    ),
    WorldLanguageOption(
      code: 'tr',
      nativeName: 'Türkçe',
      englishName: 'Turkish',
      locale: Locale('tr'),
    ),
  ];

  static const List<Locale> _additionalGlobalLocales = <Locale>[
    Locale('nl'),
    Locale('it'),
    Locale('pl'),
    Locale('uk'),
    Locale('sv'),
    Locale('ms'),
    Locale('fil'),
    Locale('he'),
    Locale('fa'),
    Locale('ur'),
    Locale('bn'),
    Locale('ta'),
    Locale('ro'),
    Locale('el'),
    Locale('cs'),
    Locale('hu'),
    Locale('da'),
    Locale('fi'),
    Locale('nb'),
    Locale('ca'),
    Locale('hr'),
    Locale('sk'),
    Locale('bg'),
    Locale('sw'),
    Locale('af'),
  ];

  static List<Locale> get supportedLocales {
    final seen = <String>{};
    final result = <Locale>[];
    for (final loc in [
      ...AppLocalizations.supportedLocales,
      ..._additionalGlobalLocales,
    ]) {
      final key =
          '${loc.languageCode}_${loc.countryCode ?? ''}_${loc.scriptCode ?? ''}';
      if (seen.add(key)) {
        result.add(loc);
      }
    }
    return List.unmodifiable(result);
  }

  SharedPreferences? _prefs;
  String _selectedCode;

  String get selectedCode => _selectedCode;
  bool get isSystemDefault => _selectedCode == systemCode;

  /// Explicit override [Locale] passed to `MaterialApp.locale`, or `null` when
  /// following the device OS language (`"system"`).
  Locale? get explicitLocale {
    if (_selectedCode == systemCode) return null;
    return _localeForCode(_selectedCode);
  }

  /// Active effective [Locale] (either user override or current OS locale).
  Locale get locale {
    final explicit = explicitLocale;
    if (explicit != null) return explicit;
    return WidgetsBinding.instance.platformDispatcher.locale;
  }

  bool get isIndonesian => locale.languageCode == 'id';
  bool get isEnglish => locale.languageCode == 'en';

  WorldLanguageOption get currentOption {
    return worldLanguages.firstWhere(
      (opt) => opt.code == _selectedCode,
      orElse: () => worldLanguages.first,
    );
  }

  static String _normalizeCode(String? raw) {
    final cleaned = raw?.trim() ?? '';
    if (cleaned.isEmpty || cleaned == systemCode) return systemCode;
    final match = worldLanguages.where(
      (o) => o.code.toLowerCase() == cleaned.toLowerCase(),
    );
    if (match.isNotEmpty) return match.first.code;
    return cleaned;
  }

  static Locale _localeForCode(String code) {
    for (final opt in worldLanguages) {
      if (opt.code == code && opt.locale != null) {
        return opt.locale!;
      }
    }
    final parts = code.split(RegExp(r'[-_]'));
    if (parts.length >= 2 && parts[1].isNotEmpty) {
      return Locale(parts[0], parts[1]);
    }
    return Locale(parts.first);
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (_selectedCode == systemCode) {
      notifyListeners();
    }
  }

  /// Loads persisted language preference; defaults to `"system"` so the app
  /// follows the user's device language automatically.
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final savedCode = _prefs!.getString(_kLocaleKey);
      _selectedCode = _normalizeCode(savedCode);
      notifyListeners();
    } catch (_) {
      _selectedCode = systemCode;
    }
  }

  /// Persists either `"system"` or a specific language code (e.g. `'en'`, `'id'`, `'ja'`, `'ar'`).
  Future<void> setLanguageCode(String code) async {
    final normalized = _normalizeCode(code);
    if (_selectedCode == normalized) return;

    _selectedCode = normalized;
    notifyListeners();

    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setString(_kLocaleKey, normalized);
    } catch (_) {}
  }

  /// Switches the active language explicitly using a [Locale].
  Future<void> setLocale(Locale locale) async {
    final code = (locale.countryCode != null && locale.countryCode!.isNotEmpty)
        ? '${locale.languageCode}_${locale.countryCode}'
        : locale.languageCode;
    await setLanguageCode(code);
  }

  @override
  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.dispose();
  }
}

/// Crash-proof [AppLocalizations] delegate that supports every world locale
/// without ever returning `null` or crashing on missing translations:
/// resolves exact/language-matched generated localizations and cleanly falls
/// back to English (`en`) for unlisted OS locales while preserving system RTL
/// directionality, dates, and number formats via `GlobalMaterialLocalizations`.
class SafeAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const SafeAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) {
    final normalizedLang = switch (locale.languageCode.toLowerCase()) {
      'in' => 'id',
      'ms' => 'id',
      final other => other,
    };

    // 1. Exact language + country match (e.g. zh_TW)
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == normalizedLang &&
          supported.countryCode != null &&
          supported.countryCode == locale.countryCode) {
        return AppLocalizations.delegate.load(supported);
      }
    }

    // 2. Language code match (e.g. ja, ko, ar, es, fr, id, etc.)
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == normalizedLang &&
          supported.countryCode == null) {
        return AppLocalizations.delegate.load(supported);
      }
    }

    // 3. Universal English fallback
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  @override
  bool shouldReload(covariant SafeAppLocalizationsDelegate old) => false;
}

/// Inherited scope exposing [LocaleController] throughout the widget tree.
class NeodymLocaleScope extends InheritedNotifier<LocaleController> {
  const NeodymLocaleScope({
    super.key,
    required LocaleController controller,
    required super.child,
  }) : super(notifier: controller);

  static LocaleController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NeodymLocaleScope>();
    assert(scope != null, 'NeodymLocaleScope not found in widget tree');
    return scope!.notifier!;
  }
}

extension NeodymLocalizationX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
