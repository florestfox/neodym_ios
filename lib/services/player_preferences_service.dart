import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Streaming & playback audio quality selector.
enum AudioQualityLevel {
  auto('auto'),
  low('low'),
  normal('normal'),
  high('high'),
  highestOpus('highestOpus');

  const AudioQualityLevel(this.key);
  final String key;
}

/// Target loudness level when Audio Normalization is enabled.
enum LoudnessTarget {
  quiet('quiet', -18.0),
  balanced('balanced', -14.0),
  loud('loud', -11.0);

  const LoudnessTarget(this.key, this.lufsDb);
  final String key;
  final double lufsDb;
}

/// Mobile internet quota conservation mode.
enum DataSaverMode {
  auto('auto'),
  on('on'),
  off('off');

  const DataSaverMode(this.key);
  final String key;
}

/// Selectable AI engine shared across Neodym AI Assistant & AI Lyrics Translation.
enum AiProviderType {
  freeBuiltIn('free', 'Neodym Smart (Gratis)', 'Neodym Smart (Free)'),
  gemini('gemini', 'Google Gemini', 'Google Gemini'),
  openai('openai', 'ChatGPT (OpenAI)', 'ChatGPT (OpenAI)'),
  claude('claude', 'Claude (Anthropic)', 'Claude (Anthropic)'),
  deepseek('deepseek', 'DeepSeek AI', 'DeepSeek AI');

  const AiProviderType(this.key, this.labelId, this.labelEn);
  final String key;
  final String labelId;
  final String labelEn;

  String get label => labelEn;
  String localizedLabel({required bool isId}) => isId ? labelId : labelEn;

  String get apiKeyHint => switch (this) {
    AiProviderType.gemini => 'AIzaSy...',
    AiProviderType.openai => 'sk-proj-...',
    AiProviderType.claude => 'sk-ant-api03-...',
    AiProviderType.deepseek => 'sk-...',
    AiProviderType.freeBuiltIn => '',
  };

  String get defaultModelHint => switch (this) {
    AiProviderType.gemini => 'gemini-2.5-flash',
    AiProviderType.openai => 'gpt-4o-mini',
    AiProviderType.claude => 'claude-3-5-haiku-latest',
    AiProviderType.deepseek => 'deepseek-chat',
    AiProviderType.freeBuiltIn => 'Neodym Smart',
  };
}

/// Scheduled music alarm record persisted in `shared_preferences`.
class MusicAlarmItem {
  const MusicAlarmItem({
    required this.id,
    required this.hour,
    required this.minute,
    required this.playlistId,
    required this.playlistName,
    this.enabled = true,
    this.repeatDaily = true,
  });

  final String id;
  final int hour;
  final int minute;
  final String playlistId;
  final String playlistName;
  final bool enabled;
  final bool repeatDaily;

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  MusicAlarmItem copyWith({
    bool? enabled,
    bool? repeatDaily,
    int? hour,
    int? minute,
    String? playlistId,
    String? playlistName,
  }) {
    return MusicAlarmItem(
      id: id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      playlistId: playlistId ?? this.playlistId,
      playlistName: playlistName ?? this.playlistName,
      enabled: enabled ?? this.enabled,
      repeatDaily: repeatDaily ?? this.repeatDaily,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'playlistId': playlistId,
    'playlistName': playlistName,
    'enabled': enabled,
    'repeatDaily': repeatDaily,
  };

  factory MusicAlarmItem.fromJson(Map<String, dynamic> json) {
    return MusicAlarmItem(
      id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
      hour: (json['hour'] as int? ?? 7).clamp(0, 23),
      minute: (json['minute'] as int? ?? 0).clamp(0, 59),
      playlistId: (json['playlistId'] as String?) ?? 'smart_liked',
      playlistName: (json['playlistName'] as String?) ?? 'Liked Songs',
      enabled: json['enabled'] as bool? ?? true,
      repeatDaily: json['repeatDaily'] as bool? ?? true,
    );
  }
}

/// Metadata entry for searchable Content Language / Content Country selectors.
class RegionalChoice {
  const RegionalChoice({
    required this.code,
    required this.name,
  });

  final String code;
  final String name;
}

/// Centralized, zero-lag preferences engine for:
/// - **Player & Audio** (Quality, Crossfade, History Duration, Skip Silence,
///   Normalization/Loudness, Offload, Varispeed, Hardware Processing, Progressive Seek,
///   Auto Sleep Timer / Repeat / Stop at End / Fade Out, Music Alarm,
///   12 Queue switches, 4 Others switches including `wakelock_plus`)
/// - **Content & Regional** (`"system"` auto-detected OS language & country,
///   Hide Explicit / Music Videos / YouTube Shorts, Add to Playlist Top/Bottom,
///   Show Artist Description, optional Spotify OAuth token).
class PlayerPreferencesService extends ChangeNotifier {
  PlayerPreferencesService();

  static const String systemCode = 'system';
  static const MethodChannel _audioSystemChannel = MethodChannel(
    'com.neodym.neodym/audio_system',
  );

