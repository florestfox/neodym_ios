import 'dart:convert';

import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/unified_online_search_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cached YouTube Music-style Home discovery payload (Quick Picks, Trending &
/// New Releases, plus rich extended shelves).
class OnlineHomeFeed {
  const OnlineHomeFeed({
    required this.quickPicks,
    required this.trendingReleases,
    required this.fetchedAtMs,
    this.extraShelves = const [],
  });

  static const OnlineHomeFeed empty = OnlineHomeFeed(
    quickPicks: [],
    trendingReleases: [],
    fetchedAtMs: 0,
    extraShelves: [],
  );

  final List<NeodymTrack> quickPicks;
  final List<NeodymTrack> trendingReleases;
  final int fetchedAtMs;
  final List<HomeDiscoveryShelf> extraShelves;

  bool get isEmpty => quickPicks.isEmpty && trendingReleases.isEmpty;

  OnlineHomeFeed copyWith({
    List<NeodymTrack>? quickPicks,
    List<NeodymTrack>? trendingReleases,
    int? fetchedAtMs,
    List<HomeDiscoveryShelf>? extraShelves,
  }) {
    return OnlineHomeFeed(
      quickPicks: quickPicks ?? this.quickPicks,
      trendingReleases: trendingReleases ?? this.trendingReleases,
      fetchedAtMs: fetchedAtMs ?? this.fetchedAtMs,
      extraShelves: extraShelves ?? this.extraShelves,
    );
  }

  bool isFresh({int ttlMs = 30 * 60 * 1000}) {
    if (isEmpty || fetchedAtMs <= 0) return false;
    return (DateTime.now().millisecondsSinceEpoch - fetchedAtMs) < ttlMs;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'fetchedAtMs': fetchedAtMs,
      'quickPicks': quickPicks.map((t) => t.toCacheMap()).toList(),
      'trendingReleases': trendingReleases.map((t) => t.toCacheMap()).toList(),
      'extraShelves': extraShelves.map((s) => s.toJson()).toList(),
    };
  }

  factory OnlineHomeFeed.fromJson(Map<String, dynamic> map) {
    final rawQuick = map['quickPicks'];
    final rawTrending = map['trendingReleases'];
    final rawExtra = map['extraShelves'];
    final quick = rawQuick is List
        ? rawQuick
              .whereType<Map<String, dynamic>>()
              .map(NeodymTrack.fromCacheMap)
              .where((t) => (t.sourceId?.isNotEmpty ?? false))
              .toList(growable: false)
        : const <NeodymTrack>[];
    final trending = rawTrending is List
        ? rawTrending
              .whereType<Map<String, dynamic>>()
              .map(NeodymTrack.fromCacheMap)
              .where((t) => (t.sourceId?.isNotEmpty ?? false))
              .toList(growable: false)
        : const <NeodymTrack>[];
    final extra = rawExtra is List
        ? rawExtra
              .whereType<Map<String, dynamic>>()
              .map(HomeDiscoveryShelf.fromJson)
              .where((s) => s.hasContent)
              .toList(growable: false)
        : const <HomeDiscoveryShelf>[];
    return OnlineHomeFeed(
      quickPicks: quick,
      trendingReleases: trending,
      fetchedAtMs: (map['fetchedAtMs'] as num?)?.toInt() ?? 0,
      extraShelves: extra,
    );
  }
}

/// Dedicated repository strictly for **online internet catalogs & streaming**
/// (YouTube Music Home/Explore feeds, online search, Spotify/Apple Music imports).
/// Uses lightweight two-tier caching (hot memory + `shared_preferences`) so tab
/// switches stay locked at 60/120fps without redundant network requests.
class OnlineMusicRepository {
  OnlineMusicRepository({
    required this.onlineService,
    UnifiedOnlineSearchService? unifiedSearchService,
  }) : unifiedSearchService =
           unifiedSearchService ??
           UnifiedOnlineSearchService(onlineService: onlineService);

  static const String _kPrefPrefix = 'neodym_home_feed_v4_';
  static const int _wifiCacheTtlMs = 2 * 60 * 60 * 1000; // 2 hours on Wi-Fi
  static const int _dataSaverCacheTtlMs = 6 * 60 * 60 * 1000; // 6 hours on Data Saver
  static const int _searchCacheTtlMs = 20 * 60 * 1000; // 20 minutes LRU search cache

  final OnlineMusicService onlineService;
  final UnifiedOnlineSearchService unifiedSearchService;
  final Map<String, OnlineHomeFeed> _memoryCache = <String, OnlineHomeFeed>{};
  final Map<String, ({List<NeodymTrack> tracks, int cachedAtMs})> _searchCache =
      <String, ({List<NeodymTrack> tracks, int cachedAtMs})>{};
  PlayerPreferencesService? _playerPrefs;

  int get effectiveHomeCacheTtlMs =>
      (_playerPrefs?.effectiveDataSaver ?? false)
      ? _dataSaverCacheTtlMs
      : _wifiCacheTtlMs;

  void attachPlayerPreferences(PlayerPreferencesService prefs) {
    _playerPrefs = prefs;
    unifiedSearchService.attachPlayerPreferences(prefs);
  }

  String _cacheKey(NeodymMood mood, String hl, String gl) =>
      '${mood.key}_${hl.toLowerCase()}_${gl.toUpperCase()}';

  /// Synchronously peeks hot in-memory cache for zero-frame-drop tab switches.
  OnlineHomeFeed? peekMemoryCache({
    required NeodymMood mood,
    required String hl,
    required String gl,
  }) {
    return _memoryCache[_cacheKey(mood, hl, gl)];
  }

