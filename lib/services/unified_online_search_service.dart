import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/player_preferences_service.dart';

/// Selectable online ecosystem filter in the Search tab.
enum OnlineSearchPlatform {
  all('all', null),
  youtubeMusic('youtube', 'youtube'),
  spotify('spotify', 'spotify'),
  appleMusic('apple_music', 'apple_music'),
  deezer('deezer', 'deezer'),
  soundCloud('soundcloud', 'soundcloud');

  const OnlineSearchPlatform(this.key, this.providerFilter);

  final String key;
  final String? providerFilter;
}

/// Unified 5-platform no-login music search engine covering:
/// 1. **YouTube Music** (catalog + direct ad-free audio streams)
/// 2. **Deezer** (`https://api.deezer.com/search?q=...` + HD `cover_xl`/`cover_big` + MP3 preview)
/// 3. **Apple Music** (`https://itunes.apple.com/search` + 600x600 HD cover + AAC preview + public link import)
/// 4. **Spotify** (`open.spotify.com` track/album/playlist parser + optional OAuth + studio catalog)
/// 5. **SoundCloud** (public `soundcloud.com` oEmbed/hydration parser + SoundCloud v2 / matched catalog)
class UnifiedOnlineSearchService {
  UnifiedOnlineSearchService({
    required this.onlineService,
    http.Client? httpClient,
    this._playerPrefs,
  }) : _http = httpClient ?? onlineService.httpClient;

  final OnlineMusicService onlineService;
  final http.Client _http;
  PlayerPreferencesService? _playerPrefs;

  String? _cachedSoundCloudClientId;
  bool _probedSoundCloudClientId = false;

  void attachPlayerPreferences(PlayerPreferencesService prefs) {
    _playerPrefs = prefs;
  }

  /// Checks whether [input] is a public SoundCloud track or set URL.
  static bool isSoundCloudLink(String input) {
    final trimmed = input.trim().toLowerCase();
    return trimmed.contains('soundcloud.com/') ||
        trimmed.contains('on.soundcloud.com/');
  }

  /// Checks whether [input] is a public Deezer track URL.
  static bool isDeezerLink(String input) {
    final trimmed = input.trim().toLowerCase();
    return trimmed.contains('deezer.com/') && trimmed.contains('/track/');
  }

  /// Checks whether [input] is a direct YouTube / YouTube Music watch URL.
  static String? extractYouTubeVideoIdFromUrl(String input) {
    final trimmed = input.trim();
    final shortMatch = RegExp(
      r'youtu\.be/([a-zA-Z0-9_-]{11})',
    ).firstMatch(trimmed);
    if (shortMatch != null) return shortMatch.group(1);

    final watchMatch = RegExp(
      r'[?&]v=([a-zA-Z0-9_-]{11})',
    ).firstMatch(trimmed);
    if (watchMatch != null) return watchMatch.group(1);
    return null;
  }

  /// Searches across one or all 5 music platforms without requiring any login.
  Future<List<NeodymTrack>> search(
    String rawQuery, {
    OnlineSearchPlatform platform = OnlineSearchPlatform.all,
    int limit = 80,
  }) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return const [];

    // 1. Direct pasted link auto-routing (works regardless of selected chip)
    if (OnlineMusicService.isSpotifyLink(query)) {
      return onlineService.importSpotifyLink(query);
    }
    if (OnlineMusicService.isAppleMusicLink(query)) {
      final singleTrack = await _lookupAppleMusicTrackFromUrl(query);
      if (singleTrack.isNotEmpty) return singleTrack;
      final bundle = await onlineService.importExternalPlaylistOrAlbum(query);
      return bundle?.tracks ?? const [];
    }
    if (isSoundCloudLink(query)) {
      return importSoundCloudLink(query);
    }
    if (isDeezerLink(query)) {
      final dz = await _importDeezerTrackLink(query);
      if (dz.isNotEmpty) return dz;
    }
    final ytVideoId = extractYouTubeVideoIdFromUrl(query);
    if (ytVideoId != null) {
      return onlineService.searchOnline(ytVideoId, limit: 4);
    }