  static const List<RegionalChoice> contentLanguages = <RegionalChoice>[
    RegionalChoice(code: systemCode, name: 'System Default'),
    RegionalChoice(code: 'en', name: 'English (en)'),
    RegionalChoice(code: 'id', name: 'Bahasa Indonesia (id)'),
    RegionalChoice(code: 'ja', name: '日本語 — Japanese (ja)'),
    RegionalChoice(code: 'ko', name: '한국어 — Korean (ko)'),
    RegionalChoice(code: 'zh', name: '中文 — Chinese (zh)'),
    RegionalChoice(code: 'ar', name: 'العربية — Arabic (ar)'),
    RegionalChoice(code: 'es', name: 'Español — Spanish (es)'),
    RegionalChoice(code: 'fr', name: 'Français — French (fr)'),
    RegionalChoice(code: 'de', name: 'Deutsch — German (de)'),
    RegionalChoice(code: 'pt', name: 'Português — Portuguese (pt)'),
    RegionalChoice(code: 'ru', name: 'Русский — Russian (ru)'),
    RegionalChoice(code: 'hi', name: 'हिन्दी — Hindi (hi)'),
    RegionalChoice(code: 'th', name: 'ไทย — Thai (th)'),
    RegionalChoice(code: 'vi', name: 'Tiếng Việt — Vietnamese (vi)'),
    RegionalChoice(code: 'tr', name: 'Türkçe — Turkish (tr)'),
  ];

  static const List<RegionalChoice> contentCountries = <RegionalChoice>[
    RegionalChoice(code: systemCode, name: 'System Default'),
    RegionalChoice(code: 'ID', name: 'Indonesia (ID)'),
    RegionalChoice(code: 'US', name: 'United States (US)'),
    RegionalChoice(code: 'GB', name: 'United Kingdom (GB)'),
    RegionalChoice(code: 'JP', name: 'Japan (JP)'),
    RegionalChoice(code: 'KR', name: 'South Korea (KR)'),
    RegionalChoice(code: 'SG', name: 'Singapore (SG)'),
    RegionalChoice(code: 'MY', name: 'Malaysia (MY)'),
    RegionalChoice(code: 'AU', name: 'Australia (AU)'),
    RegionalChoice(code: 'CA', name: 'Canada (CA)'),
    RegionalChoice(code: 'DE', name: 'Germany (DE)'),
    RegionalChoice(code: 'FR', name: 'France (FR)'),
    RegionalChoice(code: 'ES', name: 'Spain (ES)'),
    RegionalChoice(code: 'BR', name: 'Brazil (BR)'),
    RegionalChoice(code: 'MX', name: 'Mexico (MX)'),
    RegionalChoice(code: 'IN', name: 'India (IN)'),
    RegionalChoice(code: 'TH', name: 'Thailand (TH)'),
    RegionalChoice(code: 'VN', name: 'Vietnam (VN)'),
    RegionalChoice(code: 'PH', name: 'Philippines (PH)'),
    RegionalChoice(code: 'TR', name: 'Turkey (TR)'),
    RegionalChoice(code: 'SA', name: 'Saudi Arabia (SA)'),
    RegionalChoice(code: 'AE', name: 'United Arab Emirates (AE)'),
    RegionalChoice(code: 'RU', name: 'Russia (RU)'),
    RegionalChoice(code: 'TW', name: 'Taiwan (TW)'),
  ];

  SharedPreferences? _prefs;
  Timer? _alarmTicker;
  String? _lastTriggeredAlarmMinuteKey;

  /// Callback invoked when a scheduled [MusicAlarmItem] matches current time.
  void Function(MusicAlarmItem alarm)? onTriggerAlarm;

  /// Optional live cellular-data predicate wired by [NeodymController].
  bool Function()? mobileDataChecker;

  // Isolated ValueNotifiers for zero-lag reactive UI bindings
  final ValueNotifier<AudioQualityLevel> audioQualityNotifier =
      ValueNotifier<AudioQualityLevel>(AudioQualityLevel.auto);
  final ValueNotifier<DataSaverMode> dataSaverNotifier =
      ValueNotifier<DataSaverMode>(DataSaverMode.auto);
  final ValueNotifier<bool> keepScreenOnNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String> contentRegionNotifier = ValueNotifier<String>(
    '$systemCode|$systemCode',
  );

  // ---- A. Quality & Effects ----
  AudioQualityLevel _audioQuality = AudioQualityLevel.auto;
  DataSaverMode _dataSaverMode = DataSaverMode.auto;
  bool _crossfadeEnabled = false;
  int _crossfadeSeconds = 4;
  int _historyDurationSeconds = 30;
  bool _skipSilence = false;
  bool _instantSkipSilence = false;
  bool _audioNormalization = false;
  LoudnessTarget _loudnessLevel = LoudnessTarget.balanced;
  bool _enableVarispeed = true;
  bool _progressiveSeek = false;