  /// Loads previously cached Home feed from memory or `shared_preferences`.
  Future<OnlineHomeFeed?> loadCachedFeed({
    required NeodymMood mood,
    required String hl,
    required String gl,
  }) async {
    final key = _cacheKey(mood, hl, gl);
    final mem = _memoryCache[key];
    if (mem != null && !mem.isEmpty) {
      return mem;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_kPrefPrefix$key');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final feed = OnlineHomeFeed.fromJson(decoded);
        if (!feed.isEmpty) {
          _memoryCache[key] = feed;
          return feed;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches dynamic YouTube Music Home recommendations tailored to [mood],
  /// device/content language [hl], and country [gl], backed by two-tier caching.
  Future<OnlineHomeFeed> fetchHomeFeed({
    required NeodymMood mood,
    required String hl,
    required String gl,
    bool forceRefresh = false,
  }) async {
    final key = _cacheKey(mood, hl, gl);

    if (!forceRefresh) {
      final cached = await loadCachedFeed(mood: mood, hl: hl, gl: gl);
      if (cached != null && cached.isFresh(ttlMs: effectiveHomeCacheTtlMs)) {
        return cached;
      }
    }

    OnlineHomeFeed fresh;
    if (mood == NeodymMood.all) {
      final shelves = await onlineService.fetchRegionalHomeShelves(
        hl: hl,
        gl: gl,
      );
      fresh = OnlineHomeFeed(
        quickPicks: shelves.quickPicks
            .where((t) => t.isOnline)
            .toList(growable: false),
        trendingReleases: shelves.trendingAndNewReleases
            .where((t) => t.isOnline)
            .toList(growable: false),
        fetchedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      final moodTracks = await onlineService.fetchMoodRecommendations(
        mood,
        forceRefresh: forceRefresh,
      );
      final cachedAll = await loadCachedFeed(
        mood: NeodymMood.all,
        hl: hl,
        gl: gl,
      );
      List<NeodymTrack> trending = cachedAll?.trendingReleases ?? const [];
      if (trending.isEmpty) {
        final shelves = await onlineService.fetchRegionalHomeShelves(
          hl: hl,
          gl: gl,
        );
        trending = shelves.trendingAndNewReleases
            .where((t) => t.isOnline)
            .toList(growable: false);
      }

      fresh = OnlineHomeFeed(
        quickPicks: moodTracks
            .where((t) => t.isOnline)
            .toList(growable: false),
        trendingReleases: trending,
        fetchedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
    }

    if (!fresh.isEmpty) {
      _memoryCache[key] = fresh;
      await _persistFeed(key, fresh);
      return fresh;
    }

    // If network failed transiently, fall back cleanly to any stale cached copy
    final stale = await loadCachedFeed(mood: mood, hl: hl, gl: gl);
    return stale ?? OnlineHomeFeed.empty;
  }

  Future<void> _persistFeed(String key, OnlineHomeFeed feed) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_kPrefPrefix$key', jsonEncode(feed.toJson()));
    } catch (_) {}
  }

  /// Persists fetched extended discovery shelves alongside the cached Home feed.
  Future<void> cacheExtraShelves({
    required NeodymMood mood,
    required String hl,
    required String gl,
    required OnlineHomeFeed updatedFeed,
  }) async {
    final key = _cacheKey(mood, hl, gl);
    _memoryCache[key] = updatedFeed;
    await _persistFeed(key, updatedFeed);
  }

  /// Strictly searches online internet tracks across 1 or all 5 ecosystems
  /// (never includes device local files) with 20-minute LRU caching to avoid
  /// wasting mobile data quota on repeated queries.
  Future<List<NeodymTrack>> searchOnlineOnly(
    String query, {
    OnlineSearchPlatform platform = OnlineSearchPlatform.all,
    int limit = 80,
  }) async {
    final norm = query.trim().toLowerCase();
    final cacheKey = '${platform.name}|$norm|$limit';
    final now = DateTime.now().millisecondsSinceEpoch;
    final cached = _searchCache[cacheKey];
    if (cached != null && (now - cached.cachedAtMs) < _searchCacheTtlMs) {
      return cached.tracks;
    }

    final results = await unifiedSearchService.search(
      query,
      platform: platform,
      limit: limit,
    );
    final onlineOnly = results.where((t) => t.isOnline).toList(growable: false);
    if (onlineOnly.isNotEmpty) {
      if (_searchCache.length >= 15) {
        _searchCache.remove(_searchCache.keys.first);
      }
      _searchCache[cacheKey] = (tracks: onlineOnly, cachedAtMs: now);
    }
    return onlineOnly;
  }

  /// Loads the next paginated batch of relevant online search results.
  Future<List<NeodymTrack>> searchMoreOnlineOnly(
    String query, {
    OnlineSearchPlatform platform = OnlineSearchPlatform.all,
    required int offset,
    int limit = 40,
  }) async {
    final results = await unifiedSearchService.searchMore(
      query,
      platform: platform,
      offset: offset,
      limit: limit,
    );
    return results.where((t) => t.isOnline).toList(growable: false);
  }

  Future<ResolvedAudioStream?> resolveTrackStream(
    NeodymTrack track, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) {
    return onlineService.resolveTrackStream(
      track,
      forceRefresh: forceRefresh,
      forOfflineDownload: forOfflineDownload,
    );
  }

  Future<ResolvedAudioStream?> resolveStream(
    String videoId, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) {
    return onlineService.resolveAudioStream(
      videoId,
      forceRefresh: forceRefresh,
      forOfflineDownload: forOfflineDownload,
    );
  }
}