    // 2. Single-platform targeted search
    switch (platform) {
      case OnlineSearchPlatform.youtubeMusic:
        return onlineService.searchOnline(query, limit: limit);
      case OnlineSearchPlatform.deezer:
        final dz = await searchDeezer(query, limit: limit);
        if (dz.isNotEmpty) return dz;
        return onlineService.searchYouTubeForProvider(
          query,
          sourceProvider: 'deezer',
          albumLabel: 'Deezer Catalog',
          limit: limit,
        );
      case OnlineSearchPlatform.appleMusic:
        final am = await searchAppleMusic(query, limit: limit);
        if (am.isNotEmpty) return am;
        return onlineService.searchYouTubeForProvider(
          query,
          sourceProvider: 'apple_music',
          albumLabel: 'Apple Music',
          limit: limit,
        );
      case OnlineSearchPlatform.spotify:
        return searchSpotify(query, limit: limit);
      case OnlineSearchPlatform.soundCloud:
        return searchSoundCloud(query, limit: limit);
      case OnlineSearchPlatform.all:
        return _searchAllPlatforms(query, limit: limit);
    }
  }

  Future<List<NeodymTrack>> _searchAllPlatforms(
    String query, {
    required int limit,
  }) async {
    final ytLimit = (limit * 0.55).ceil().clamp(24, 50);
    final catalogLimit = (limit * 0.45).ceil().clamp(20, 40);
    final results = await Future.wait<List<NeodymTrack>>([
      onlineService
          .searchOnline(query, limit: ytLimit)
          .catchError((_) => const <NeodymTrack>[]),
      searchDeezer(
        query,
        limit: catalogLimit,
      ).catchError((_) => const <NeodymTrack>[]),
      searchAppleMusic(
        query,
        limit: catalogLimit,
      ).catchError((_) => const <NeodymTrack>[]),
    ]);

    final ytTracks = results[0];
    final dzTracks = results[1];
    final amTracks = results[2];

    // Interleave all relevant results across ecosystems without cutting off at 12.
    final combined = <NeodymTrack>[];
    final seenIds = <int>{};
    final maxLen = [
      ytTracks.length,
      dzTracks.length,
      amTracks.length,
    ].reduce((a, b) => a > b ? a : b);

    for (var i = 0; i < maxLen && combined.length < limit; i++) {
      if (i < ytTracks.length && seenIds.add(ytTracks[i].id)) {
        combined.add(ytTracks[i]);
      }
      if (i < dzTracks.length &&
          combined.length < limit &&
          seenIds.add(dzTracks[i].id)) {
        combined.add(dzTracks[i]);
      }
      if (i < amTracks.length &&
          combined.length < limit &&
          seenIds.add(amTracks[i].id)) {
        combined.add(amTracks[i]);
      }
    }

    return combined;
  }

  /// Loads an additional paginated batch of relevant results when the user
  /// scrolls deeper in Search so matching tracks are never capped.
  Future<List<NeodymTrack>> searchMore(
    String rawQuery, {
    OnlineSearchPlatform platform = OnlineSearchPlatform.all,
    required int offset,
    int limit = 40,
  }) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return const [];

    switch (platform) {
      case OnlineSearchPlatform.deezer:
        return searchDeezer(query, limit: limit, index: offset);
      case OnlineSearchPlatform.appleMusic:
        return searchAppleMusic(query, limit: limit, offset: offset);
      case OnlineSearchPlatform.spotify:
        final dz = await searchDeezer(query, limit: limit, index: offset);
        return dz
            .map(
              (t) => NeodymTrack.online(
                sourceId: (t.sourceId ?? 'sp_${t.id}').replaceFirst(
                  'dz_',
                  'sp_',
                ),
                title: t.title,
                artist: t.artist,
                album: t.album,
                duration: t.duration,
                artworkUrl: t.artworkUrl,
                previewUrl: t.previewUrl,
                isExplicit: t.isExplicit,
                sourceProvider: 'spotify',
                format: 'OGG',
                techInfo: const AudioTechInfo(codec: 'OGG', bitrateKbps: 320),
              ),
            )
            .toList(growable: false);
      case OnlineSearchPlatform.youtubeMusic:
        return onlineService.searchOnline('$query audio tracks', limit: limit);
      case OnlineSearchPlatform.soundCloud:
        return onlineService.searchYouTubeForProvider(
          '$query remix audio',
          sourceProvider: 'soundcloud',
          albumLabel: 'SoundCloud',
          limit: limit,
        );
      case OnlineSearchPlatform.all:
        final results = await Future.wait<List<NeodymTrack>>([
          searchDeezer(
            query,
            limit: (limit ~/ 2).clamp(15, 35),
            index: offset,
          ).catchError((_) => const <NeodymTrack>[]),
          searchAppleMusic(
            query,
            limit: (limit ~/ 2).clamp(15, 35),
            offset: offset,
          ).catchError((_) => const <NeodymTrack>[]),
        ]);
        final combined = <NeodymTrack>[];
        final seen = <int>{};
        final maxLen = math.max(results[0].length, results[1].length);
        for (var i = 0; i < maxLen && combined.length < limit; i++) {
          if (i < results[0].length && seen.add(results[0][i].id)) {
            combined.add(results[0][i]);
          }
          if (i < results[1].length &&
              combined.length < limit &&
              seen.add(results[1][i].id)) {
            combined.add(results[1][i]);
          }
        }
        return combined;
    }
  }

  /// Builds a randomized, genre-relevant Up Next AutoMix pool inspired by [seed]
  /// (combining YouTube Music `RDAMVM` watch radio, Deezer artist/genre radio,
  /// and Apple Music `primaryGenreName` discovery) while filtering out duplicate
  /// covers of [seed.title] and enforcing multi-artist diversity.
  Future<List<NeodymTrack>> fetchGenreRelevantAutoMix(
    NeodymTrack seed, {
    int limit = 26,
    Set<String>? excludeSignatures,
  }) async {
    final normalizedSeedTitle = _normalizeCoreTitle(seed.title);
    final blockedSigs = <String>{
      ...?excludeSignatures,
      _trackSignature(seed),
    };

    String? discoveredGenre;

    Future<List<NeodymTrack>> fetchDeezerArtistRadio() async {
      try {
        final searchQuery = '${seed.artist} ${seed.title}'.trim();
        if (searchQuery.isEmpty) return const [];
        final searchRes = await _http
            .get(
              Uri.parse(
                'https://api.deezer.com/search?q=${Uri.encodeQueryComponent(searchQuery)}&limit=3',
              ),
              headers: const {'Accept': 'application/json'},
            )
            .timeout(const Duration(seconds: 5));
        if (searchRes.statusCode != 200 || searchRes.bodyBytes.isEmpty) {
          return const [];
        }
        final decoded = jsonDecode(utf8.decode(searchRes.bodyBytes));
        final data = decoded is Map<String, dynamic> ? decoded['data'] : null;
        if (data is! List || data.isEmpty) return const [];
        final first = data.whereType<Map<String, dynamic>>().firstOrNull;
        final artistId = first?['artist']?['id']?.toString().trim();
        if (artistId == null || artistId.isEmpty) return const [];

        final radioRes = await _http
            .get(
              Uri.parse('https://api.deezer.com/artist/$artistId/radio?limit=25'),
              headers: const {'Accept': 'application/json'},
            )
            .timeout(const Duration(seconds: 5));
        if (radioRes.statusCode != 200 || radioRes.bodyBytes.isEmpty) {
          return const [];
        }
        return parseDeezerJson(
          jsonDecode(utf8.decode(radioRes.bodyBytes)),
          hideExplicit: _playerPrefs?.hideExplicitContent ?? false,
          limit: 25,
        );
      } catch (_) {
        return const [];
      }
    }

    Future<String?> discoverGenreFromItunes() async {
      try {
        final term = '${seed.title} ${seed.artist}'.trim();
        if (term.isEmpty) return null;
        final res = await _http
            .get(
              Uri.parse(
                'https://itunes.apple.com/search?term=${Uri.encodeQueryComponent(term)}&media=music&entity=song&limit=3',
              ),
              headers: const {'Accept': 'application/json'},
            )
            .timeout(const Duration(seconds: 5));
        if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        final results = decoded is Map<String, dynamic>
            ? decoded['results']
            : null;
        if (results is! List) return null;
        for (final item in results.whereType<Map<String, dynamic>>()) {
          final genre = (item['primaryGenreName'] as String?)?.trim() ?? '';
          if (genre.isNotEmpty && genre.toLowerCase() != 'music') {
            return genre;
          }
        }
      } catch (_) {}
      return null;
    }

    final parallel = await Future.wait<dynamic>([
      OnlineMusicService.isYouTubeVideoId(seed.sourceId)
          ? onlineService
                .fetchWatchAutoMixTracks(seed.sourceId!, limit: 22)
                .catchError((_) => const <NeodymTrack>[])
          : onlineService
                .searchOnline('${seed.artist} mix audio', limit: 20)
                .catchError((_) => const <NeodymTrack>[]),
      fetchDeezerArtistRadio(),
      discoverGenreFromItunes(),
    ]);

    final ytAutoMix = parallel[0] as List<NeodymTrack>;
    final deezerRadio = parallel[1] as List<NeodymTrack>;
    discoveredGenre = parallel[2] as String?;

    var genreTracks = const <NeodymTrack>[];
    if (discoveredGenre != null && discoveredGenre.isNotEmpty) {
      genreTracks = await searchDeezer(
        '$discoveredGenre hits',
        limit: 18,
      ).catchError((_) => const <NeodymTrack>[]);
      if (genreTracks.isEmpty) {
        genreTracks = await onlineService
            .searchOnline('$discoveredGenre mix audio', limit: 18)
            .catchError((_) => const <NeodymTrack>[]);
      }
    }

    final pool = <NeodymTrack>[
      ...ytAutoMix,
      ...deezerRadio,
      ...genreTracks,
    ];

    if (pool.length < 8) {
      final fallback = await onlineService
          .searchOnline('${seed.title} ${seed.artist} mix audio', limit: 24)
          .catchError((_) => const <NeodymTrack>[]);
      pool.addAll(fallback);
    }

    final filtered = <NeodymTrack>[];
    final seenSigs = <String>{...blockedSigs};
    final artistCounts = <String, int>{};

    for (final candidate in pool) {
      if (candidate.id == seed.id) continue;
      final sig = _trackSignature(candidate);
      if (seenSigs.contains(sig)) continue;

      // Avoid queuing multiple covers/remixes of the exact same searched song
      final coreTitle = _normalizeCoreTitle(candidate.title);
      if (normalizedSeedTitle.length >= 3 && coreTitle == normalizedSeedTitle) {
        continue;
      }

      // Enforce multi-artist diversity within the genre (max 3 per artist)
      final artistKey = candidate.artist.toLowerCase().trim();
      final count = artistCounts[artistKey] ?? 0;
      if (artistKey.isNotEmpty &&
          artistKey != 'youtube music' &&
          count >= 3 &&
          filtered.length < limit) {
        continue;
      }

      seenSigs.add(sig);
      if (artistKey.isNotEmpty) {
        artistCounts[artistKey] = count + 1;
      }
      filtered.add(candidate);
    }

    // Shuffle randomly so each song played from search yields a fresh,
    // unpredictable genre-relevant AutoMix order!
    filtered.shuffle(math.Random());
    return filtered.take(limit).toList(growable: false);
  }

  static String _normalizeCoreTitle(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '')
        .replaceAll(RegExp(r'\s+(?:feat\.?|ft\.?)\s+.*$'), '')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _trackSignature(NeodymTrack track) =>
      '${_normalizeCoreTitle(track.title)}|${track.artist.toLowerCase().trim()}';

  // ---------------------------------------------------------------------------
  // 1. DEEZER PUBLIC REST API (`https://api.deezer.com/search?q=...`)
  // ---------------------------------------------------------------------------

  Future<List<NeodymTrack>> searchDeezer(
    String query, {
    int limit = 50,
    int index = 0,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;

    try {
      final uri = Uri.parse(
        'https://api.deezer.com/search?q=${Uri.encodeQueryComponent(cleaned)}&limit=${limit.clamp(1, 80)}&index=${index.clamp(0, 500)}',
      );
      final res = await _http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return const [];

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return parseDeezerJson(
        decoded,
        hideExplicit: hideExplicit,
        limit: limit,
      );
    } catch (_) {
      return const [];
    }
  }

  /// Pure static parser for standard Deezer Search JSON (`data[]`).
  static List<NeodymTrack> parseDeezerJson(
    dynamic decoded, {
    bool hideExplicit = false,
    int limit = 20,
    String sourceProvider = 'deezer',
    String idPrefix = 'dz_',
  }) {
    if (decoded is! Map<String, dynamic>) return const [];
    final data = decoded['data'];
    if (data is! List) return const [];

    final tracks = <NeodymTrack>[];
    for (final item in data.whereType<Map<String, dynamic>>()) {
      final rawId = item['id']?.toString().trim() ?? '';
      final title = (item['title'] as String?)?.trim() ?? '';
      if (rawId.isEmpty || title.isEmpty) continue;

      final isExplicit = item['explicit_lyrics'] == true;
      if (hideExplicit && isExplicit) continue;

      final durationSec = (item['duration'] as num?)?.toInt() ?? 0;
      final preview = (item['preview'] as String?)?.trim();

      final artistObj = item['artist'];
      final artistName = (artistObj is Map<String, dynamic>)
          ? ((artistObj['name'] as String?)?.trim() ?? 'Unknown Artist')
          : 'Unknown Artist';

      final albumObj = item['album'];
      var albumTitle = 'Deezer';
      String? coverUrl;
      if (albumObj is Map<String, dynamic>) {
        final rawAlb = (albumObj['title'] as String?)?.trim();
        if (rawAlb != null && rawAlb.isNotEmpty) {
          albumTitle = rawAlb;
        }
        coverUrl =
            (albumObj['cover_xl'] as String?) ??
            (albumObj['cover_big'] as String?) ??
            (albumObj['cover_medium'] as String?);
      }
      if ((coverUrl == null || coverUrl.isEmpty) &&
          artistObj is Map<String, dynamic>) {
        coverUrl = (artistObj['picture_big'] as String?);
      }

      tracks.add(
        NeodymTrack.online(
          sourceId: '$idPrefix$rawId',
          title: title,
          artist: artistName,
          album: albumTitle,
          duration: Duration(seconds: durationSec),
          artworkUrl: coverUrl,
          previewUrl: (preview != null && preview.isNotEmpty) ? preview : null,
          isExplicit: isExplicit,
          sourceProvider: sourceProvider,
          format: 'MP3',
          techInfo: const AudioTechInfo(codec: 'MP3', bitrateKbps: 320),
        ),
      );
      if (tracks.length >= limit) break;
    }
    return tracks;
  }

  Future<List<NeodymTrack>> _importDeezerTrackLink(String url) async {
    final match = RegExp(r'deezer\.com/(?:[a-z]{2}/)?track/(\d+)').firstMatch(
      url,
    );
    if (match == null) return const [];
    final trackId = match.group(1)!;
    try {
      final res = await _http
          .get(Uri.parse('https://api.deezer.com/track/$trackId'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];
      final item = jsonDecode(utf8.decode(res.bodyBytes));
      if (item is Map<String, dynamic>) {
        return parseDeezerJson({'data': [item]}, limit: 1);
      }
    } catch (_) {}
    return const [];
  }

  // ---------------------------------------------------------------------------
  // 2. APPLE MUSIC / ITUNES SEARCH API (`https://itunes.apple.com/search`)
  // ---------------------------------------------------------------------------

  Future<List<NeodymTrack>> searchAppleMusic(
    String query, {
    int limit = 50,
    int offset = 0,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final country = (_playerPrefs?.effectiveContentCountryCode ?? 'US')
        .toUpperCase();

    try {
      final uri = Uri.parse(
        'https://itunes.apple.com/search?term=${Uri.encodeQueryComponent(cleaned)}&media=music&entity=song&limit=${limit.clamp(1, 80)}&offset=${offset.clamp(0, 500)}&country=$country',
      );
      final res = await _http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return const [];

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return parseAppleMusicJson(
        decoded,
        hideExplicit: hideExplicit,
        limit: limit,
      );
    } catch (_) {
      return const [];
    }
  }

  /// Pure static parser for official Apple Music / iTunes Search JSON (`results[]`).
  static List<NeodymTrack> parseAppleMusicJson(
    dynamic decoded, {
    bool hideExplicit = false,
    int limit = 20,
    String sourceProvider = 'apple_music',
    String idPrefix = 'am_',
  }) {
    if (decoded is! Map<String, dynamic>) return const [];
    final results = decoded['results'];
    if (results is! List) return const [];

    final tracks = <NeodymTrack>[];
    for (final item in results.whereType<Map<String, dynamic>>()) {
      final rawId = item['trackId']?.toString().trim() ?? '';
      final title = (item['trackName'] as String?)?.trim() ?? '';
      if (rawId.isEmpty || title.isEmpty) continue;

      final explicitness =
          (item['trackExplicitness'] as String?)?.toLowerCase() ?? '';
      final isExplicit = explicitness == 'explicit';
      if (hideExplicit && isExplicit) continue;

      final artist =
          (item['artistName'] as String?)?.trim() ?? 'Unknown Artist';
      final album =
          (item['collectionName'] as String?)?.trim() ?? 'Apple Music';
      final durationMs = (item['trackTimeMillis'] as num?)?.toInt() ?? 0;
      final preview = (item['previewUrl'] as String?)?.trim();

      String? artUrl = (item['artworkUrl100'] as String?)?.trim();
      if (artUrl != null && artUrl.isNotEmpty) {
        artUrl = artUrl.replaceAll('100x100bb', '600x600bb');
      }

      tracks.add(
        NeodymTrack.online(
          sourceId: '$idPrefix$rawId',
          title: title,
          artist: artist,
          album: album,
          duration: Duration(milliseconds: durationMs),
          artworkUrl: artUrl,
          previewUrl: (preview != null && preview.isNotEmpty) ? preview : null,
          isExplicit: isExplicit,
          sourceProvider: sourceProvider,
          format: 'AAC',
          techInfo: const AudioTechInfo(codec: 'AAC', bitrateKbps: 256),
        ),
      );
      if (tracks.length >= limit) break;
    }
    return tracks;
  }

  Future<List<NeodymTrack>> _lookupAppleMusicTrackFromUrl(String url) async {
    final iMatch = RegExp(r'[?&]i=(\d+)').firstMatch(url);
    if (iMatch == null) return const [];
    final trackId = iMatch.group(1)!;
    try {
      final res = await _http
          .get(Uri.parse('https://itunes.apple.com/lookup?id=$trackId'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return parseAppleMusicJson(decoded, limit: 1);
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------------------
  // 3. SPOTIFY CATALOG & PUBLIC LINK SEARCH (ZERO LOGIN REQUIRED)
  // ---------------------------------------------------------------------------

  Future<List<NeodymTrack>> searchSpotify(
    String query, {
    int limit = 50,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];

    if (OnlineMusicService.isSpotifyLink(cleaned)) {
      return onlineService.importSpotifyLink(cleaned);
    }

    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final token = _playerPrefs?.spotifyAccessToken.trim() ?? '';

    // 1. Optional direct Spotify Web API when user supplied an OAuth Bearer token
    if (token.isNotEmpty) {
      try {
        final uri = Uri.parse(
          'https://api.spotify.com/v1/search?type=track&limit=${limit.clamp(1, 50)}&q=${Uri.encodeQueryComponent(cleaned)}',
        );
        final res = await _http
            .get(
              uri,
              headers: {
                'Authorization': 'Bearer $token',
                'Accept': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final items = decoded['tracks']?['items'];
          if (items is List && items.isNotEmpty) {
            final tracks = <NeodymTrack>[];
            for (final item in items.whereType<Map<String, dynamic>>()) {
              final id = item['id']?.toString() ?? '';
              final title = (item['name'] as String?)?.trim() ?? '';
              if (id.isEmpty || title.isEmpty) continue;
              final explicit = item['explicit'] == true;
              if (hideExplicit && explicit) continue;
              final artist = (item['artists'] as List?)
                      ?.whereType<Map<String, dynamic>>()
                      .map((a) => a['name']?.toString() ?? '')
                      .where((s) => s.isNotEmpty)
                      .join(', ') ??
                  'Spotify';
              final album =
                  (item['album']?['name'] as String?)?.trim() ?? 'Spotify';
              String? coverUrl;
              final images = item['album']?['images'];
              if (images is List && images.isNotEmpty && images.first is Map) {
                coverUrl = (images.first as Map)['url']?.toString();
              }
              final durMs = (item['duration_ms'] as num?)?.toInt() ?? 0;
              final preview = (item['preview_url'] as String?)?.trim();
              tracks.add(
                NeodymTrack.online(
                  sourceId: 'sp_$id',
                  title: title,
                  artist: artist,
                  album: album,
                  duration: Duration(milliseconds: durMs),
                  artworkUrl: coverUrl,
                  previewUrl:
                      (preview != null && preview.isNotEmpty) ? preview : null,
                  isExplicit: explicit,
                  sourceProvider: 'spotify',
                  format: 'OGG',
                  techInfo: const AudioTechInfo(codec: 'OGG', bitrateKbps: 320),
                ),
              );
            }
            if (tracks.isNotEmpty) return tracks;
          }
        }
      } catch (_) {}
    }

    // 2. Zero-login studio catalog discovery (HD square album covers + full audio match)
    try {
      final country = (_playerPrefs?.effectiveContentCountryCode ?? 'US')
          .toUpperCase();
      final res = await _http
          .get(
            Uri.parse(
              'https://api.deezer.com/search?q=${Uri.encodeQueryComponent(cleaned)}&limit=${limit.clamp(1, 50)}',
            ),
          )
          .timeout(const Duration(seconds: 7));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final studio = parseDeezerJson(
          jsonDecode(utf8.decode(res.bodyBytes)),
          hideExplicit: hideExplicit,
          limit: limit,
          sourceProvider: 'spotify',
          idPrefix: 'sp_',
        );
        if (studio.isNotEmpty) return studio;
      }

      final itunesRes = await _http
          .get(
            Uri.parse(
              'https://itunes.apple.com/search?term=${Uri.encodeQueryComponent(cleaned)}&media=music&entity=song&limit=${limit.clamp(1, 50)}&country=$country',
            ),
          )
          .timeout(const Duration(seconds: 7));
      if (itunesRes.statusCode == 200 && itunesRes.bodyBytes.isNotEmpty) {
        final studio = parseAppleMusicJson(
          jsonDecode(utf8.decode(itunesRes.bodyBytes)),
          hideExplicit: hideExplicit,
          limit: limit,
          sourceProvider: 'spotify',
          idPrefix: 'sp_',
        );
        if (studio.isNotEmpty) return studio;
      }
    } catch (_) {}

    return onlineService.searchYouTubeForProvider(
      '$cleaned official audio',
      sourceProvider: 'spotify',
      albumLabel: 'Spotify Catalog',
      limit: limit,
    );
  }

  // ---------------------------------------------------------------------------
  // 4. SOUNDCLOUD PUBLIC LINK & CATALOG SEARCH (ZERO LOGIN REQUIRED)
  // ---------------------------------------------------------------------------

  Future<List<NeodymTrack>> searchSoundCloud(
    String query, {
    int limit = 50,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];

    if (isSoundCloudLink(cleaned)) {
      return importSoundCloudLink(cleaned);
    }

    // 1. Attempt SoundCloud public API v2 with auto-discovered web client_id
    final clientId = await _resolveSoundCloudClientId();
    if (clientId != null && clientId.isNotEmpty) {
      try {
        final uri = Uri.parse(
          'https://api-v2.soundcloud.com/search/tracks?q=${Uri.encodeQueryComponent(cleaned)}&limit=${limit.clamp(1, 50)}&client_id=$clientId',
        );
        final res = await _http
            .get(
              uri,
              headers: const {
                'Accept': 'application/json',
                'User-Agent':
                    'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36',
              },
            )
            .timeout(const Duration(seconds: 7));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final parsed = parseSoundCloudV2Json(decoded, limit: limit);
          if (parsed.isNotEmpty) return parsed;
        }
      } catch (_) {}
    }

    // 2. Resilient fallback via audio/remix catalog tagged for SoundCloud
    return onlineService.searchYouTubeForProvider(
      '$cleaned audio',
      sourceProvider: 'soundcloud',
      albumLabel: 'SoundCloud',
      limit: limit,
    );
  }

  /// Parses SoundCloud v2 `collection[]` JSON objects into [NeodymTrack]s.
  static List<NeodymTrack> parseSoundCloudV2Json(
    dynamic decoded, {
    int limit = 20,
  }) {
    if (decoded is! Map<String, dynamic>) return const [];
    final collection = decoded['collection'];
    if (collection is! List) return const [];

    final tracks = <NeodymTrack>[];
    for (final item in collection.whereType<Map<String, dynamic>>()) {
      final rawId = item['id']?.toString().trim() ?? '';
      final title = (item['title'] as String?)?.trim() ?? '';
      if (rawId.isEmpty || title.isEmpty) continue;

      final user = item['user'];
      final artist = (user is Map<String, dynamic>)
          ? ((user['username'] as String?)?.trim() ?? 'SoundCloud Artist')
          : 'SoundCloud Artist';
      final durationMs =
          (item['full_duration'] as num?)?.toInt() ??
          (item['duration'] as num?)?.toInt() ??
          0;
      String? artUrl = (item['artwork_url'] as String?)?.trim();
      if ((artUrl == null || artUrl.isEmpty) && user is Map<String, dynamic>) {
        artUrl = (user['avatar_url'] as String?)?.trim();
      }
      if (artUrl != null && artUrl.isNotEmpty) {
        artUrl = artUrl.replaceAll('-large.', '-t500x500.');
      }

      String? progressiveApiUrl;
      final transcodings = item['media']?['transcodings'];
      if (transcodings is List) {
        for (final t in transcodings.whereType<Map<String, dynamic>>()) {
          final proto = t['format']?['protocol']?.toString() ?? '';
          if (proto == 'progressive') {
            progressiveApiUrl = t['url']?.toString();
            break;
          }
        }
      }

      tracks.add(
        NeodymTrack.online(
          sourceId: 'sc_$rawId',
          title: title,
          artist: artist,
          album: 'SoundCloud',
          duration: Duration(milliseconds: durationMs),
          artworkUrl: artUrl,
          previewUrl: progressiveApiUrl,
          sourceProvider: 'soundcloud',
          format: 'MP3',
          techInfo: const AudioTechInfo(codec: 'MP3', bitrateKbps: 256),
        ),
      );
      if (tracks.length >= limit) break;
    }
    return tracks;
  }

  /// Imports a public SoundCloud track or set URL without requiring login.
  Future<List<NeodymTrack>> importSoundCloudLink(String rawInput) async {
    final urlMatch = RegExp(
      r'https?://(?:on\.)?soundcloud\.com/\S+',
    ).firstMatch(rawInput.trim());
    final cleanUrl = urlMatch?.group(0) ?? rawInput.trim();
    if (cleanUrl.isEmpty) return const [];

    String? title;
    String? artist;
    String? thumbnailUrl;

    try {
      final oembed = Uri.parse(
        'https://soundcloud.com/oembed?format=json&url=${Uri.encodeComponent(cleanUrl)}',
      );
      final res = await _http.get(oembed).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final map = jsonDecode(utf8.decode(res.bodyBytes));
        if (map is Map<String, dynamic>) {
          final rawTitle = (map['title'] as String?)?.trim() ?? '';
          artist = (map['author_name'] as String?)?.trim();
          thumbnailUrl = (map['thumbnail_url'] as String?)?.trim();
          if (rawTitle.contains(' by ')) {
            final idx = rawTitle.lastIndexOf(' by ');
            title = rawTitle.substring(0, idx).trim();
            artist ??= rawTitle.substring(idx + 4).trim();
          } else {
            title = rawTitle;
          }
        }
      }
    } catch (_) {}

    if (title == null || title.isEmpty) return const [];
    final query = (artist != null && artist.isNotEmpty)
        ? '$title $artist'
        : title;
    final matched = await onlineService.searchYouTubeForProvider(
      query,
      sourceProvider: 'soundcloud',
      albumLabel: 'SoundCloud',
      overrideArtworkUrl: thumbnailUrl,
      limit: 1,
    );
    if (matched.isNotEmpty) {
      final hit = matched.first;
      return [
        hit.copyWith(
          artworkUrl: thumbnailUrl ?? hit.artworkUrl,
          sourceProvider: 'soundcloud',
        ),
      ];
    }

    return [
      NeodymTrack.online(
        sourceId: 'sc_${cleanUrl.hashCode.abs()}',
        title: title,
        artist: (artist != null && artist.isNotEmpty)
            ? artist
            : 'SoundCloud Artist',
        album: 'SoundCloud',
        duration: Duration.zero,
        artworkUrl: thumbnailUrl,
        sourceProvider: 'soundcloud',
        format: 'MP3',
      ),
    ];
  }

  Future<String?> _resolveSoundCloudClientId() async {
    if (_cachedSoundCloudClientId != null) return _cachedSoundCloudClientId;
    if (_probedSoundCloudClientId) return null;
    _probedSoundCloudClientId = true;

    try {
      final home = await _http
          .get(
            Uri.parse('https://soundcloud.com'),
            headers: const {'User-Agent': 'Mozilla/5.0'},
          )
          .timeout(const Duration(seconds: 4));
      if (home.statusCode != 200) return null;
      final scripts = RegExp(
        r'https://a-v2\.sndcdn\.com/assets/[^"]+\.js',
      ).allMatches(home.body).map((m) => m.group(0)!).toList();
      for (final scriptUrl in scripts.reversed.take(3)) {
        final jsRes = await _http
            .get(Uri.parse(scriptUrl))
            .timeout(const Duration(seconds: 4));
        if (jsRes.statusCode != 200) continue;
        final idMatch = RegExp(
          r'client_id\s*:\s*"([a-zA-Z0-9]{32})"',
        ).firstMatch(jsRes.body);
        if (idMatch != null) {
          _cachedSoundCloudClientId = idMatch.group(1);
          return _cachedSoundCloudClientId;
        }
      }
    } catch (_) {}
    return null;
  }
}