  // ---- B. Sleep Timer & Music Alarm ----
  bool _autoSleepTimerEnabled = false;
  int _autoSleepMinutes = 30;
  bool _sleepTimerRepeat = false;
  bool _stopAtEndOfSong = false;
  bool _sleepFadeOut = true;
  final List<MusicAlarmItem> _alarms = <MusicAlarmItem>[];

  // ---- C. Queue ----
  bool _persistentQueue = true;
  bool _autoRadioQueue = false;
  bool _autoplay = true;
  bool _autoDownloadWhenLiked = false;
  bool _rememberShuffleRepeat = true;
  bool _shufflePlaylistFirst = false;
  bool _preventDuplicateInQueue = true;
  bool _autoSkipOnError = true;

  // ---- D. Others (4 toggles) ----
  bool _stopMusicOnTaskRemoval = false;
  bool _pauseWhenMuted = true;
  bool _resumeOnBluetoothConnect = false;
  bool _keepScreenOn = false;

  // ---- E. Content & Regional ----
  String _contentLanguage = systemCode;
  String _contentCountry = systemCode;
  bool _hideExplicitContent = false;
  bool _hideMusicVideos = false;
  bool _hideYouTubeShorts = true;
  bool _addToPlaylistAtTop = false;
  bool _showArtistDescription = true;
  String _spotifyAccessToken = '';

  // ---- F. Privacy & Security ----
  bool _pauseListenHistory = false;
  bool _pauseSearchHistory = false;
  bool _disableScreenshots = false;

  // ---- G. Multi-Provider AI, Lyrics Translation & Android Auto ----
  bool _aiLyricsTranslationEnabled = false;
  String _aiLyricsTargetLanguage = 'id';
  bool _aiLyricsBilingualMode = true;
  AiProviderType _aiProvider = AiProviderType.freeBuiltIn;
  String _aiLyricsGeminiApiKey = '';
  String _aiOpenAiApiKey = '';
  String _aiClaudeApiKey = '';
  String _aiDeepSeekApiKey = '';
  String _aiCustomModel = '';
  bool _androidAutoQuickPicks = true;
  bool _androidAutoPlaylists = true;
  bool _androidAutoOffline = true;

  // Getters
  AudioQualityLevel get audioQuality => _audioQuality;
  DataSaverMode get dataSaverMode => _dataSaverMode;

  /// Returns `true` when quota conservation should actively restrict bitrate,
  /// thumbnail resolution, and background Home feed payload size.
  bool isDataSaverActive({bool isMobileData = false}) {
    return _dataSaverMode == DataSaverMode.on ||
        (_dataSaverMode == DataSaverMode.auto && isMobileData);
  }

  bool get effectiveDataSaver =>
      isDataSaverActive(isMobileData: mobileDataChecker?.call() ?? false);
  bool get crossfadeEnabled => _crossfadeEnabled;
  int get crossfadeSeconds => _crossfadeSeconds;
  int get historyDurationSeconds => _historyDurationSeconds;
  bool get skipSilence => _skipSilence;
  bool get instantSkipSilence => _instantSkipSilence;
  bool get audioNormalization => _audioNormalization;
  LoudnessTarget get loudnessLevel => _loudnessLevel;
  bool get enableVarispeed => _enableVarispeed;
  bool get progressiveSeek => _progressiveSeek;

  bool get autoSleepTimerEnabled => _autoSleepTimerEnabled;
  int get autoSleepMinutes => _autoSleepMinutes;
  bool get sleepTimerRepeat => _sleepTimerRepeat;
  bool get stopAtEndOfSong => _stopAtEndOfSong;
  bool get sleepFadeOut => _sleepFadeOut;
  List<MusicAlarmItem> get alarms => List.unmodifiable(_alarms);

  bool get persistentQueue => _persistentQueue;
  bool get autoRadioQueue => _autoRadioQueue;
  bool get autoplay => _autoplay;
  bool get autoDownloadWhenLiked => _autoDownloadWhenLiked;
  bool get rememberShuffleRepeat => _rememberShuffleRepeat;
  bool get shufflePlaylistFirst => _shufflePlaylistFirst;
  bool get preventDuplicateInQueue => _preventDuplicateInQueue;
  bool get autoSkipOnError => _autoSkipOnError;

  bool get stopMusicOnTaskRemoval => _stopMusicOnTaskRemoval;
  bool get pauseWhenMuted => _pauseWhenMuted;
  bool get resumeOnBluetoothConnect => _resumeOnBluetoothConnect;
  bool get keepScreenOn => _keepScreenOn;

  String get contentLanguage => _contentLanguage;
  String get contentCountry => _contentCountry;
  bool get hideExplicitContent => _hideExplicitContent;
  bool get hideMusicVideos => _hideMusicVideos;
  bool get hideYouTubeShorts => _hideYouTubeShorts;
  bool get addToPlaylistAtTop => _addToPlaylistAtTop;
  bool get showArtistDescription => _showArtistDescription;
  String get spotifyAccessToken => _spotifyAccessToken;

  bool get pauseListenHistory => _pauseListenHistory;
  bool get pauseSearchHistory => _pauseSearchHistory;
  bool get disableScreenshots => _disableScreenshots;

  bool get aiLyricsTranslationEnabled => _aiLyricsTranslationEnabled;
  String get aiLyricsTargetLanguage => _aiLyricsTargetLanguage;
  bool get aiLyricsBilingualMode => _aiLyricsBilingualMode;
  AiProviderType get aiProvider => _aiProvider;
  String get aiLyricsGeminiApiKey => _aiLyricsGeminiApiKey;
  String get aiOpenAiApiKey => _aiOpenAiApiKey;
  String get aiClaudeApiKey => _aiClaudeApiKey;
  String get aiDeepSeekApiKey => _aiDeepSeekApiKey;
  String get aiCustomModel => _aiCustomModel;

  String apiKeyForProvider(AiProviderType provider) {
    return switch (provider) {
      AiProviderType.freeBuiltIn => '',
      AiProviderType.gemini => _aiLyricsGeminiApiKey,
      AiProviderType.openai => _aiOpenAiApiKey,
      AiProviderType.claude => _aiClaudeApiKey,
      AiProviderType.deepseek => _aiDeepSeekApiKey,
    };
  }

  String get activeAiApiKey => apiKeyForProvider(_aiProvider);

  bool get hasActiveExternalAi =>
      _aiProvider != AiProviderType.freeBuiltIn &&
      activeAiApiKey.trim().isNotEmpty;

  bool get androidAutoQuickPicks => _androidAutoQuickPicks;
  bool get androidAutoPlaylists => _androidAutoPlaylists;
  bool get androidAutoOffline => _androidAutoOffline;

  /// Effective language code resolved from OS locale when set to `"system"`.
  String get effectiveContentLanguageCode {
    if (_contentLanguage != systemCode && _contentLanguage.isNotEmpty) {
      return _contentLanguage;
    }
    try {
      final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      if (code.isNotEmpty) return code == 'in' ? 'id' : code;
    } catch (_) {}
    return 'en';
  }

  /// Effective ISO country code resolved from OS locale when set to `"system"`
  /// (e.g. `'ID'` in Indonesia, `'US'` as universal fallback).
  String get effectiveContentCountryCode {
    if (_contentCountry != systemCode && _contentCountry.isNotEmpty) {
      return _contentCountry;
    }
    try {
      final loc = WidgetsBinding.instance.platformDispatcher.locale;
      final cc = loc.countryCode?.toUpperCase();
      if (cc != null && cc.isNotEmpty) return cc;
      if (loc.languageCode == 'id' || loc.languageCode == 'in') return 'ID';
      if (loc.languageCode == 'ja') return 'JP';
      if (loc.languageCode == 'ko') return 'KR';
    } catch (_) {}
    return 'US';
  }

  /// Region search keyword suffix tailored to user's OS/selected country.
  String get regionalDiscoveryHint {
    return switch (effectiveContentCountryCode) {
      'ID' => 'indonesia',
      'JP' => 'jpop japan',
      'KR' => 'kpop korea',
      'IN' => 'india bollywood',
      'TH' => 'thai',
      'VN' => 'vpop vietnam',
      'BR' => 'brasil',
      'ES' || 'MX' => 'latin spanish',
      'FR' => 'french',
      'DE' => 'deutsch',
      'TR' => 'turkish',
      'SA' || 'AE' => 'arabic',
      _ => '',
    };
  }

  Future<void> initialize({bool startAlarmTicker = true}) async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final p = _prefs!;

      final qKey = p.getString('neodym_pa_quality');
      _audioQuality = AudioQualityLevel.values.firstWhere(
        (e) => e.key == qKey,
        orElse: () => AudioQualityLevel.auto,
      );
      final dsKey = p.getString('neodym_data_saver_mode');
      _dataSaverMode = DataSaverMode.values.firstWhere(
        (e) => e.key == dsKey,
        orElse: () => DataSaverMode.auto,
      );
      _crossfadeEnabled = p.getBool('neodym_pa_crossfade_enabled') ?? false;
      _crossfadeSeconds =
          (p.getInt('neodym_pa_crossfade_seconds') ?? 4).clamp(1, 12);
      _historyDurationSeconds =
          (p.getInt('neodym_pa_history_seconds') ?? 30).clamp(10, 120);
      _skipSilence = p.getBool('neodym_pa_skip_silence') ?? false;
      _instantSkipSilence = p.getBool('neodym_pa_instant_skip_silence') ?? false;
      _audioNormalization = p.getBool('neodym_pa_normalization') ?? false;
      final lKey = p.getString('neodym_pa_loudness');
      _loudnessLevel = LoudnessTarget.values.firstWhere(
        (e) => e.key == lKey,
        orElse: () => LoudnessTarget.balanced,
      );
      _enableVarispeed = p.getBool('neodym_pa_varispeed') ?? true;
      _progressiveSeek = p.getBool('neodym_pa_progressive_seek') ?? false;

      _autoSleepTimerEnabled = p.getBool('neodym_pa_auto_sleep') ?? false;
      _autoSleepMinutes =
          (p.getInt('neodym_pa_auto_sleep_min') ?? 30).clamp(5, 180);
      _sleepTimerRepeat = p.getBool('neodym_pa_sleep_repeat') ?? false;
      _stopAtEndOfSong = p.getBool('neodym_pa_stop_at_end') ?? false;
      _sleepFadeOut = p.getBool('neodym_pa_sleep_fade_out') ?? true;

      _alarms.clear();
      final rawAlarms = p.getString('neodym_pa_alarms');
      if (rawAlarms != null && rawAlarms.isNotEmpty) {
        final decoded = jsonDecode(rawAlarms);
        if (decoded is List) {
          _alarms.addAll(
            decoded
                .whereType<Map<String, dynamic>>()
                .map(MusicAlarmItem.fromJson),
          );
        }
      }

      _persistentQueue = p.getBool('neodym_q_persistent_queue') ?? true;
      _autoRadioQueue = p.getBool('neodym_q_auto_radio') ?? false;
      _autoplay = p.getBool('neodym_q_autoplay') ?? true;
      _autoDownloadWhenLiked = p.getBool('neodym_q_auto_download_liked') ?? false;
      _rememberShuffleRepeat =
          p.getBool('neodym_q_remember_shuffle_repeat') ?? true;
      _shufflePlaylistFirst =
          p.getBool('neodym_q_shuffle_playlist_first') ?? false;
      _preventDuplicateInQueue =
          p.getBool('neodym_q_prevent_duplicates') ?? true;
      _autoSkipOnError = p.getBool('neodym_q_auto_skip_error') ?? true;

      _stopMusicOnTaskRemoval = p.getBool('neodym_o_stop_task_removal') ?? false;
      _pauseWhenMuted = p.getBool('neodym_o_pause_when_muted') ?? true;
      _resumeOnBluetoothConnect =
          p.getBool('neodym_o_resume_bluetooth') ?? false;
      _keepScreenOn = p.getBool('neodym_o_keep_screen_on') ?? false;

      _contentLanguage = p.getString('neodym_c_language') ?? systemCode;
      _contentCountry = p.getString('neodym_c_country') ?? systemCode;
      _hideExplicitContent = p.getBool('neodym_c_hide_explicit') ?? false;
      _hideMusicVideos = p.getBool('neodym_c_hide_music_videos') ?? false;
      _hideYouTubeShorts = p.getBool('neodym_c_hide_shorts') ?? true;
      _addToPlaylistAtTop = p.getBool('neodym_c_add_playlist_top') ?? false;
      _showArtistDescription = p.getBool('neodym_c_show_artist_desc') ?? true;
      _spotifyAccessToken = p.getString('neodym_c_spotify_token') ?? '';

      _pauseListenHistory = p.getBool('neodym_priv_pause_listen') ?? false;
      _pauseSearchHistory = p.getBool('neodym_priv_pause_search') ?? false;
      _disableScreenshots = p.getBool('neodym_priv_disable_screenshots') ?? false;

      _aiLyricsTranslationEnabled = p.getBool('neodym_lt_enabled') ?? false;
      _aiLyricsTargetLanguage = p.getString('neodym_lt_target_lang') ?? 'id';
      _aiLyricsBilingualMode = p.getBool('neodym_lt_bilingual') ?? true;
      _aiLyricsGeminiApiKey = p.getString('neodym_lt_gemini_key') ?? '';
      _aiOpenAiApiKey = p.getString('neodym_ai_openai_key') ?? '';
      _aiClaudeApiKey = p.getString('neodym_ai_claude_key') ?? '';
      _aiDeepSeekApiKey = p.getString('neodym_ai_deepseek_key') ?? '';
      _aiCustomModel = p.getString('neodym_ai_custom_model') ?? '';

      final savedProviderKey = p.getString('neodym_ai_provider');
      if (savedProviderKey != null && savedProviderKey.isNotEmpty) {
        _aiProvider = AiProviderType.values.firstWhere(
          (e) => e.key == savedProviderKey,
          orElse: () => AiProviderType.freeBuiltIn,
        );
      } else {
        _aiProvider = _aiLyricsGeminiApiKey.trim().isNotEmpty
            ? AiProviderType.gemini
            : AiProviderType.freeBuiltIn;
      }

      _androidAutoQuickPicks = p.getBool('neodym_aa_quick_picks') ?? true;
      _androidAutoPlaylists = p.getBool('neodym_aa_playlists') ?? true;
      _androidAutoOffline = p.getBool('neodym_aa_offline') ?? true;

      if (_disableScreenshots) {
        unawaited(syncSecureScreen());
      }

      audioQualityNotifier.value = _audioQuality;
      dataSaverNotifier.value = _dataSaverMode;
      keepScreenOnNotifier.value = _keepScreenOn;
      contentRegionNotifier.value = '$_contentLanguage|$_contentCountry';

      if (startAlarmTicker && !kIsWeb) {
        _startAlarmChecker();
      }
      notifyListeners();
    } catch (_) {}
  }

  void _startAlarmChecker() {
    _alarmTicker?.cancel();
    _alarmTicker = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_alarms.isEmpty || onTriggerAlarm == null) return;
      final now = DateTime.now();
      final minuteKey = '${now.year}-${now.month}-${now.day}-${now.hour}:${now.minute}';
      if (_lastTriggeredAlarmMinuteKey == minuteKey) return;

      for (final alarm in _alarms) {
        if (alarm.enabled && alarm.hour == now.hour && alarm.minute == now.minute) {
          _lastTriggeredAlarmMinuteKey = minuteKey;
          onTriggerAlarm?.call(alarm);
          if (!alarm.repeatDaily) {
            unawaited(toggleAlarm(alarm.id, false));
          }
          break;
        }
      }
    });
  }

  Future<void> _setBool(String key, bool value) async {
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setBool(key, value);
    } catch (_) {}
  }

  Future<void> _setInt(String key, int value) async {
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setInt(key, value);
    } catch (_) {}
  }

  Future<void> _setString(String key, String value) async {
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setString(key, value);
    } catch (_) {}
  }

  // ---- Safe Wakelock Helper ----

  Future<void> syncWakelock({required bool playerSurfaceOpen}) async {
    final shouldKeepAwake = _keepScreenOn && playerSurfaceOpen;
    try {
      await WakelockPlus.toggle(enable: shouldKeepAwake);
    } catch (_) {
      // Safe fallback in unit/widget tests without platform channel.
    }
  }

  // ---- Quality & Effects Setters ----

  Future<void> setAudioQuality(AudioQualityLevel level) async {
    _audioQuality = level;
    audioQualityNotifier.value = level;
    notifyListeners();
    await _setString('neodym_pa_quality', level.key);
  }

  Future<void> setCrossfadeEnabled(bool v) async {
    _crossfadeEnabled = v;
    notifyListeners();
    await _setBool('neodym_pa_crossfade_enabled', v);
  }

  Future<void> setCrossfadeSeconds(int v) async {
    _crossfadeSeconds = v.clamp(1, 12);
    notifyListeners();
    await _setInt('neodym_pa_crossfade_seconds', _crossfadeSeconds);
  }

  Future<void> setHistoryDurationSeconds(int v) async {
    _historyDurationSeconds = v.clamp(10, 120);
    notifyListeners();
    await _setInt('neodym_pa_history_seconds', _historyDurationSeconds);
  }

  Future<void> setSkipSilence(bool v) async {
    _skipSilence = v;
    notifyListeners();
    await _setBool('neodym_pa_skip_silence', v);
  }

  Future<void> setInstantSkipSilence(bool v) async {
    _instantSkipSilence = v;
    notifyListeners();
    await _setBool('neodym_pa_instant_skip_silence', v);
  }

  Future<void> setAudioNormalization(bool v) async {
    _audioNormalization = v;
    notifyListeners();
    await _setBool('neodym_pa_normalization', v);
  }

  Future<void> setLoudnessLevel(LoudnessTarget level) async {
    _loudnessLevel = level;
    notifyListeners();
    await _setString('neodym_pa_loudness', level.key);
  }

  Future<void> setEnableVarispeed(bool v) async {
    _enableVarispeed = v;
    notifyListeners();
    await _setBool('neodym_pa_varispeed', v);
  }

  Future<void> setProgressiveSeek(bool v) async {
    _progressiveSeek = v;
    notifyListeners();
    await _setBool('neodym_pa_progressive_seek', v);
  }

  // ---- Sleep Timer & Alarms Setters ----

  Future<void> setAutoSleepTimerEnabled(bool v) async {
    _autoSleepTimerEnabled = v;
    notifyListeners();
    await _setBool('neodym_pa_auto_sleep', v);
  }

  Future<void> setAutoSleepMinutes(int mins) async {
    _autoSleepMinutes = mins.clamp(5, 180);
    notifyListeners();
    await _setInt('neodym_pa_auto_sleep_min', _autoSleepMinutes);
  }

  Future<void> setSleepTimerRepeat(bool v) async {
    _sleepTimerRepeat = v;
    notifyListeners();
    await _setBool('neodym_pa_sleep_repeat', v);
  }

  Future<void> setStopAtEndOfSong(bool v) async {
    _stopAtEndOfSong = v;
    notifyListeners();
    await _setBool('neodym_pa_stop_at_end', v);
  }

  Future<void> setSleepFadeOut(bool v) async {
    _sleepFadeOut = v;
    notifyListeners();
    await _setBool('neodym_pa_sleep_fade_out', v);
  }

  Future<void> addAlarm(MusicAlarmItem alarm) async {
    _alarms.add(alarm);
    notifyListeners();
    await _persistAlarms();
  }

  Future<void> toggleAlarm(String id, bool enabled) async {
    final idx = _alarms.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    _alarms[idx] = _alarms[idx].copyWith(enabled: enabled);
    notifyListeners();
    await _persistAlarms();
  }

  Future<void> deleteAlarm(String id) async {
    _alarms.removeWhere((a) => a.id == id);
    notifyListeners();
    await _persistAlarms();
  }

  Future<void> _persistAlarms() async {
    final encoded = jsonEncode(_alarms.map((a) => a.toJson()).toList());
    await _setString('neodym_pa_alarms', encoded);
  }

  // ---- Queue Setters ----

  Future<void> setPersistentQueue(bool v) async {
    _persistentQueue = v;
    notifyListeners();
    await _setBool('neodym_q_persistent_queue', v);
  }

  Future<void> setAutoRadioQueue(bool v) async {
    _autoRadioQueue = v;
    notifyListeners();
    await _setBool('neodym_q_auto_radio', v);
  }

  Future<void> setAutoplay(bool v) async {
    _autoplay = v;
    notifyListeners();
    await _setBool('neodym_q_autoplay', v);
  }

  Future<void> setAutoDownloadWhenLiked(bool v) async {
    _autoDownloadWhenLiked = v;
    notifyListeners();
    await _setBool('neodym_q_auto_download_liked', v);
  }

  Future<void> setRememberShuffleRepeat(bool v) async {
    _rememberShuffleRepeat = v;
    notifyListeners();
    await _setBool('neodym_q_remember_shuffle_repeat', v);
  }

  Future<void> setShufflePlaylistFirst(bool v) async {
    _shufflePlaylistFirst = v;
    notifyListeners();
    await _setBool('neodym_q_shuffle_playlist_first', v);
  }

  Future<void> setPreventDuplicateInQueue(bool v) async {
    _preventDuplicateInQueue = v;
    notifyListeners();
    await _setBool('neodym_q_prevent_duplicates', v);
  }

  Future<void> setAutoSkipOnError(bool v) async {
    _autoSkipOnError = v;
    notifyListeners();
    await _setBool('neodym_q_auto_skip_error', v);
  }

  // ---- Others Setters ----

  Future<void> setStopMusicOnTaskRemoval(bool v) async {
    _stopMusicOnTaskRemoval = v;
    notifyListeners();
    await _setBool('neodym_o_stop_task_removal', v);
  }

  Future<void> setPauseWhenMuted(bool v) async {
    _pauseWhenMuted = v;
    notifyListeners();
    await _setBool('neodym_o_pause_when_muted', v);
  }

  Future<void> setResumeOnBluetoothConnect(bool v) async {
    _resumeOnBluetoothConnect = v;
    notifyListeners();
    await _setBool('neodym_o_resume_bluetooth', v);
  }

  Future<void> setKeepScreenOn(bool v) async {
    _keepScreenOn = v;
    keepScreenOnNotifier.value = v;
    notifyListeners();
    await _setBool('neodym_o_keep_screen_on', v);
    if (!v) {
      await syncWakelock(playerSurfaceOpen: false);
    }
  }

  // ---- Content & Regional Setters ----

  Future<void> setContentLanguage(String code) async {
    _contentLanguage = code.isEmpty ? systemCode : code;
    contentRegionNotifier.value = '$_contentLanguage|$_contentCountry';
    notifyListeners();
    await _setString('neodym_c_language', _contentLanguage);
  }

  Future<void> setContentCountry(String code) async {
    _contentCountry = code.isEmpty ? systemCode : code;
    contentRegionNotifier.value = '$_contentLanguage|$_contentCountry';
    notifyListeners();
    await _setString('neodym_c_country', _contentCountry);
  }

  Future<void> setHideExplicitContent(bool v) async {
    _hideExplicitContent = v;
    notifyListeners();
    await _setBool('neodym_c_hide_explicit', v);
  }

  Future<void> setHideMusicVideos(bool v) async {
    _hideMusicVideos = v;
    notifyListeners();
    await _setBool('neodym_c_hide_music_videos', v);
  }

  Future<void> setHideYouTubeShorts(bool v) async {
    _hideYouTubeShorts = v;
    notifyListeners();
    await _setBool('neodym_c_hide_shorts', v);
  }

  Future<void> setAddToPlaylistAtTop(bool v) async {
    _addToPlaylistAtTop = v;
    notifyListeners();
    await _setBool('neodym_c_add_playlist_top', v);
  }

  Future<void> setShowArtistDescription(bool v) async {
    _showArtistDescription = v;
    notifyListeners();
    await _setBool('neodym_c_show_artist_desc', v);
  }

  Future<void> setSpotifyAccessToken(String token) async {
    _spotifyAccessToken = token.trim();
    notifyListeners();
    await _setString('neodym_c_spotify_token', _spotifyAccessToken);
  }

  // ---- Privacy & Security Setters ----

  Future<void> setPauseListenHistory(bool v) async {
    _pauseListenHistory = v;
    notifyListeners();
    await _setBool('neodym_priv_pause_listen', v);
  }

  Future<void> setPauseSearchHistory(bool v) async {
    _pauseSearchHistory = v;
    notifyListeners();
    await _setBool('neodym_priv_pause_search', v);
  }

  Future<void> setDisableScreenshots(bool v) async {
    _disableScreenshots = v;
    notifyListeners();
    await _setBool('neodym_priv_disable_screenshots', v);
    await syncSecureScreen();
  }

  /// Applies or clears Android `WindowManager.LayoutParams.FLAG_SECURE` so
  /// screenshots, screen recordings, and Recent Apps preview are protected.
  Future<void> syncSecureScreen() async {
    if (kIsWeb) return;
    try {
      await _audioSystemChannel.invokeMethod<bool>('setSecureScreen', {
        'enabled': _disableScreenshots,
      });
    } catch (_) {
      // Safe fallback on iOS/desktop or headless tests without platform channel.
    }
  }

  /// Launches Android's native "Open by default" (`Open supported links`)
  /// system settings screen for Neodym.
  Future<bool> openSupportedLinksSystemSettings() async {
    if (kIsWeb) return false;
    try {
      final ok = await _audioSystemChannel.invokeMethod<bool>(
        'openSupportedLinksSettings',
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- AI Lyrics Translation & Android Auto Setters ----

  Future<void> setAiLyricsTranslationEnabled(bool v) async {
    _aiLyricsTranslationEnabled = v;
    notifyListeners();
    await _setBool('neodym_lt_enabled', v);
  }

  Future<void> setAiLyricsTargetLanguage(String code) async {
    final cleaned = code.trim();
    if (cleaned.isEmpty) return;
    _aiLyricsTargetLanguage = cleaned;
    notifyListeners();
    await _setString('neodym_lt_target_lang', cleaned);
  }

  Future<void> setAiLyricsBilingualMode(bool v) async {
    _aiLyricsBilingualMode = v;
    notifyListeners();
    await _setBool('neodym_lt_bilingual', v);
  }

  Future<void> setDataSaverMode(DataSaverMode mode) async {
    _dataSaverMode = mode;
    dataSaverNotifier.value = mode;
    notifyListeners();
    await _setString('neodym_data_saver_mode', mode.key);
  }

  Future<void> setAiProvider(AiProviderType provider) async {
    _aiProvider = provider;
    notifyListeners();
    await _setString('neodym_ai_provider', provider.key);
  }

  Future<void> setApiKeyForProvider(AiProviderType provider, String key) async {
    final cleaned = key.trim();
    switch (provider) {
      case AiProviderType.freeBuiltIn:
        return;
      case AiProviderType.gemini:
        _aiLyricsGeminiApiKey = cleaned;
        await _setString('neodym_lt_gemini_key', cleaned);
      case AiProviderType.openai:
        _aiOpenAiApiKey = cleaned;
        await _setString('neodym_ai_openai_key', cleaned);
      case AiProviderType.claude:
        _aiClaudeApiKey = cleaned;
        await _setString('neodym_ai_claude_key', cleaned);
      case AiProviderType.deepseek:
        _aiDeepSeekApiKey = cleaned;
        await _setString('neodym_ai_deepseek_key', cleaned);
    }
    notifyListeners();
  }

  Future<void> setAiCustomModel(String model) async {
    _aiCustomModel = model.trim();
    notifyListeners();
    await _setString('neodym_ai_custom_model', _aiCustomModel);
  }

  Future<void> setAiLyricsGeminiApiKey(String key) async {
    final cleaned = key.trim();
    _aiLyricsGeminiApiKey = cleaned;
    if (cleaned.isNotEmpty && _aiProvider == AiProviderType.freeBuiltIn) {
      _aiProvider = AiProviderType.gemini;
      await _setString('neodym_ai_provider', _aiProvider.key);
    } else if (cleaned.isEmpty && _aiProvider == AiProviderType.gemini) {
      _aiProvider = AiProviderType.freeBuiltIn;
      await _setString('neodym_ai_provider', _aiProvider.key);
    }
    notifyListeners();
    await _setString('neodym_lt_gemini_key', _aiLyricsGeminiApiKey);
  }

  Future<void> setAndroidAutoQuickPicks(bool v) async {
    _androidAutoQuickPicks = v;
    notifyListeners();
    await _setBool('neodym_aa_quick_picks', v);
  }

  Future<void> setAndroidAutoPlaylists(bool v) async {
    _androidAutoPlaylists = v;
    notifyListeners();
    await _setBool('neodym_aa_playlists', v);
  }

  Future<void> setAndroidAutoOffline(bool v) async {
    _androidAutoOffline = v;
    notifyListeners();
    await _setBool('neodym_aa_offline', v);
  }

  @override
  void dispose() {
    _alarmTicker?.cancel();
    audioQualityNotifier.dispose();
    dataSaverNotifier.dispose();
    keepScreenOnNotifier.dispose();
    contentRegionNotifier.dispose();
    super.dispose();
  }
}
