import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/online_catalog_models.dart';
import 'package:neodym/services/online_audio_resolver.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

export 'package:neodym/models/online_catalog_models.dart';
export 'package:neodym/services/online_audio_resolver.dart'
    show
        OnlineAudioResolver,
        ResolvedAudioStream,
        UnifiedAudioResolver,
        kStandardBrowserAudioHeaders;

/// Legacy alias retained for compatibility; points to standard browser audio headers.
const Map<String, String> kAndroidYouTubeStreamHeaders =
    kStandardBrowserAudioHeaders;

/// Visual presentation style for rich YouTube Music-style Home discovery shelves.
enum HomeShelfKind {
  squareCards,
  fourRowList,
  collagePlaylists,
  similarArtist,
  newReleases,
  similarTrack,
}

/// Curated or personalized Home discovery shelf (e.g. `New releases`,
/// `SERUPA DENGAN <Artist>`, `SERUPA DENGAN <Song>`, `Today's International hits`,
/// `Trending community playlists`, `All Time Hits`, `Covers and remixes`).
class HomeDiscoveryShelf {
  const HomeDiscoveryShelf({
    required this.id,
    required this.title,
    this.eyebrow,
    this.avatarUrl,
    this.artistBrowseId,
    required this.kind,
    required this.tracks,
    this.catalogItems = const [],
  });

  final String id;
  final String title;
  final String? eyebrow;
  final String? avatarUrl;
  final String? artistBrowseId;
  final HomeShelfKind kind;
  final List<NeodymTrack> tracks;
  final List<OnlineCatalogItem> catalogItems;

  bool get hasContent => tracks.isNotEmpty || catalogItems.isNotEmpty;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'eyebrow': eyebrow,
    'avatarUrl': avatarUrl,
    'artistBrowseId': artistBrowseId,
    'kind': kind.name,
    'tracks': tracks.map((t) => t.toCacheMap()).toList(),
    if (catalogItems.isNotEmpty)
      'catalogItems': catalogItems.map((c) => c.toJson()).toList(),
  };

  factory HomeDiscoveryShelf.fromJson(Map<String, dynamic> map) {
    final kindName = (map['kind'] as String?) ?? '';
    final kind = HomeShelfKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => HomeShelfKind.squareCards,
    );
    final rawTracks = map['tracks'];
    final tracks = rawTracks is List
        ? rawTracks
              .whereType<Map<String, dynamic>>()
              .map(NeodymTrack.fromCacheMap)
              .where((t) => (t.sourceId?.isNotEmpty ?? false))
              .toList(growable: false)
        : const <NeodymTrack>[];
    final rawCatalog = map['catalogItems'];
    final catalogItems = rawCatalog is List
        ? rawCatalog
              .whereType<Map<String, dynamic>>()
              .map(OnlineCatalogItem.fromJson)
              .where((c) => c.id.isNotEmpty && c.title.isNotEmpty)
              .toList(growable: false)
        : const <OnlineCatalogItem>[];
    return HomeDiscoveryShelf(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      eyebrow: map['eyebrow'] as String?,
      avatarUrl: map['avatarUrl'] as String?,
      artistBrowseId: map['artistBrowseId'] as String?,
      kind: kind,
      tracks: tracks,
      catalogItems: catalogItems,
    );
  }
}

/// Regional YouTube Music Home discovery bundle containing Quick Picks
/// and Trending & New Releases tailored to the user's locale (`hl` & `gl`).
class RegionalHomeShelves {
  const RegionalHomeShelves({
    required this.quickPicks,
    required this.trendingAndNewReleases,
  });

  final List<NeodymTrack> quickPicks;
  final List<NeodymTrack> trendingAndNewReleases;
}

/// Imported playlist or album bundle built from Spotify or Apple Music public links.
class ImportedPlaylistBundle {
  const ImportedPlaylistBundle({
    required this.name,
    required this.provider,
    this.artworkUrl,
    required this.tracks,
  });

  final String name;
  final String provider;
  final String? artworkUrl;
  final List<NeodymTrack> tracks;
}

/// No-login online music search, regional discovery, public Spotify & Apple Music
/// playlist/album importer, and YouTube Music audio stream resolver.
class OnlineMusicService {
  OnlineMusicService({
    YoutubeExplode? youtubeExplode,
    http.Client? httpClient,
    PlayerPreferencesService? playerPrefs,
    OnlineAudioResolver? audioResolver,
  }) : _yt = youtubeExplode ?? YoutubeExplode(),
       _http = httpClient ?? http.Client(),
       audioResolver = audioResolver ?? OnlineAudioResolver() {
    _playerPrefs = playerPrefs;
  }

  final YoutubeExplode _yt;
  final http.Client _http;
  final OnlineAudioResolver audioResolver;
  PlayerPreferencesService? _playerPrefs;

  http.Client get httpClient => _http;

  final Map<String, List<NeodymTrack>> _moodCache = {};
  final Map<String, String> _artistBrowseIdCache = {};
  final Map<String, (OnlineArtistProfile, int)> _artistProfileCache = {};
  final Map<String, (OnlineCollectionDetail, int)> _collectionCache = {};

  /// Upgrades Google/YouTube `lh3.googleusercontent.com` or `yt3.googleusercontent.com`
  /// thumbnails to crisp square HD artwork (e.g. `=w720-h720-l90-rj`).
  static String? upgradeGoogleImageUrl(
    String? url, {
    int width = 720,
    int height = 720,
  }) {
    final raw = url?.trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.contains('googleusercontent.com') || raw.contains('ggpht.com')) {
      final replaced = raw.replaceFirst(
        RegExp(r'=w\d+-h\d+[^/?]*$'),
        '=w$width-h$height-l90-rj',
      );
      if (replaced != raw) return replaced;
      final replacedS = raw.replaceFirst(
        RegExp(r'=s\d+[^/?]*$'),
        '=w$width-h$height-l90-rj',
      );
      return replacedS;
    }
    return raw;
  }

  void attachPlayerPreferences(PlayerPreferencesService prefs) {
    _playerPrefs = prefs;
  }

  /// True if [id] is a standard 11-character YouTube video identifier.
  static bool isYouTubeVideoId(String? id) =>
      OnlineAudioResolver.isYouTubeVideoId(id);

  /// Checks whether [input] is a public Spotify track, album, or playlist URL/URI.
  static bool isSpotifyLink(String input) {
    final trimmed = input.trim().toLowerCase();
    return trimmed.contains('open.spotify.com/') ||
        trimmed.startsWith('spotify:track:') ||
        trimmed.startsWith('spotify:playlist:') ||
        trimmed.startsWith('spotify:album:');
  }

  /// Checks whether [input] is a public Apple Music song, playlist, or album URL.
  static bool isAppleMusicLink(String input) {
    final trimmed = input.trim().toLowerCase();
    return trimmed.contains('music.apple.com/') &&
        (trimmed.contains('/playlist/') ||
            trimmed.contains('/album/') ||
            trimmed.contains('/song/'));
  }

  /// True for either a Spotify or Apple Music share link.
  static bool isExternalPlaylistLink(String input) =>
      isSpotifyLink(input) || isAppleMusicLink(input);

  /// Searches YouTube Music tagged for a specific [sourceProvider].
  Future<List<NeodymTrack>> searchYouTubeForProvider(
    String query, {
    required String sourceProvider,
    String? albumLabel,
    String? overrideArtworkUrl,
    int limit = 50,
  }) {
    return _searchYouTubeMusic(
      query,
      limit: limit,
      sourceProvider: sourceProvider,
      overrideAlbum: albumLabel,
      overrideArtworkUrl: overrideArtworkUrl,
    );
  }

  /// Searches YouTube Music (no login) or automatically imports a pasted
  /// public Spotify / Apple Music link and matches best YouTube streams.
  Future<List<NeodymTrack>> searchOnline(
    String query, {
    int limit = 50,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];

    if (isSpotifyLink(cleaned)) {
      return importSpotifyLink(cleaned);
    }
    if (isAppleMusicLink(cleaned)) {
      final bundle = await importExternalPlaylistOrAlbum(cleaned);
      return bundle?.tracks ?? const [];
    }

    return _searchYouTubeMusic(cleaned, limit: limit);
  }

  /// Fetches dynamic mood-based recommendations tailored to the user's OS/selected
  /// content region (`effectiveContentCountryCode`).
  Future<List<NeodymTrack>> fetchMoodRecommendations(
    NeodymMood mood, {
    bool forceRefresh = false,
  }) async {
    final regionHint = _playerPrefs?.regionalDiscoveryHint ?? '';
    final cacheKey = '${mood.key}|$regionHint';
    if (!forceRefresh && _moodCache.containsKey(cacheKey)) {
      return _moodCache[cacheKey]!;
    }

    final baseQuery = mood == NeodymMood.all
        ? 'top popular hits music audio'
        : mood.searchQuery;
    final query = regionHint.isNotEmpty ? '$baseQuery $regionHint' : baseQuery;
    final results = await _searchYouTubeMusic(query, limit: 16);
    if (results.isNotEmpty) {
      _moodCache[cacheKey] = results;
    }
    return results;
  }

  /// Fetches YouTube Music's live regional Home (`FEmusic_home`) & Explore
  /// (`FEmusic_explore`) shelves tailored to language [hl] and country [gl]
  /// with automatic search fallback so Home always renders rich music cards.
  Future<RegionalHomeShelves> fetchRegionalHomeShelves({
    required String hl,
    required String gl,
  }) async {
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final hideVideos = _playerPrefs?.hideMusicVideos ?? false;
    final hideShorts = _playerPrefs?.hideYouTubeShorts ?? true;

    final browseResults = await Future.wait<List<NeodymTrack>>([
      _fetchInnertubeBrowseTracks(
        browseId: 'FEmusic_home',
        hl: hl,
        gl: gl,
        limit: 20,
        hideExplicit: hideExplicit,
        hideVideos: hideVideos,
        hideShorts: hideShorts,
      ),
      _fetchInnertubeBrowseTracks(
        browseId: 'FEmusic_explore',
        hl: hl,
        gl: gl,
        limit: 18,
        hideExplicit: hideExplicit,
        hideVideos: hideVideos,
        hideShorts: hideShorts,
      ),
    ]);

    var quickPicks = browseResults[0];
    var trending = browseResults[1];

    // Deduplicate overlap so Trending & New Releases feels distinct from Quick Picks
    if (quickPicks.isNotEmpty && trending.isNotEmpty) {
      final quickIds = quickPicks.map((t) => t.sourceId).toSet();
      final filteredTrending = trending
          .where((t) => !quickIds.contains(t.sourceId))
          .toList(growable: false);
      if (filteredTrending.length >= 6) {
        trending = filteredTrending;
      }
    }

    // Resilient fallback if Innertube browse returns sparse results
    if (quickPicks.isEmpty) {
      quickPicks = await _searchYouTubeMusic(
        'top hits popular songs $gl audio',
        limit: 16,
      );
    }
    if (trending.isEmpty) {
      trending = await _searchYouTubeMusic(
        'trending new release music $gl audio',
        limit: 12,
      );
    }

    return RegionalHomeShelves(
      quickPicks: quickPicks,
      trendingAndNewReleases: trending,
    );
  }

  /// Fetches rich YouTube Music / Metrolist-style extended Home shelves in
  /// parallel (New Releases, Cozy Mixes, Community Collage Playlists, Personalized
  /// `SERUPA DENGAN / SIMILAR TO <Artist>` & `<Song>` shelves, `Today's
  /// International hits`, Regional Spotlight, `All Time Hits`, and `Covers and
  /// remixes`) without blocking Quick Picks.
  Future<List<HomeDiscoveryShelf>> fetchExtendedHomeShelves({
    required String hl,
    required String gl,
    List<NeodymTrack> seedArtists = const [],
    List<SubscribedArtistRecord> subscribedArtists = const [],
  }) async {
    final isId = hl.toLowerCase().startsWith('id') || gl.toUpperCase() == 'ID';
    final dataSaver = _playerPrefs?.effectiveDataSaver ?? false;
    final maxArtistSeeds = dataSaver ? 2 : 3;
    final shelfLimit = dataSaver ? 8 : 10;

    // Pick distinct artist seeds (Subscribed Artists prioritized first!)
    final chosenSeeds = <(String, String?, String?)>[];
    final seenArtists = <String>{};
    for (final sub in subscribedArtists) {
      final name = sub.name.trim();
      final key = name.toLowerCase();
      if (name.length < 2) continue;
      if (seenArtists.add(key)) {
        chosenSeeds.add((
          name,
          sub.avatarUrl,
          sub.browseId.startsWith('UC') ? sub.browseId : null,
        ));
        if (chosenSeeds.length >= maxArtistSeeds) break;
      }
    }
    for (final t in seedArtists) {
      if (chosenSeeds.length >= maxArtistSeeds) break;
      final raw = t.artist.trim();
      if (raw.isEmpty) continue;
      final primaryArtist = raw
          .split(RegExp(r'\s*(?:,|&|feat\.?|ft\.?|dan|x)\s*', caseSensitive: false))
          .first
          .trim();
      final key = primaryArtist.toLowerCase();
      if (primaryArtist.length < 2 ||
          key == 'youtube music' ||
          key == 'unknown artist' ||
          key == 'neodym online') {
        continue;
      }
      if (seenArtists.add(key)) {
        chosenSeeds.add((primaryArtist, t.artworkUrl, null));
      }
    }
    if (chosenSeeds.isEmpty) {
      final defaults = isId
          ? const ['Dua Lipa', 'The Weeknd', 'Bruno Mars']
          : const ['Dua Lipa', 'The Weeknd', 'Post Malone'];
      for (final name in defaults.take(maxArtistSeeds)) {
        chosenSeeds.add((name, null, null));
      }
    }

    // Pick up to 1-2 distinct seed tracks (skipped in Data Saver mode to save quota)
    final seedTracks = <NeodymTrack>[];
    if (!dataSaver) {
      final seenSeedIds = <String>{};
      for (final t in seedArtists) {
        if (isYouTubeVideoId(t.sourceId) && seenSeedIds.add(t.sourceId!)) {
          seedTracks.add(t);
          if (seedTracks.isNotEmpty) break;
        }
      }
    }

    Future<List<NeodymTrack>> safeSearch(String q, int limit) =>
        _searchYouTubeMusic(q, limit: limit).catchError((_) => const <NeodymTrack>[]);

    final newReleasesFuture = _fetchNewReleasesCatalog(hl: hl, gl: gl)
        .catchError((_) => const <OnlineCatalogItem>[]);
    final communityCatalogFuture = _fetchCommunityPlaylistsCatalog(hl: hl, gl: gl)
        .catchError((_) => const <OnlineCatalogItem>[]);
    final intlHitsFuture = safeSearch(
      'todays international hits global viral pop top 50 audio',
      shelfLimit,
    );
    final songMixesFuture = dataSaver
        ? Future.value(const <NeodymTrack>[])
        : safeSearch(
            isId
                ? 'song mixes viral pop rnb indie hits audio'
                : 'song mixes personalized pop rnb top hits audio',
            12,
          );
    final hipHopHitsFuture = dataSaver
        ? Future.value(const <NeodymTrack>[])
        : safeSearch(
            isId
                ? 'rap indo hip hop hits viral terbaru audio'
                : 'hip hop hits rap energy viral tracks audio',
            10,
          );
    final seedTrackMixFutures = [
      for (final st in seedTracks)
        fetchWatchAutoMixTracks(st.sourceId!, limit: 10)
            .catchError((_) => const <NeodymTrack>[]),
    ];

    final artistSeedMetaFutures = [
      for (final seed in chosenSeeds)
        (seed.$3 != null || dataSaver)
            ? Future.value((seed.$3, seed.$2))
            : _resolveArtistMetaQuick(seed.$1, fallbackAvatar: seed.$2),
    ];

    final futures = <Future<List<NeodymTrack>>>[
      safeSearch(
        isId
            ? 'chill indie indonesia mellow pop hits audio'
            : 'chill indie mellow pop acoustic hits audio',
        shelfLimit,
      ),
      dataSaver
          ? Future.value(const <NeodymTrack>[])
          : safeSearch(
              isId
                  ? 'best mix lagu indo galau inggris hits audio'
                  : 'trending community playlist top hits mix audio',
              12,
            ),
      safeSearch(
        isId
            ? 'dangdut koplo pop jawa hits terbaru audio'
            : 'todays top viral pop hits $gl audio',
        shelfLimit,
      ),
      dataSaver
          ? Future.value(const <NeodymTrack>[])
          : safeSearch('all time greatest pop rock classic hits audio', 10),
      dataSaver
          ? Future.value(const <NeodymTrack>[])
          : safeSearch('slowed reverb cover remix viral hits audio', 12),
      for (final seed in chosenSeeds)
        safeSearch('${seed.$1} songs mix similar artists audio', shelfLimit),
    ];

    final results = await Future.wait<List<NeodymTrack>>(futures);
    final newReleasesItems = await newReleasesFuture;
    final communityCatalog = await communityCatalogFuture;
    final intlHits = await intlHitsFuture;
    final songMixes = await songMixesFuture;
    final hipHopHits = await hipHopHitsFuture;
    final seedTrackMixes = await Future.wait<List<NeodymTrack>>(
      seedTrackMixFutures,
    );
    final resolvedSeedMeta = await Future.wait<(String?, String?)>(
      artistSeedMetaFutures,
    );

    final shelves = <HomeDiscoveryShelf>[];

    if (newReleasesItems.isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'new_releases',
          title: 'New releases',
          kind: HomeShelfKind.newReleases,
          tracks: newReleasesItems
              .map((c) => c.toTrack())
              .whereType<NeodymTrack>()
              .toList(growable: false),
          catalogItems: newReleasesItems,
        ),
      );
    }

    if (results[4].isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'covers_remixes',
          title: 'Covers and remixes',
          kind: HomeShelfKind.fourRowList,
          tracks: results[4],
        ),
      );
    }

    if (chosenSeeds.isNotEmpty && results[5].isNotEmpty) {
      final seed0 = chosenSeeds[0];
      final meta0 = resolvedSeedMeta[0];
      shelves.add(
        HomeDiscoveryShelf(
          id: 'similar_${seed0.$1.toLowerCase().replaceAll(' ', '_')}',
          eyebrow: isId ? 'SERUPA DENGAN' : 'SIMILAR TO',
          title: seed0.$1,
          avatarUrl: meta0.$2 ?? seed0.$2 ?? results[5].first.artworkUrl,
          artistBrowseId: meta0.$1 ?? seed0.$3,
          kind: HomeShelfKind.similarArtist,
          tracks: results[5],
        ),
      );
    }

    if (songMixes.isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'song_mixes',
          title: 'Song mixes',
          kind: HomeShelfKind.fourRowList,
          tracks: songMixes,
        ),
      );
    }

    if (results[0].isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'vibe_cozy',
          eyebrow: isId ? 'TEMAN SANTAI PILIHANMU' : 'YOUR COZY COMPANION',
          title: 'Rain + Feels',
          kind: HomeShelfKind.squareCards,
          tracks: results[0],
        ),
      );
    }

    if (seedTracks.isNotEmpty && seedTrackMixes[0].isNotEmpty) {
      final st = seedTracks[0];
      shelves.add(
        HomeDiscoveryShelf(
          id: 'similar_track_${st.sourceId}',
          eyebrow: isId ? 'SERUPA DENGAN' : 'SIMILAR TO',
          title: st.title,
          avatarUrl: st.artworkUrl,
          kind: HomeShelfKind.similarTrack,
          tracks: seedTrackMixes[0],
        ),
      );
    }

    if (intlHits.isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'international_hits',
          eyebrow: 'THE BEST GLOBAL TUNES RIGHT NOW',
          title: "Today's International hits",
          kind: HomeShelfKind.squareCards,
          tracks: intlHits,
        ),
      );
    }

    for (var i = 1; i < chosenSeeds.length; i++) {
      final list = results[5 + i];
      if (list.isEmpty) continue;
      final seed = chosenSeeds[i];
      final meta = resolvedSeedMeta[i];
      shelves.add(
        HomeDiscoveryShelf(
          id: 'similar_${seed.$1.toLowerCase().replaceAll(' ', '_')}',
          eyebrow: isId ? 'SERUPA DENGAN' : 'SIMILAR TO',
          title: seed.$1,
          avatarUrl: meta.$2 ?? seed.$2 ?? list.first.artworkUrl,
          artistBrowseId: meta.$1 ?? seed.$3,
          kind: HomeShelfKind.similarArtist,
          tracks: list,
        ),
      );
      if (i == 1 && seedTracks.length > 1 && seedTrackMixes[1].isNotEmpty) {
        final st2 = seedTracks[1];
        shelves.add(
          HomeDiscoveryShelf(
            id: 'similar_track_${st2.sourceId}',
            eyebrow: isId ? 'SERUPA DENGAN' : 'SIMILAR TO',
            title: st2.title,
            avatarUrl: st2.artworkUrl,
            kind: HomeShelfKind.similarTrack,
            tracks: seedTrackMixes[1],
          ),
        );
      }
      if (i == 2 && hipHopHits.isNotEmpty) {
        shelves.add(
          HomeDiscoveryShelf(
            id: 'hip_hop_hits',
            eyebrow: 'TUNE IN FOR THE FINEST RAPS',
            title: 'Hip Hop Hits',
            kind: HomeShelfKind.squareCards,
            tracks: hipHopHits,
          ),
        );
      }
    }

    if (results[1].isNotEmpty || communityCatalog.isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'community_playlists',
          title: 'Trending community playlists',
          kind: HomeShelfKind.collagePlaylists,
          tracks: results[1],
          catalogItems: communityCatalog,
        ),
      );
    }

    if (results[2].isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'regional_spotlight',
          title: isId ? "Today's Dangdut" : "Today's Top Hits",
          kind: HomeShelfKind.squareCards,
          tracks: results[2],
        ),
      );
    }

    if (results[3].isNotEmpty) {
      shelves.add(
        HomeDiscoveryShelf(
          id: 'all_time_hits',
          eyebrow: 'CERTIFIED CLASSICS',
          title: 'All Time Hits',
          kind: HomeShelfKind.squareCards,
          tracks: results[3],
        ),
      );
    }

    return shelves;
  }

  Future<List<NeodymTrack>> _fetchInnertubeBrowseTracks({
    required String browseId,
    required String hl,
    required String gl,
    required int limit,
    required bool hideExplicit,
    required bool hideVideos,
    required bool hideShorts,
  }) async {
    try {
      final response = await _http
          .post(
            Uri.parse(
              'https://music.youtube.com/youtubei/v1/browse?prettyPrint=false',
            ),
            headers: const {
              'Content-Type': 'application/json',
              'Accept-Encoding': 'gzip',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
            },
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': '1.20250101.01.00',
                  'hl': hl,
                  'gl': gl,
                },
              },
              'browseId': browseId,
            }),
          )
          .timeout(const Duration(seconds: 9));

      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return const [];
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final tracks = <NeodymTrack>[];
      final seenIds = <String>{};

      void walk(dynamic node) {
        if (tracks.length >= limit) return;
        if (node is Map<String, dynamic>) {
          final listRenderer = node['musicResponsiveListItemRenderer'];
          if (listRenderer is Map<String, dynamic>) {
            final track = _parseInnertubeMusicItem(
              listRenderer,
              sourceProvider: 'youtube',
              overrideAlbum: browseId == 'FEmusic_explore'
                  ? 'Trending Charts'
                  : 'Quick Picks',
              hideExplicit: hideExplicit,
              hideVideos: hideVideos,
              hideShorts: hideShorts,
            );
            if (track != null &&
                track.sourceId != null &&
                seenIds.add(track.sourceId!)) {
              tracks.add(track);
              if (tracks.length >= limit) return;
            }
          }

          final twoRow = node['musicTwoRowItemRenderer'];
          if (twoRow is Map<String, dynamic>) {
            final track = _parseInnertubeTwoRowItem(
              twoRow,
              overrideAlbum: browseId == 'FEmusic_explore'
                  ? 'New Releases'
                  : 'Featured',
              hideExplicit: hideExplicit,
              hideVideos: hideVideos,
            );
            if (track != null &&
                track.sourceId != null &&
                seenIds.add(track.sourceId!)) {
              tracks.add(track);
              if (tracks.length >= limit) return;
            }
          }

          for (final value in node.values) {
            walk(value);
            if (tracks.length >= limit) return;
          }
        } else if (node is List) {
          for (final item in node) {
            walk(item);
            if (tracks.length >= limit) return;
          }
        }
      }

      walk(decoded);
      return tracks;
    } catch (_) {
      return const [];
    }
  }

  NeodymTrack? _parseInnertubeTwoRowItem(
    Map<String, dynamic> renderer, {
    required String overrideAlbum,
    required bool hideExplicit,
    required bool hideVideos,
  }) {
    String? videoId =
        renderer['navigationEndpoint']?['watchEndpoint']?['videoId'] as String?;
    videoId ??=
        renderer['thumbnailOverlay']?['musicItemThumbnailOverlayRenderer']
            ?['content']?['musicPlayButtonRenderer']?['playNavigationEndpoint']
            ?['watchEndpoint']?['videoId'] as String?;
    if (videoId == null || videoId.length != 11) return null;

    String joinRuns(dynamic container) {
      final runs = container is Map<String, dynamic> ? container['runs'] : null;
      if (runs is! List) return '';
      return runs
          .whereType<Map<String, dynamic>>()
          .map((r) => r['text']?.toString() ?? '')
          .join()
          .trim();
    }

    final rawTitle = joinRuns(renderer['title']);
    if (rawTitle.isEmpty) return null;

    final isExplicit =
        _hasExplicitBadge(renderer['subtitleBadges']) ||
        _hasExplicitBadge(renderer['badges']) ||
        rawTitle.toLowerCase().contains('(explicit)') ||
        rawTitle.toLowerCase().contains('[explicit]');
    final lower = rawTitle.toLowerCase();
    if (hideExplicit && isExplicit) {
      return null;
    }
    if (hideVideos &&
        (lower.contains('official video') ||
            lower.contains('official music video'))) {
      return null;
    }

    final rawSub = joinRuns(renderer['subtitle']);
    final parts = rawSub
        .split('•')
        .map((s) => s.trim())
        .where(
          (s) =>
              s.isNotEmpty &&
              s.toLowerCase() != 'song' &&
              s.toLowerCase() != 'video' &&
              s.toLowerCase() != 'single' &&
              s.toLowerCase() != 'album' &&
              !s.toLowerCase().contains('views') &&
              !s.toLowerCase().contains('ditonton'),
        )
        .toList();
    final artist = parts.isNotEmpty ? parts.first : 'YouTube Music';

    String? thumbUrl;
    final thumbs = renderer['thumbnailRenderer']?['musicThumbnailRenderer']
        ?['thumbnail']?['thumbnails'];
    if (thumbs is List && thumbs.isNotEmpty) {
      final last = thumbs.last;
      if (last is Map<String, dynamic>) {
        thumbUrl = upgradeGoogleImageUrl(last['url'] as String?, width: 544, height: 544);
      }
    }

    return NeodymTrack.online(
      sourceId: videoId,
      title: rawTitle,
      artist: artist,
      album: overrideAlbum,
      duration: Duration.zero,
      artworkUrl: thumbUrl ?? 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      isExplicit: isExplicit,
      sourceProvider: 'youtube',
      format: 'AAC',
    );
  }

  Future<List<NeodymTrack>> _searchYouTubeMusic(
    String query, {
    int limit = 50,
    String sourceProvider = 'youtube',
    String? overrideAlbum,
    String? overrideArtworkUrl,
    bool applyUserFilters = true,
  }) async {
    final hideExplicit =
        applyUserFilters && (_playerPrefs?.hideExplicitContent ?? false);
    final hideVideos =
        applyUserFilters && (_playerPrefs?.hideMusicVideos ?? false);
    final hideShorts =
        applyUserFilters && (_playerPrefs?.hideYouTubeShorts ?? true);

    final tracks = <NeodymTrack>[];
    final seenIds = <String>{};

    void appendExplodeVideos(Iterable<Video> videos) {
      for (final video in videos) {
        if (tracks.length >= limit) break;
        if (video.isLive) continue;
        final duration = video.duration ?? Duration.zero;
        if (duration.inSeconds < 15) continue;

        final rawTitle = video.title.trim();
        final lower = rawTitle.toLowerCase();

        if (hideShorts &&
            (duration.inSeconds < 62 || lower.contains('#shorts'))) {
          continue;
        }
        if (hideExplicit &&
            (lower.contains('(explicit)') ||
                lower.contains('[explicit]') ||
                lower.contains('explicit version'))) {
          continue;
        }
        if (hideVideos &&
            (lower.contains('official video') ||
                lower.contains('official music video') ||
                lower.contains('music video'))) {
          continue;
        }

        final vid = video.id.value;
        if (!seenIds.add(vid)) continue;

        final cleanArtist = video.author
            .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
            .trim();

        tracks.add(
          NeodymTrack.online(
            sourceId: vid,
            title: rawTitle,
            artist: cleanArtist.isEmpty ? 'YouTube Music' : cleanArtist,
            album: overrideAlbum ?? 'YouTube Music',
            duration: duration,
            artworkUrl: overrideArtworkUrl ?? video.thumbnails.highResUrl,
            sourceProvider: sourceProvider,
            format: 'AAC',
          ),
        );
      }
    }

    // 1. Primary: Official YouTube Music Innertube Songs + youtube_explode_dart
    //    executed in parallel so searches return 35-50+ relevant songs without
    //    artificial 12/16-item caps.
    final ytmSongsFuture = _searchViaInnertubeWebRemix(
      query,
      limit: limit,
      sourceProvider: sourceProvider,
      overrideAlbum: overrideAlbum,
      overrideArtworkUrl: overrideArtworkUrl,
      hideExplicit: hideExplicit,
      hideVideos: hideVideos,
      hideShorts: hideShorts,
      params: 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D',
    ).catchError((_) => const <NeodymTrack>[]);

    try {
      final results = await _yt.search
          .search(query)
          .timeout(const Duration(seconds: 9));
      appendExplodeVideos(results);

      // Fetch page 2 when caller asks for deep results and page 1 wasn't enough
      if (limit > 22 && tracks.length < limit) {
        try {
          final page2 = await results
              .nextPage()
              .timeout(const Duration(seconds: 4));
          if (page2 != null) {
            appendExplodeVideos(page2);
          }
        } catch (_) {}
      }
    } catch (_) {
      // Fall through cleanly to Innertube WEB_REMIX results
    }

    final ytmSongs = await ytmSongsFuture;
    if (ytmSongs.isNotEmpty) {
      // Prioritize official studio YouTube Music Song matches ahead of general videos
      final merged = <NeodymTrack>[];
      final mergedIds = <String>{};
      for (final song in ytmSongs) {
        final sid = song.sourceId ?? '';
        if (sid.isNotEmpty && mergedIds.add(sid)) {
          merged.add(song);
          if (merged.length >= limit) break;
        }
      }
      for (final t in tracks) {
        final sid = t.sourceId ?? '';
        if (sid.isNotEmpty && mergedIds.add(sid)) {
          merged.add(t);
          if (merged.length >= limit) break;
        }
      }
      if (merged.isNotEmpty) return merged;
    }

    if (tracks.isNotEmpty) {
      return tracks;
    }

    // 2. Unfiltered Innertube WEB_REMIX fallback
    return _searchViaInnertubeWebRemix(
      query,
      limit: limit,
      sourceProvider: sourceProvider,
      overrideAlbum: overrideAlbum,
      overrideArtworkUrl: overrideArtworkUrl,
      hideExplicit: hideExplicit,
      hideVideos: hideVideos,
      hideShorts: hideShorts,
    );
  }

  /// Fetches YouTube Music's acoustic/genre-matched Watch Automix radio
  /// (`playlistId: RDAMVM<videoId>`) for a played track.
  Future<List<NeodymTrack>> fetchWatchAutoMixTracks(
    String videoId, {
    int limit = 24,
  }) async {
    if (!isYouTubeVideoId(videoId)) return const [];
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final hideVideos = _playerPrefs?.hideMusicVideos ?? false;
    final hideShorts = _playerPrefs?.hideYouTubeShorts ?? true;
    final hl = _playerPrefs?.effectiveContentLanguageCode ?? 'en';
    final gl = _playerPrefs?.effectiveContentCountryCode ?? 'US';

    try {
      final response = await _http
          .post(
            Uri.parse(
              'https://music.youtube.com/youtubei/v1/next?prettyPrint=false',
            ),
            headers: const {
              'Content-Type': 'application/json',
              'Accept-Encoding': 'gzip',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
            },
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': '1.20250101.01.00',
                  'hl': hl,
                  'gl': gl,
                },
              },
              'videoId': videoId,
              'playlistId': 'RDAMVM$videoId',
              'isAudioOnly': true,
              'enablePersistentPlaylistPanel': true,
            }),
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return const [];
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final tracks = <NeodymTrack>[];
      final seenIds = <String>{videoId};

      String joinRuns(dynamic node) {
        final runs = node is Map<String, dynamic> ? node['runs'] : null;
        if (runs is! List) return '';
        return runs
            .whereType<Map<String, dynamic>>()
            .map((r) => r['text']?.toString() ?? '')
            .join()
            .trim();
      }

      void walk(dynamic node) {
        if (tracks.length >= limit) return;
        if (node is Map<String, dynamic>) {
          final panel = node['playlistPanelVideoRenderer'];
          if (panel is Map<String, dynamic>) {
            final vid = panel['videoId']?.toString().trim() ?? '';
            final title = joinRuns(panel['title']);
            if (isYouTubeVideoId(vid) &&
                title.isNotEmpty &&
                seenIds.add(vid)) {
              final lower = title.toLowerCase();
              final durText = joinRuns(panel['lengthText']);
              final duration = _parseColonDuration(durText) ?? Duration.zero;
              final skip =
                  (hideShorts &&
                      ((duration.inSeconds > 0 && duration.inSeconds < 62) ||
                          lower.contains('#shorts'))) ||
                  (hideExplicit &&
                      (lower.contains('(explicit)') ||
                          lower.contains('[explicit]'))) ||
                  (hideVideos &&
                      (lower.contains('official video') ||
                          lower.contains('official music video')));
              if (!skip) {
                final byline = joinRuns(panel['shortBylineText']);
                final artist = byline
                    .split('•')
                    .first
                    .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
                    .trim();
                String? thumbUrl;
                final thumbs = panel['thumbnail']?['thumbnails'];
                if (thumbs is List && thumbs.isNotEmpty) {
                  final last = thumbs.last;
                  if (last is Map<String, dynamic>) {
                    thumbUrl = last['url'] as String?;
                  }
                }
                tracks.add(
                  NeodymTrack.online(
                    sourceId: vid,
                    title: title,
                    artist: artist.isEmpty ? 'YouTube Music' : artist,
                    album: 'AutoMix Radio',
                    duration: duration,
                    artworkUrl:
                        thumbUrl ?? 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
                    sourceProvider: 'youtube',
                    format: 'AAC',
                  ),
                );
              }
            }
          }
          for (final value in node.values) {
            walk(value);
            if (tracks.length >= limit) return;
          }
        } else if (node is List) {
          for (final item in node) {
            walk(item);
            if (tracks.length >= limit) return;
          }
        }
      }

      walk(decoded);
      return tracks;
    } catch (_) {
      return const [];
    }
  }

  Future<List<NeodymTrack>> _searchViaInnertubeWebRemix(
    String query, {
    required int limit,
    required String sourceProvider,
    String? overrideAlbum,
    String? overrideArtworkUrl,
    required bool hideExplicit,
    required bool hideVideos,
    required bool hideShorts,
    String? params,
  }) async {
    try {
      final hl = _playerPrefs?.effectiveContentLanguageCode ?? 'en';
      final gl = _playerPrefs?.effectiveContentCountryCode ?? 'US';
      final response = await _http
          .post(
            Uri.parse(
              'https://music.youtube.com/youtubei/v1/search?prettyPrint=false',
            ),
            headers: const {
              'Content-Type': 'application/json',
              'Accept-Encoding': 'gzip',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
            },
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': '1.20250101.01.00',
                  'hl': hl,
                  'gl': gl,
                },
              },
              'query': query,
              if (params != null && params.isNotEmpty) 'params': params,
            }),
          )
          .timeout(const Duration(seconds: 9));

      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return const [];
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final tracks = <NeodymTrack>[];
      final seenIds = <String>{};

      void walk(dynamic node) {
        if (tracks.length >= limit) return;
        if (node is Map<String, dynamic>) {
          final renderer = node['musicResponsiveListItemRenderer'];
          if (renderer is Map<String, dynamic>) {
            final track = _parseInnertubeMusicItem(
              renderer,
              sourceProvider: sourceProvider,
              overrideAlbum: overrideAlbum,
              overrideArtworkUrl: overrideArtworkUrl,
              hideExplicit: hideExplicit,
              hideVideos: hideVideos,
              hideShorts: hideShorts,
            );
            if (track != null &&
                track.sourceId != null &&
                seenIds.add(track.sourceId!)) {
              tracks.add(track);
              if (tracks.length >= limit) return;
            }
          }
          for (final value in node.values) {
            walk(value);
            if (tracks.length >= limit) return;
          }
        } else if (node is List) {
          for (final item in node) {
            walk(item);
            if (tracks.length >= limit) return;
          }
        }
      }

      walk(decoded);
      return tracks;
    } catch (_) {
      return const [];
    }
  }

  static bool _hasExplicitBadge(dynamic badgesNode) {
    if (badgesNode is! List) return false;
    for (final badge in badgesNode) {
      if (badge is! Map<String, dynamic>) continue;
      final inline = badge['musicInlineBadgeRenderer'];
      if (inline is Map<String, dynamic>) {
        final iconType = inline['icon']?['iconType']?.toString() ?? '';
        if (iconType == 'MUSIC_EXPLICIT_BADGE') return true;
        final label =
            inline['accessibilityData']?['accessibilityData']?['label']
                ?.toString()
                .toLowerCase() ??
            '';
        if (label.contains('explicit') || label.contains('eksplisit')) {
          return true;
        }
      }
    }
    return false;
  }

  NeodymTrack? _parseInnertubeMusicItem(
    Map<String, dynamic> renderer, {
    required String sourceProvider,
    String? overrideAlbum,
    String? overrideArtworkUrl,
    String? defaultArtist,
    required bool hideExplicit,
    required bool hideVideos,
    required bool hideShorts,
  }) {
    String? videoId;
    final overlay = renderer['overlay']?['musicItemThumbnailOverlayRenderer']
        ?['content']?['musicPlayButtonRenderer']?['playNavigationEndpoint']
        ?['watchEndpoint']?['videoId'];
    if (overlay is String && overlay.length == 11) {
      videoId = overlay;
    }
    videoId ??= renderer['playlistItemData']?['videoId'] as String?;
    final flexColumns = renderer['flexColumns'];
    if (flexColumns is! List || flexColumns.isEmpty) return null;

    if (videoId == null) {
      final firstRuns =
          flexColumns[0]?['musicResponsiveListItemFlexColumnRenderer']?['text']
              ?['runs'];
      if (firstRuns is List) {
        for (final r in firstRuns.whereType<Map<String, dynamic>>()) {
          final vid =
              r['navigationEndpoint']?['watchEndpoint']?['videoId'] as String?;
          if (vid != null && vid.length == 11) {
            videoId = vid;
            break;
          }
        }
      }
    }
    if (videoId == null || videoId.length != 11) return null;

    String extractColumnText(int index) {
      if (index >= flexColumns.length) return '';
      final runs = flexColumns[index]?['musicResponsiveListItemFlexColumnRenderer']
          ?['text']?['runs'];
      if (runs is! List) return '';
      return runs
          .whereType<Map<String, dynamic>>()
          .map((r) => r['text']?.toString() ?? '')
          .join()
          .trim();
    }

    final rawTitle = extractColumnText(0);
    if (rawTitle.isEmpty) return null;

    final subtitle = extractColumnText(1);
    final subParts = subtitle
        .split('•')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    var artist = (defaultArtist != null && defaultArtist.trim().isNotEmpty)
        ? defaultArtist.trim()
        : 'YouTube Music';
    var artistResolved = false;
    var duration = Duration.zero;
    for (final part in subParts) {
      final parsedDur = _parseColonDuration(part);
      if (parsedDur != null) {
        duration = parsedDur;
      } else if (!artistResolved &&
          part.toLowerCase() != 'song' &&
          part.toLowerCase() != 'video' &&
          !part.toLowerCase().contains('views') &&
          !part.toLowerCase().contains('plays') &&
          !part.toLowerCase().contains('ditonton') &&
          !part.toLowerCase().contains('diputar')) {
        artist = part;
        artistResolved = true;
      }
    }

    // Also inspect fixedColumns (used heavily on Album & Playlist shelves for track duration)
    if (duration == Duration.zero) {
      final fixedCols = renderer['fixedColumns'];
      if (fixedCols is List) {
        for (final col in fixedCols.whereType<Map<String, dynamic>>()) {
          final runs =
              col['musicResponsiveListItemFixedColumnRenderer']?['text']?['runs'];
          if (runs is List) {
            final joined = runs
                .whereType<Map<String, dynamic>>()
                .map((r) => r['text']?.toString() ?? '')
                .join()
                .trim();
            final parsedDur = _parseColonDuration(joined);
            if (parsedDur != null) {
              duration = parsedDur;
              break;
            }
          }
        }
      }
    }

    final lower = rawTitle.toLowerCase();
    final isExplicit =
        _hasExplicitBadge(renderer['badges']) ||
        lower.contains('(explicit)') ||
        lower.contains('[explicit]');
    if (hideShorts &&
        ((duration.inSeconds > 0 && duration.inSeconds < 62) ||
            lower.contains('#shorts'))) {
      return null;
    }
    if (hideExplicit && isExplicit) {
      return null;
    }
    if (hideVideos &&
        (lower.contains('official video') ||
            lower.contains('official music video'))) {
      return null;
    }

    String? thumbUrl;
    final thumbs = renderer['thumbnail']?['musicThumbnailRenderer']
        ?['thumbnail']?['thumbnails'];
    if (thumbs is List && thumbs.isNotEmpty) {
      final last = thumbs.last;
      if (last is Map<String, dynamic>) {
        thumbUrl = upgradeGoogleImageUrl(
          last['url'] as String?,
          width: 544,
          height: 544,
        );
      }
    }

    return NeodymTrack.online(
      sourceId: videoId,
      title: rawTitle,
      artist: artist,
      album: overrideAlbum ?? 'YouTube Music',
      duration: duration,
      artworkUrl:
          overrideArtworkUrl ??
          thumbUrl ??
          'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      isExplicit: isExplicit,
      sourceProvider: sourceProvider,
      format: 'AAC',
    );
  }

  static Duration? _parseColonDuration(String raw) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(raw);
    if (match == null) return null;
    final a = int.tryParse(match.group(1)!) ?? 0;
    final b = int.tryParse(match.group(2)!) ?? 0;
    final c = match.group(3) != null ? int.tryParse(match.group(3)!) : null;
    if (c != null) {
      return Duration(hours: a, minutes: b, seconds: c);
    }
    return Duration(minutes: a, seconds: b);
  }

  /// Imports a full playlist or album bundle from a public **Spotify** or
  /// **Apple Music** link (optionally using a Spotify OAuth Bearer token for
  /// large playlists) and matches each track to ad-free YouTube Music streams.
  Future<ImportedPlaylistBundle?> importExternalPlaylistOrAlbum(
    String rawInput, {
    String? spotifyBearerToken,
    void Function(int done, int total, String currentTitle)? onProgress,
  }) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    if (isSpotifyLink(trimmed)) {
      return _importSpotifyBundle(
        trimmed,
        bearerToken:
            spotifyBearerToken ?? _playerPrefs?.spotifyAccessToken ?? '',
        onProgress: onProgress,
      );
    }

    if (isAppleMusicLink(trimmed)) {
      return _importAppleMusicBundle(trimmed, onProgress: onProgress);
    }

    return null;
  }

  /// Imports metadata from a public Spotify track, playlist, or album link
  /// without requiring Spotify login, then matches each track to YouTube Music.
  Future<List<NeodymTrack>> importSpotifyLink(String rawInput) async {
    final bundle = await _importSpotifyBundle(
      rawInput.trim(),
      bearerToken: _playerPrefs?.spotifyAccessToken ?? '',
    );
    return bundle?.tracks ?? const [];
  }

  Future<ImportedPlaylistBundle?> _importSpotifyBundle(
    String rawInput, {
    String bearerToken = '',
    void Function(int done, int total, String currentTitle)? onProgress,
  }) async {
    final normalizedUrl = _normalizeSpotifyUrl(rawInput);
    if (normalizedUrl == null) return null;

    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null) return null;

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final filtered = segments.where((s) => !s.startsWith('intl-')).toList();
    if (filtered.length < 2) return null;

    final kind = filtered[0].toLowerCase();
    final id = filtered[1];

    if (kind == 'track') {
      final list = await _importSpotifyTrack(normalizedUrl, id);
      if (list.isEmpty) return null;
      return ImportedPlaylistBundle(
        name: list.first.title,
        provider: 'spotify',
        artworkUrl: list.first.artworkUrl,
        tracks: list,
      );
    }

    if (kind == 'playlist' || kind == 'album') {
      // Optional Spotify OAuth Bearer token path for larger playlists
      if (bearerToken.trim().isNotEmpty) {
        final apiBundle = await _importSpotifyViaApi(
          kind: kind,
          id: id,
          bearerToken: bearerToken.trim(),
          onProgress: onProgress,
        );
        if (apiBundle != null && apiBundle.tracks.isNotEmpty) {
          return apiBundle;
        }
      }
      return _importSpotifyPublicCollection(
        kind: kind,
        id: id,
        onProgress: onProgress,
      );
    }

    return null;
  }

  Future<ImportedPlaylistBundle?> _importSpotifyViaApi({
    required String kind,
    required String id,
    required String bearerToken,
    void Function(int done, int total, String currentTitle)? onProgress,
  }) async {
    try {
      final endpoint = kind == 'playlist'
          ? 'https://api.spotify.com/v1/playlists/$id'
          : 'https://api.spotify.com/v1/albums/$id';
      final res = await _http
          .get(
            Uri.parse(endpoint),
            headers: {
              'Authorization': 'Bearer $bearerToken',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;

      final jsonMap = jsonDecode(utf8.decode(res.bodyBytes));
      if (jsonMap is! Map<String, dynamic>) return null;

      final collectionName =
          (jsonMap['name'] as String?)?.trim() ?? 'Spotify Playlist';
      String? coverUrl;
      final images = jsonMap['images'];
      if (images is List && images.isNotEmpty && images.first is Map) {
        coverUrl = (images.first as Map)['url']?.toString();
      }

      final rawItems = (jsonMap['tracks']?['items'] as List?) ?? const [];
      final entries = <({String title, String artist, String? art})>[];

      for (final raw in rawItems.whereType<Map<String, dynamic>>().take(40)) {
        final trackObj = (raw['track'] is Map<String, dynamic>)
            ? raw['track'] as Map<String, dynamic>
            : raw;
        final tTitle = (trackObj['name'] as String?)?.trim() ?? '';
        if (tTitle.isEmpty) continue;
        final artists = (trackObj['artists'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map((a) => a['name']?.toString() ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ');
        String? trackArt = coverUrl;
        final albImgs = trackObj['album']?['images'];
        if (albImgs is List && albImgs.isNotEmpty && albImgs.first is Map) {
          trackArt = (albImgs.first as Map)['url']?.toString() ?? coverUrl;
        }
        entries.add((title: tTitle, artist: artists ?? '', art: trackArt));
      }

      final matched = await _matchExternalEntries(
        entries: entries,
        collectionName: collectionName,
        sourceProvider: 'spotify',
        fallbackArtworkUrl: coverUrl,
        onProgress: onProgress,
      );
      if (matched.isEmpty) return null;

      return ImportedPlaylistBundle(
        name: collectionName,
        provider: 'spotify',
        artworkUrl: coverUrl,
        tracks: matched,
      );
    } catch (_) {
      return null;
    }
  }

  Future<ImportedPlaylistBundle?> _importSpotifyPublicCollection({
    required String kind,
    required String id,
    void Function(int done, int total, String currentTitle)? onProgress,
  }) async {
    try {
      final embedUri = Uri.parse('https://open.spotify.com/embed/$kind/$id');
      final res = await _http
          .get(embedUri, headers: const {'User-Agent': 'Mozilla/5.0'})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;

      final nextData = _extractNextDataJson(res.body);
      final entity = nextData?['props']?['pageProps']?['state']?['data']
          ?['entity'];
      if (entity is! Map<String, dynamic>) return null;

      final collectionName =
          (entity['name'] as String?)?.trim() ?? 'Spotify Playlist';
      final rawTrackList = entity['trackList'];
      if (rawTrackList is! List) return null;

      String? coverUrl;
      final coverArt = entity['coverArt'];
      if (coverArt is Map<String, dynamic>) {
        final sources = coverArt['sources'];
        if (sources is List && sources.isNotEmpty && sources.first is Map) {
          coverUrl = (sources.first as Map)['url']?.toString();
        }
      }

      final entries = rawTrackList
          .whereType<Map<String, dynamic>>()
          .take(35)
          .map(
            (e) => (
              title: (e['title'] as String?)?.trim() ?? '',
              artist: (e['subtitle'] as String?)?.trim() ?? '',
              art: coverUrl,
            ),
          )
          .where((e) => e.title.isNotEmpty)
          .toList();

      final matched = await _matchExternalEntries(
        entries: entries,
        collectionName: collectionName,
        sourceProvider: 'spotify',
        fallbackArtworkUrl: coverUrl,
        onProgress: onProgress,
      );
      if (matched.isEmpty) return null;

      return ImportedPlaylistBundle(
        name: collectionName,
        provider: 'spotify',
        artworkUrl: coverUrl,
        tracks: matched,
      );
    } catch (_) {
      return null;
    }
  }

  /// Parses a public Apple Music playlist or album webpage (`music.apple.com`)
  /// using Schema.org JSON-LD (`MusicPlaylist` / `MusicAlbum`) without login.
  Future<ImportedPlaylistBundle?> _importAppleMusicBundle(
    String rawUrl, {
    void Function(int done, int total, String currentTitle)? onProgress,
  }) async {
    try {
      final urlMatch = RegExp(r'https?://music\.apple\.com/\S+').firstMatch(
        rawUrl,
      );
      final cleanUrl = urlMatch?.group(0) ?? rawUrl;
      final uri = Uri.tryParse(cleanUrl);
      if (uri == null) return null;

      final res = await _http
          .get(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36',
              'Accept-Language': 'en-US,en;q=0.9',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;

      final html = utf8.decode(res.bodyBytes, allowMalformed: true);
      final parsed = parseAppleMusicHtmlMetadata(html);
      if (parsed == null || parsed.entries.isEmpty) return null;

      final matched = await _matchExternalEntries(
        entries: parsed.entries.take(35).toList(),
        collectionName: parsed.title,
        sourceProvider: 'apple_music',
        fallbackArtworkUrl: parsed.coverUrl,
        onProgress: onProgress,
      );
      if (matched.isEmpty) return null;

      return ImportedPlaylistBundle(
        name: parsed.title,
        provider: 'apple_music',
        artworkUrl: parsed.coverUrl,
        tracks: matched,
      );
    } catch (_) {
      return null;
    }
  }

  /// Pure static parser for Apple Music public HTML (`ld+json` `MusicPlaylist` /
  /// `MusicAlbum`) — exposed for unit testing.
  static ({
    String title,
    String? coverUrl,
    List<({String title, String artist, String? art})> entries,
  })? parseAppleMusicHtmlMetadata(String html) {
    String? title;
    String? coverUrl;
    final entries = <({String title, String artist, String? art})>[];

    final ogImage = RegExp(
      r'<meta[^>]+property="og:image"[^>]+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    coverUrl = ogImage?.group(1);

    final ldMatches = RegExp(
      r'<script[^>]+type="application/ld\+json"[^>]*>(.*?)</script>',
      dotAll: true,
      caseSensitive: false,
    ).allMatches(html);

    for (final m in ldMatches) {
      try {
        final rawJson = m.group(1)?.trim() ?? '';
        if (rawJson.isEmpty) continue;
        final decoded = jsonDecode(rawJson);
        final objects = decoded is List
            ? decoded.whereType<Map<String, dynamic>>()
            : (decoded is Map<String, dynamic>
                  ? [decoded]
                  : const <Map<String, dynamic>>[]);

        for (final obj in objects) {
          final type = (obj['@type'] as String?) ?? '';
          if (type == 'MusicPlaylist' || type == 'MusicAlbum') {
            title ??= (obj['name'] as String?)?.trim();
            final img = obj['image'];
            if (img is String && img.isNotEmpty) {
              coverUrl ??= img;
            }
            final defaultArtist = _extractSchemaArtist(obj['byArtist']);
            final rawTracks = obj['track'];
            if (rawTracks is List) {
              for (final item in rawTracks.whereType<Map<String, dynamic>>()) {
                final tName = (item['name'] as String?)?.trim() ?? '';
                if (tName.isEmpty) continue;
                final tArtist =
                    _extractSchemaArtist(item['byArtist']) ?? defaultArtist ?? '';
                entries.add((title: tName, artist: tArtist, art: coverUrl));
              }
            }
          }
        }
      } catch (_) {}
    }

    if (entries.isEmpty) return null;
    return (
      title: (title != null && title.isNotEmpty) ? title : 'Apple Music Playlist',
      coverUrl: coverUrl,
      entries: entries,
    );
  }

  static String? _extractSchemaArtist(dynamic byArtist) {
    if (byArtist is String && byArtist.trim().isNotEmpty) {
      return byArtist.trim();
    }
    if (byArtist is Map<String, dynamic>) {
      final n = (byArtist['name'] as String?)?.trim();
      if (n != null && n.isNotEmpty) return n;
    }
    if (byArtist is List) {
      final names = byArtist
          .map((e) => e is Map ? e['name']?.toString() ?? '' : e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList();
      if (names.isNotEmpty) return names.join(', ');
    }
    return null;
  }

  Future<List<NeodymTrack>> _matchExternalEntries({
    required List<({String title, String artist, String? art})> entries,
    required String collectionName,
    required String sourceProvider,
    String? fallbackArtworkUrl,
    void Function(int done, int total, String currentTitle)? onProgress,
  }) async {
    final total = entries.length;
    final resolved = <NeodymTrack>[];
    var done = 0;

    // Match in small parallel batches of 4 for fast, smooth performance
    for (var i = 0; i < total; i += 4) {
      final chunk = entries.sublist(i, (i + 4).clamp(0, total));
      final batch = await Future.wait(
        chunk.map((entry) async {
          final query = '${entry.title} ${entry.artist} audio'.trim();
          final hits = await _searchYouTubeMusic(
            query,
            limit: 1,
            sourceProvider: sourceProvider,
            overrideAlbum: collectionName,
            overrideArtworkUrl: entry.art ?? fallbackArtworkUrl,
            applyUserFilters: false,
          );
          done++;
          onProgress?.call(done, total, entry.title);
          if (hits.isEmpty) return null;
          final hit = hits.first;
          return NeodymTrack.online(
            sourceId: hit.sourceId!,
            title: entry.title,
            artist: entry.artist.isNotEmpty ? entry.artist : hit.artist,
            album: collectionName,
            duration: hit.duration,
            artworkUrl: entry.art ?? fallbackArtworkUrl ?? hit.artworkUrl,
            sourceProvider: sourceProvider,
            format: hit.format,
          );
        }),
      );
      resolved.addAll(batch.whereType<NeodymTrack>());
    }
    return resolved;
  }

  String? _normalizeSpotifyUrl(String input) {
    if (input.startsWith('spotify:')) {
      final parts = input.split(':');
      if (parts.length >= 3) {
        return 'https://open.spotify.com/${parts[1]}/${parts[2]}';
      }
      return null;
    }
    final match = RegExp(r'https?://open\.spotify\.com/\S+').firstMatch(input);
    return match?.group(0);
  }

  Future<List<NeodymTrack>> _importSpotifyTrack(
    String trackUrl,
    String trackId,
  ) async {
    String? title;
    String? artist;
    String? thumbnailUrl;

    try {
      final oembedUri = Uri.parse(
        'https://open.spotify.com/oembed?url=${Uri.encodeComponent(trackUrl)}',
      );
      final res = await _http
          .get(oembedUri)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
        title = (jsonMap['title'] as String?)?.trim();
        thumbnailUrl = (jsonMap['thumbnail_url'] as String?)?.trim();
      }
    } catch (_) {}

    try {
      final embedUri = Uri.parse('https://open.spotify.com/embed/track/$trackId');
      final res = await _http
          .get(embedUri, headers: const {'User-Agent': 'Mozilla/5.0'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final nextData = _extractNextDataJson(res.body);
        final entity = nextData?['props']?['pageProps']?['state']?['data']
            ?['entity'];
        if (entity is Map<String, dynamic>) {
          title ??= (entity['name'] as String?)?.trim();
          final artists = entity['artists'];
          if (artists is List && artists.isNotEmpty) {
            artist = artists
                .whereType<Map<String, dynamic>>()
                .map((a) => a['name']?.toString() ?? '')
                .where((n) => n.isNotEmpty)
                .join(', ');
          }
        }
      }
    } catch (_) {}

    if (title == null || title.isEmpty) return const [];
    final searchQuery = artist != null && artist.isNotEmpty
        ? '$title $artist official audio'
        : '$title official audio';

    final matched = await _searchYouTubeMusic(
      searchQuery,
      limit: 1,
      sourceProvider: 'spotify',
      overrideAlbum: 'Spotify Match',
      overrideArtworkUrl: thumbnailUrl,
      applyUserFilters: false,
    );

    if (matched.isEmpty) return const [];
    final first = matched.first;
    return [
      NeodymTrack.online(
        sourceId: first.sourceId!,
        title: title,
        artist: (artist != null && artist.isNotEmpty) ? artist : first.artist,
        album: 'Spotify Match',
        duration: first.duration,
        artworkUrl: thumbnailUrl ?? first.artworkUrl,
        sourceProvider: 'spotify',
        format: first.format,
      ),
    ];
  }

  Map<String, dynamic>? _extractNextDataJson(String html) {
    final match = RegExp(
      r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);
    if (match == null) return null;
    try {
      return jsonDecode(match.group(1)!) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // ---- YouTube Music Artist Profile, Discography, & Online Collection APIs ----

  static String _joinRuns(dynamic container) {
    final runs = container is Map<String, dynamic> ? container['runs'] : null;
    if (runs is! List) return '';
    return runs
        .whereType<Map<String, dynamic>>()
        .map((r) => r['text']?.toString() ?? '')
        .join()
        .trim();
  }

  static String? _lastThumbUrl(
    dynamic thumbs, {
    int width = 544,
    int height = 544,
  }) {
    if (thumbs is! List || thumbs.isEmpty) return null;
    final last = thumbs.last;
    if (last is Map<String, dynamic>) {
      return upgradeGoogleImageUrl(
        last['url'] as String?,
        width: width,
        height: height,
      );
    }
    return null;
  }

  Future<Map<String, dynamic>?> _postInnertube(
    String endpoint,
    Map<String, dynamic> payload, {
    String? hl,
    String? gl,
    Duration timeout = const Duration(seconds: 9),
  }) async {
    final effHl = hl ?? _playerPrefs?.effectiveContentLanguageCode ?? 'en';
    final effGl = gl ?? _playerPrefs?.effectiveContentCountryCode ?? 'US';
    try {
      final response = await _http
          .post(
            Uri.parse(
              'https://music.youtube.com/youtubei/v1/$endpoint?prettyPrint=false',
            ),
            headers: const {
              'Content-Type': 'application/json',
              'Accept-Encoding': 'gzip',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
            },
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': '1.20250101.01.00',
                  'hl': effHl,
                  'gl': effGl,
                },
              },
              ...payload,
            }),
          )
          .timeout(timeout);
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return null;
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<(String?, String?)> _resolveArtistMetaQuick(
    String artistName, {
    String? fallbackAvatar,
  }) async {
    final matches = await searchOnlineArtists(artistName, limit: 1);
    if (matches.isNotEmpty) {
      return (matches.first.id, matches.first.artworkUrl ?? fallbackAvatar);
    }
    return (null, fallbackAvatar);
  }

  /// Resolves an artist name (e.g. `"Billie Eilish"`, `"Bruno Mars"`) to its
  /// official YouTube Music channel `browseId` (`UC...`).
  Future<String?> resolveArtistBrowseId(
    String artistName, {
    String? hintBrowseId,
  }) async {
    final hint = hintBrowseId?.trim();
    if (hint != null && hint.startsWith('UC')) {
      return hint;
    }
    final cleaned = artistName
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    if (cleaned.isEmpty) return null;

    final cacheKey = cleaned.toLowerCase();
    final cached = _artistBrowseIdCache[cacheKey];
    if (cached != null) return cached;

    final artists = await searchOnlineArtists(cleaned, limit: 3);
    if (artists.isNotEmpty) {
      OnlineCatalogItem best = artists.first;
      for (final a in artists) {
        if (a.title.trim().toLowerCase() == cacheKey) {
          best = a;
          break;
        }
      }
      if (best.id.startsWith('UC')) {
        _artistBrowseIdCache[cacheKey] = best.id;
        return best.id;
      }
    }

    // Fallback: unfiltered search inspecting musicCardShelfRenderer / browseEndpoint
    final decoded = await _postInnertube('search', {'query': cleaned});
    if (decoded != null) {
      String? foundId;
      void walk(dynamic node) {
        if (foundId != null) return;
        if (node is Map<String, dynamic>) {
          final be = node['browseEndpoint'];
          if (be is Map<String, dynamic>) {
            final bid = be['browseId']?.toString() ?? '';
            final pageType =
                be['browseEndpointContextSupportedConfigs']
                    ?['browseEndpointContextMusicConfig']?['pageType']
                    ?.toString() ??
                '';
            if (bid.startsWith('UC') &&
                (pageType.isEmpty || pageType == 'MUSIC_PAGE_TYPE_ARTIST')) {
              foundId = bid;
              return;
            }
          }
          for (final v in node.values) {
            walk(v);
            if (foundId != null) return;
          }
        } else if (node is List) {
          for (final item in node) {
            walk(item);
            if (foundId != null) return;
          }
        }
      }

      walk(decoded);
      if (foundId != null) {
        _artistBrowseIdCache[cacheKey] = foundId!;
        return foundId;
      }
    }
    return null;
  }

  /// Searches YouTube Music specifically for Artist profiles (`UC...`),
  /// returning HD square portraits & subscriber count labels.
  Future<List<OnlineCatalogItem>> searchOnlineArtists(
    String query, {
    int limit = 4,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];

    final decoded = await _postInnertube(
      'search',
      {
        'query': cleaned,
        'params': 'EgWKAQIgAWoKEAkQChAFEAMQBA%3D%3D',
      },
      timeout: const Duration(seconds: 6),
    );
    if (decoded == null) return const [];

    final artists = <OnlineCatalogItem>[];
    final seen = <String>{};

    void walk(dynamic node) {
      if (artists.length >= limit) return;
      if (node is Map<String, dynamic>) {
        final item = node['musicResponsiveListItemRenderer'];
        if (item is Map<String, dynamic>) {
          final browseId =
              item['navigationEndpoint']?['browseEndpoint']?['browseId']
                  ?.toString() ??
              '';
          if (browseId.startsWith('UC') && seen.add(browseId)) {
            final flex = item['flexColumns'];
            var name = '';
            var sub = '';
            if (flex is List && flex.isNotEmpty) {
              name = _joinRuns(
                flex[0]?['musicResponsiveListItemFlexColumnRenderer']?['text'],
              );
              if (flex.length > 1) {
                sub = _joinRuns(
                  flex[1]?['musicResponsiveListItemFlexColumnRenderer']?['text'],
                );
              }
            }
            if (name.isNotEmpty) {
              final thumb = _lastThumbUrl(
                item['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
                    ?['thumbnails'],
                width: 480,
                height: 480,
              );
              final cleanSub = sub
                  .split('•')
                  .map((s) => s.trim())
                  .where(
                    (s) =>
                        s.isNotEmpty &&
                        s.toLowerCase() != 'artist' &&
                        s.toLowerCase() != 'artis',
                  )
                  .join(' • ');
              artists.add(
                OnlineCatalogItem(
                  id: browseId,
                  kind: OnlineCatalogItemKind.artist,
                  title: name,
                  subtitle: cleanSub,
                  artworkUrl: thumb,
                  artistName: name,
                  artistBrowseId: browseId,
                ),
              );
              _artistBrowseIdCache[name.toLowerCase()] = browseId;
            }
          }
        }
        for (final v in node.values) {
          walk(v);
          if (artists.length >= limit) return;
        }
      } else if (node is List) {
        for (final entry in node) {
          walk(entry);
          if (artists.length >= limit) return;
        }
      }
    }

    walk(decoded);
    return artists;
  }

  /// Fetches a complete YouTube Music Artist Profile (Hero portrait, About bio
  /// + subscribers + monthly audience, Top Songs, Albums, Singles & EPs,
  /// 16:9 Videos, Live Performances, Featured On, Artist Playlists, and
  /// Fans Might Also Like) with Wikipedia biography & search fallbacks.
  Future<OnlineArtistProfile> fetchArtistProfile({
    String? browseId,
    required String artistName,
    String? fallbackAvatarUrl,
    bool forceRefresh = false,
  }) async {
    final cleanedName = artistName
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    final cacheKey =
        (browseId != null && browseId.startsWith('UC'))
        ? browseId
        : cleanedName.toLowerCase();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!forceRefresh) {
      final cached = _artistProfileCache[cacheKey];
      if (cached != null && (now - cached.$2) < 20 * 60 * 1000) {
        return cached.$1;
      }
    }

    final resolvedId = await resolveArtistBrowseId(
      cleanedName,
      hintBrowseId: browseId,
    );

    final hl = _playerPrefs?.effectiveContentLanguageCode ?? 'en';
    final gl = _playerPrefs?.effectiveContentCountryCode ?? 'US';
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final hideVideos = _playerPrefs?.hideMusicVideos ?? false;
    final hideShorts = _playerPrefs?.hideYouTubeShorts ?? true;

    String displayName = cleanedName;
    String? avatarUrl = upgradeGoogleImageUrl(
      fallbackAvatarUrl,
      width: 720,
      height: 720,
    );
    String? subscriberCountText;
    String? monthlyAudienceText;
    String? description;
    String? descriptionAttribution;
    String? radioPlaylistId;
    String? shufflePlaylistId;
    String? songsBrowseId;
    String? songsParams;
    final topSongs = <NeodymTrack>[];
    final sections = <OnlineArtistSection>[];

    if (resolvedId != null && resolvedId.startsWith('UC')) {
      final decoded = await _postInnertube(
        'browse',
        {'browseId': resolvedId},
        hl: hl,
        gl: gl,
      );
      if (decoded != null) {
        // 1. Parse Hero Header (Immersive / Visual / Generic)
        final rawHeader = decoded['header'];
        final header = rawHeader is Map<String, dynamic>
            ? (rawHeader['musicImmersiveHeaderRenderer'] ??
                      rawHeader['musicVisualHeaderRenderer'] ??
                      rawHeader['musicHeaderRenderer'])
                  as Map<String, dynamic>?
            : null;
        if (header != null) {
          final hName = _joinRuns(header['title']);
          if (hName.isNotEmpty) displayName = hName;

          final hThumb =
              _lastThumbUrl(
                header['foregroundThumbnail']?['musicThumbnailRenderer']
                    ?['thumbnail']?['thumbnails'],
                width: 720,
                height: 720,
              ) ??
              _lastThumbUrl(
                header['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
                    ?['thumbnails'],
                width: 720,
                height: 720,
              );
          if (hThumb != null && hThumb.isNotEmpty) {
            avatarUrl = hThumb;
          }

          final subBtn =
              header['subscriptionButton']?['subscribeButtonRenderer'];
          if (subBtn is Map<String, dynamic>) {
            final longSub = _joinRuns(subBtn['longSubscriberCountText']);
            final shortSub = _joinRuns(subBtn['shortSubscriberCountText']);
            final rawSub = _joinRuns(subBtn['subscriberCountText']);
            final bestSub = longSub.isNotEmpty
                ? longSub
                : (rawSub.isNotEmpty ? rawSub : shortSub);
            if (bestSub.isNotEmpty) {
              subscriberCountText = bestSub;
            }
          }

          final monthly = _joinRuns(header['monthlyListenerCount']);
          if (monthly.isNotEmpty) {
            monthlyAudienceText = monthly;
          }

          final desc = _joinRuns(header['description']);
          if (desc.isNotEmpty) {
            description = desc;
          }

          radioPlaylistId =
              header['startRadioButton']?['buttonRenderer']
                  ?['navigationEndpoint']?['watchEndpoint']?['playlistId']
                  ?.toString();
          shufflePlaylistId =
              header['playButton']?['buttonRenderer']?['navigationEndpoint']
                  ?['watchEndpoint']?['playlistId']
                  ?.toString();
        }

        // 2. Parse Section Contents (Top songs, Carousels, About description)
        final sectionContents =
            decoded['contents']?['singleColumnBrowseResultsRenderer']?['tabs']
                ?[0]?['tabRenderer']?['content']?['sectionListRenderer']
                ?['contents'];
        if (sectionContents is List) {
          for (final entry in sectionContents.whereType<Map<String, dynamic>>()) {
            final musicShelf = entry['musicShelfRenderer'];
            if (musicShelf is Map<String, dynamic>) {
              final bottomBe =
                  musicShelf['bottomEndpoint']?['browseEndpoint'];
              if (bottomBe is Map<String, dynamic>) {
                songsBrowseId ??= bottomBe['browseId']?.toString();
                songsParams ??= bottomBe['params']?.toString();
              }
              final shelfItems = musicShelf['contents'];
              if (shelfItems is List) {
                for (final row
                    in shelfItems.whereType<Map<String, dynamic>>()) {
                  final listItem = row['musicResponsiveListItemRenderer'];
                  if (listItem is Map<String, dynamic>) {
                    final parsed = _parseInnertubeMusicItem(
                      listItem,
                      sourceProvider: 'youtube',
                      overrideAlbum: displayName,
                      defaultArtist: displayName,
                      hideExplicit: hideExplicit,
                      hideVideos: false,
                      hideShorts: hideShorts,
                    );
                    if (parsed != null) {
                      topSongs.add(parsed);
                    }
                  }
                }
              }
            }

            final carousel = entry['musicCarouselShelfRenderer'];
            if (carousel is Map<String, dynamic>) {
              final parsedSection = _parseArtistCarouselSection(
                carousel,
                artistName: displayName,
                hideExplicit: hideExplicit,
                hideVideos: hideVideos,
              );
              if (parsedSection != null && parsedSection.items.isNotEmpty) {
                sections.add(parsedSection);
              }
            }

            final descShelf = entry['musicDescriptionShelfRenderer'];
            if (descShelf is Map<String, dynamic>) {
              final subheader = _joinRuns(descShelf['subheader']);
              if (subheader.isNotEmpty) {
                final lowerSub = subheader.toLowerCase();
                if (lowerSub.contains('monthly') ||
                    lowerSub.contains('bulanan') ||
                    lowerSub.contains('audience') ||
                    lowerSub.contains('pendengar') ||
                    lowerSub.contains('views') ||
                    lowerSub.contains('ditonton')) {
                  monthlyAudienceText ??= subheader;
                }
              }
              final shelfDesc = _joinRuns(descShelf['description']);
              if (shelfDesc.isNotEmpty &&
                  (description == null || shelfDesc.length > description.length)) {
                description = shelfDesc;
              }
            }
          }
        }
      }
    }

    // Separate inline Wikipedia attribution if present at the tail of YTM description
    if (description != null && description.contains('From Wikipedia')) {
      final idx = description.indexOf('From Wikipedia');
      descriptionAttribution = description.substring(idx).trim();
      description = description.substring(0, idx).trim();
    }

    // 3. Wikipedia REST summary fallback if bio is missing
    if ((description == null || description.trim().isEmpty) &&
        (_playerPrefs?.showArtistDescription ?? true) &&
        displayName.isNotEmpty) {
      final wiki = await _fetchWikipediaBio(displayName, hl: hl);
      if (wiki != null) {
        description = wiki.$1;
        descriptionAttribution = wiki.$2;
      }
    }

    // 4. Resilient topSongs fallback so Artist screen is never blank
    if (topSongs.isEmpty && displayName.isNotEmpty) {
      final fallbackSongs = await _searchYouTubeMusic(
        '$displayName top songs audio',
        limit: 12,
      ).catchError((_) => const <NeodymTrack>[]);
      topSongs.addAll(fallbackSongs);
      avatarUrl ??= fallbackSongs.isNotEmpty
          ? fallbackSongs.first.artworkUrl
          : null;
    }

    final profile = OnlineArtistProfile(
      browseId: resolvedId ?? SubscribedArtistRecord.fallbackIdForName(displayName),
      name: displayName,
      avatarUrl: avatarUrl,
      subscriberCountText: subscriberCountText,
      monthlyAudienceText: monthlyAudienceText,
      description: description,
      descriptionAttribution: descriptionAttribution,
      radioPlaylistId: radioPlaylistId,
      shufflePlaylistId: shufflePlaylistId,
      songsBrowseId: songsBrowseId,
      songsParams: songsParams,
      topSongs: topSongs,
      sections: sections,
    );

    _artistProfileCache[cacheKey] = (profile, now);
    if (profile.browseId.startsWith('UC')) {
      _artistProfileCache[profile.browseId] = (profile, now);
    }
    return profile;
  }

  OnlineArtistSection? _parseArtistCarouselSection(
    Map<String, dynamic> carousel, {
    required String artistName,
    required bool hideExplicit,
    required bool hideVideos,
  }) {
    final header = carousel['header']?['musicCarouselShelfBasicHeaderRenderer'];
    final title = _joinRuns(header?['title']);
    if (title.isEmpty) return null;

    final moreBe =
        header?['moreContentButton']?['buttonRenderer']?['navigationEndpoint']
            ?['browseEndpoint'];
    final moreBrowseId = moreBe is Map<String, dynamic>
        ? moreBe['browseId']?.toString()
        : null;
    final moreParams = moreBe is Map<String, dynamic>
        ? moreBe['params']?.toString()
        : null;

    final kind = _classifyArtistSectionKind(title);
    if (hideVideos &&
        (kind == OnlineArtistSectionKind.videos ||
            kind == OnlineArtistSectionKind.livePerformances)) {
      return null;
    }

    final contents = carousel['contents'];
    if (contents is! List) return null;

    final items = <OnlineCatalogItem>[];
    final seenIds = <String>{};
    for (final raw in contents.whereType<Map<String, dynamic>>()) {
      final twoRow = raw['musicTwoRowItemRenderer'];
      if (twoRow is! Map<String, dynamic>) continue;
      final parsed = _parseTwoRowCatalogItem(
        twoRow,
        defaultKind: _defaultItemKindForSection(kind),
        fallbackArtist: artistName,
        hideExplicit: hideExplicit,
      );
      if (parsed != null && parsed.id.isNotEmpty && seenIds.add(parsed.id)) {
        items.add(parsed);
      }
    }

    if (items.isEmpty) return null;
    return OnlineArtistSection(
      title: title,
      kind: kind,
      items: items,
      moreBrowseId: moreBrowseId,
      moreParams: moreParams,
    );
  }

  static OnlineArtistSectionKind _classifyArtistSectionKind(String rawTitle) {
    final lower = rawTitle.toLowerCase();
    if (lower.contains('single') || lower.contains('ep')) {
      return OnlineArtistSectionKind.singlesAndEps;
    }
    if (lower.contains('album')) {
      return OnlineArtistSectionKind.albums;
    }
    if (lower.contains('live') || lower.contains('konser')) {
      return OnlineArtistSectionKind.livePerformances;
    }
    if (lower.contains('video')) {
      return OnlineArtistSectionKind.videos;
    }
    if (lower.contains('featured') || lower.contains('muncul')) {
      return OnlineArtistSectionKind.featuredOn;
    }
    if (lower.contains('playlist')) {
      return OnlineArtistSectionKind.artistPlaylists;
    }
    if (lower.contains('fans') ||
        lower.contains('like') ||
        lower.contains('similar') ||
        lower.contains('penggemar') ||
        lower.contains('serupa') ||
        lower.contains('artist')) {
      return OnlineArtistSectionKind.similarArtists;
    }
    return OnlineArtistSectionKind.other;
  }

  static OnlineCatalogItemKind _defaultItemKindForSection(
    OnlineArtistSectionKind sectionKind,
  ) {
    return switch (sectionKind) {
      OnlineArtistSectionKind.albums => OnlineCatalogItemKind.album,
      OnlineArtistSectionKind.singlesAndEps => OnlineCatalogItemKind.single,
      OnlineArtistSectionKind.videos ||
      OnlineArtistSectionKind.livePerformances => OnlineCatalogItemKind.video,
      OnlineArtistSectionKind.featuredOn ||
      OnlineArtistSectionKind.artistPlaylists => OnlineCatalogItemKind.playlist,
      OnlineArtistSectionKind.similarArtists => OnlineCatalogItemKind.artist,
      OnlineArtistSectionKind.other => OnlineCatalogItemKind.album,
    };
  }

  OnlineCatalogItem? _parseTwoRowCatalogItem(
    Map<String, dynamic> renderer, {
    required OnlineCatalogItemKind defaultKind,
    String? fallbackArtist,
    bool hideExplicit = false,
  }) {
    final title = _joinRuns(renderer['title']);
    if (title.isEmpty) return null;

    final isExplicit =
        _hasExplicitBadge(renderer['subtitleBadges']) ||
        _hasExplicitBadge(renderer['badges']) ||
        title.toLowerCase().contains('(explicit)') ||
        title.toLowerCase().contains('[explicit]');
    if (hideExplicit && isExplicit) return null;

    final nav = renderer['navigationEndpoint'];
    final browseEp = nav is Map<String, dynamic> ? nav['browseEndpoint'] : null;
    final watchEp = nav is Map<String, dynamic> ? nav['watchEndpoint'] : null;
    final overlayPlayEp =
        renderer['thumbnailOverlay']?['musicItemThumbnailOverlayRenderer']
            ?['content']?['musicPlayButtonRenderer']?['playNavigationEndpoint'];

    final browseId = browseEp is Map<String, dynamic>
        ? browseEp['browseId']?.toString()
        : null;
    final pageType = browseEp is Map<String, dynamic>
        ? ((browseEp['browseEndpointContextSupportedConfigs']
                  ?['browseEndpointContextMusicConfig']?['pageType']
                  ?.toString()) ??
              '')
        : '';

    String? videoId = watchEp is Map<String, dynamic>
        ? watchEp['videoId']?.toString()
        : null;
    if (videoId == null && overlayPlayEp is Map<String, dynamic>) {
      videoId = overlayPlayEp['watchEndpoint']?['videoId']?.toString();
    }

    String? playlistId;
    if (overlayPlayEp is Map<String, dynamic>) {
      playlistId = (overlayPlayEp['watchPlaylistEndpoint']?['playlistId'] ??
              overlayPlayEp['watchEndpoint']?['playlistId'])
          ?.toString();
    }
    if (playlistId == null && watchEp is Map<String, dynamic>) {
      playlistId = watchEp['playlistId']?.toString();
    }

    OnlineCatalogItemKind kind = defaultKind;
    if (pageType == 'MUSIC_PAGE_TYPE_ARTIST' ||
        (browseId != null && browseId.startsWith('UC'))) {
      kind = OnlineCatalogItemKind.artist;
    } else if (pageType == 'MUSIC_PAGE_TYPE_PLAYLIST' ||
        (browseId != null &&
            (browseId.startsWith('VL') ||
                browseId.startsWith('PL') ||
                browseId.startsWith('RDCLAK')))) {
      kind = OnlineCatalogItemKind.playlist;
    } else if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
        (browseId != null && browseId.startsWith('MPREb_'))) {
      kind = defaultKind == OnlineCatalogItemKind.single
          ? OnlineCatalogItemKind.single
          : OnlineCatalogItemKind.album;
    } else if (videoId != null && videoId.length == 11) {
      kind = defaultKind == OnlineCatalogItemKind.video
          ? OnlineCatalogItemKind.video
          : OnlineCatalogItemKind.song;
    }

    final aspectRatio = renderer['aspectRatio']?.toString() ?? '';
    final isWidescreen =
        aspectRatio.contains('16_9') || kind == OnlineCatalogItemKind.video;

    final rawSub = _joinRuns(renderer['subtitle']);
    String? year;
    final yearMatch = RegExp(r'\b(19|20)\d{2}\b').firstMatch(rawSub);
    if (yearMatch != null) {
      year = yearMatch.group(0);
    }

    final thumb = _lastThumbUrl(
      renderer['thumbnailRenderer']?['musicThumbnailRenderer']?['thumbnail']
          ?['thumbnails'],
      width: isWidescreen ? 640 : 544,
      height: isWidescreen ? 360 : 544,
    );

    final id = (browseId != null && browseId.isNotEmpty)
        ? browseId
        : (videoId ?? playlistId ?? '');
    if (id.isEmpty) return null;

    // Extract clickable artist info from subtitle runs if present
    String? artistName = fallbackArtist;
    String? artistBrowseId;
    final subRuns = renderer['subtitle']?['runs'];
    if (subRuns is List) {
      for (final run in subRuns.whereType<Map<String, dynamic>>()) {
        final rBe = run['navigationEndpoint']?['browseEndpoint'];
        final rBid = rBe is Map<String, dynamic>
            ? rBe['browseId']?.toString()
            : null;
        if (rBid != null && rBid.startsWith('UC')) {
          artistBrowseId = rBid;
          final txt = run['text']?.toString().trim();
          if (txt != null && txt.isNotEmpty) artistName = txt;
          break;
        }
      }
    }

    return OnlineCatalogItem(
      id: id,
      kind: kind,
      title: title,
      subtitle: rawSub,
      artworkUrl: thumb,
      playlistId: playlistId,
      videoId: videoId,
      artistName: artistName,
      artistBrowseId: artistBrowseId,
      year: year,
      isExplicit: isExplicit,
      isWidescreen: isWidescreen,
    );
  }

  Future<(String, String)?> _fetchWikipediaBio(
    String artistName, {
    required String hl,
  }) async {
    final lang = hl.toLowerCase().startsWith('id') ? 'id' : 'en';
    final candidates = <String>[
      if (lang != 'en') 'https://$lang.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(artistName)}',
      'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(artistName)}',
      'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent('$artistName (singer)')}',
      'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent('$artistName (musician)')}',
    ];

    for (final url in candidates) {
      try {
        final res = await _http
            .get(
              Uri.parse(url),
              headers: const {
                'Accept': 'application/json',
                'User-Agent': 'NeodymMusicPlayer/1.0.2 (https://neodym.app)',
              },
            )
            .timeout(const Duration(seconds: 4));
        if (res.statusCode != 200 || res.bodyBytes.isEmpty) continue;
        final map = jsonDecode(utf8.decode(res.bodyBytes));
        if (map is! Map<String, dynamic>) continue;
        if (map['type']?.toString() == 'disambiguation') continue;
        final extract = (map['extract'] as String?)?.trim() ?? '';
        if (extract.length < 40) continue;
        final pageUrl =
            map['content_urls']?['desktop']?['page']?.toString() ??
            'https://en.wikipedia.org/wiki/${Uri.encodeComponent(artistName.replaceAll(' ', '_'))}';
        return (
          extract,
          'From Wikipedia ($pageUrl) under Creative Commons Attribution CC-BY-SA 3.0',
        );
      } catch (_) {}
    }
    return null;
  }

  /// Fetches all songs for an artist when tapping `Top songs →`.
  Future<List<NeodymTrack>> fetchArtistAllSongs({
    String? browseId,
    String? params,
    required String artistName,
  }) async {
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final hideVideos = _playerPrefs?.hideMusicVideos ?? false;
    final hideShorts = _playerPrefs?.hideYouTubeShorts ?? true;

    if (browseId != null && browseId.isNotEmpty) {
      final decoded = await _postInnertube('browse', {
        'browseId': browseId,
        if (params != null && params.isNotEmpty) 'params': params,
      });
      if (decoded != null) {
        final tracks = <NeodymTrack>[];
        final seen = <String>{};
        void walk(dynamic node) {
          if (tracks.length >= 60) return;
          if (node is Map<String, dynamic>) {
            final item = node['musicResponsiveListItemRenderer'];
            if (item is Map<String, dynamic>) {
              final t = _parseInnertubeMusicItem(
                item,
                sourceProvider: 'youtube',
                overrideAlbum: artistName,
                defaultArtist: artistName,
                hideExplicit: hideExplicit,
                hideVideos: hideVideos,
                hideShorts: hideShorts,
              );
              if (t != null && t.sourceId != null && seen.add(t.sourceId!)) {
                tracks.add(t);
              }
            }
            for (final v in node.values) {
              walk(v);
              if (tracks.length >= 60) return;
            }
          } else if (node is List) {
            for (final entry in node) {
              walk(entry);
              if (tracks.length >= 60) return;
            }
          }
        }

        walk(decoded);
        if (tracks.isNotEmpty) return tracks;
      }
    }

    return _searchYouTubeMusic('$artistName official songs audio', limit: 35);
  }

  /// Fetches full grid/list items when tapping `→` on `Albums`, `Singles & EPs`,
  /// `Videos`, `Live performances`, or `Playlists by <Artist>`.
  Future<List<OnlineCatalogItem>> fetchArtistSectionItems({
    required String browseId,
    String? params,
    required String artistName,
    required OnlineArtistSectionKind kind,
  }) async {
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final decoded = await _postInnertube('browse', {
      'browseId': browseId,
      if (params != null && params.isNotEmpty) 'params': params,
    });
    if (decoded == null) return const [];

    final items = <OnlineCatalogItem>[];
    final seen = <String>{};
    final defaultItemKind = _defaultItemKindForSection(kind);

    void walk(dynamic node) {
      if (items.length >= 60) return;
      if (node is Map<String, dynamic>) {
        final twoRow = node['musicTwoRowItemRenderer'];
        if (twoRow is Map<String, dynamic>) {
          final parsed = _parseTwoRowCatalogItem(
            twoRow,
            defaultKind: defaultItemKind,
            fallbackArtist: artistName,
            hideExplicit: hideExplicit,
          );
          if (parsed != null && seen.add(parsed.id)) {
            items.add(parsed);
          }
        }
        final listItem = node['musicResponsiveListItemRenderer'];
        if (listItem is Map<String, dynamic> &&
            (kind == OnlineArtistSectionKind.videos ||
                kind == OnlineArtistSectionKind.livePerformances)) {
          final t = _parseInnertubeMusicItem(
            listItem,
            sourceProvider: 'youtube',
            defaultArtist: artistName,
            hideExplicit: hideExplicit,
            hideVideos: false,
            hideShorts: false,
          );
          if (t != null && t.sourceId != null && seen.add(t.sourceId!)) {
            items.add(
              OnlineCatalogItem(
                id: t.sourceId!,
                kind: OnlineCatalogItemKind.video,
                title: t.title,
                subtitle: t.artist,
                artworkUrl: t.artworkUrl,
                videoId: t.sourceId,
                artistName: t.artist,
                isExplicit: t.isExplicit,
                isWidescreen: true,
              ),
            );
          }
        }
        for (final v in node.values) {
          walk(v);
          if (items.length >= 60) return;
        }
      } else if (node is List) {
        for (final entry in node) {
          walk(entry);
          if (items.length >= 60) return;
        }
      }
    }

    walk(decoded);
    return items;
  }

  /// Fetches full Online Album (`MPREb_...`), Single & EP, or Playlist
  /// (`VL...` / `OLAK5uy_...` / `PL...` / `RDCLAK...`) metadata + full tracklist.
  Future<OnlineCollectionDetail> fetchOnlineCollection({
    required String browseId,
    String? playlistId,
    String? fallbackTitle,
    String? fallbackArtist,
    String? fallbackArtworkUrl,
    OnlineCatalogItemKind kind = OnlineCatalogItemKind.album,
    bool forceRefresh = false,
  }) async {
    final normalizedBrowseId =
        (browseId.startsWith('OLAK5uy_') ||
            browseId.startsWith('PL') ||
            browseId.startsWith('RDCLAK'))
        ? 'VL$browseId'
        : browseId;
    final cacheKey = normalizedBrowseId.isNotEmpty
        ? normalizedBrowseId
        : (playlistId ?? fallbackTitle ?? '');
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!forceRefresh && cacheKey.isNotEmpty) {
      final cached = _collectionCache[cacheKey];
      if (cached != null && (now - cached.$2) < 20 * 60 * 1000) {
        return cached.$1;
      }
    }

    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    var title = fallbackTitle?.trim().isNotEmpty == true
        ? fallbackTitle!.trim()
        : 'Collection';
    var artistName = fallbackArtist?.trim().isNotEmpty == true
        ? fallbackArtist!.trim()
        : 'YouTube Music';
    String? artistBrowseId;
    String? year;
    String? subtitle;
    String? description;
    String? artworkUrl = upgradeGoogleImageUrl(
      fallbackArtworkUrl,
      width: 720,
      height: 720,
    );
    String? resolvedPlaylistId = playlistId;
    var isExplicit = false;
    final tracks = <NeodymTrack>[];
    final seenIds = <String>{};

    if (normalizedBrowseId.isNotEmpty) {
      final decoded = await _postInnertube('browse', {
        'browseId': normalizedBrowseId,
      });
      if (decoded != null) {
        // Parse header from EITHER twoColumnBrowseResultsRenderer OR singleColumnBrowseResultsRenderer
        Map<String, dynamic>? headerNode;
        void findHeader(dynamic node) {
          if (headerNode != null) return;
          if (node is Map<String, dynamic>) {
            for (final key in const [
              'musicResponsiveHeaderRenderer',
              'musicDetailHeaderRenderer',
              'musicEditablePlaylistDetailHeaderRenderer',
            ]) {
              final h = node[key];
              if (h is Map<String, dynamic>) {
                headerNode =
                    (h['header']?['musicResponsiveHeaderRenderer'] ??
                            h['header']?['musicDetailHeaderRenderer'] ??
                            h)
                        as Map<String, dynamic>;
                return;
              }
            }
            for (final v in node.values) {
              findHeader(v);
              if (headerNode != null) return;
            }
          } else if (node is List) {
            for (final item in node) {
              findHeader(item);
              if (headerNode != null) return;
            }
          }
        }

        findHeader(decoded);

        if (headerNode != null) {
          final hTitle = _joinRuns(headerNode!['title']);
          if (hTitle.isNotEmpty) title = hTitle;

          final hThumb = _lastThumbUrl(
            headerNode!['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
                ?['thumbnails'],
            width: 720,
            height: 720,
          );
          if (hThumb != null && hThumb.isNotEmpty) artworkUrl = hThumb;

          final strap = headerNode!['straplineTextOne'];
          final strapText = _joinRuns(strap);
          if (strapText.isNotEmpty) {
            artistName = strapText;
            final runs = strap?['runs'];
            if (runs is List) {
              for (final r in runs.whereType<Map<String, dynamic>>()) {
                final bid =
                    r['navigationEndpoint']?['browseEndpoint']?['browseId']
                        ?.toString();
                if (bid != null && bid.startsWith('UC')) {
                  artistBrowseId = bid;
                  break;
                }
              }
            }
          }

          final rawSub = _joinRuns(headerNode!['subtitle']);
          final secondSub = _joinRuns(headerNode!['secondSubtitle']);
          if (rawSub.isNotEmpty) {
            subtitle = secondSub.isNotEmpty ? '$rawSub • $secondSub' : rawSub;
            final ym = RegExp(r'\b(19|20)\d{2}\b').firstMatch(rawSub);
            if (ym != null) year = ym.group(0);
          } else if (secondSub.isNotEmpty) {
            subtitle = secondSub;
          }

          isExplicit =
              _hasExplicitBadge(headerNode!['subtitleBadge']) ||
              _hasExplicitBadge(headerNode!['subtitleBadges']) ||
              _hasExplicitBadge(headerNode!['badges']);

          final desc = _joinRuns(
            headerNode!['description']?['musicDescriptionShelfRenderer']
                ?['description'] ??
                headerNode!['description'],
          );
          if (desc.isNotEmpty) description = desc;

          // Extract watch playlistId from header buttons if not yet set
          void findPlayListId(dynamic node) {
            if (resolvedPlaylistId != null) return;
            if (node is Map<String, dynamic>) {
              final we = node['watchEndpoint'] ?? node['watchPlaylistEndpoint'];
              if (we is Map<String, dynamic>) {
                final pid = we['playlistId']?.toString();
                if (pid != null && pid.isNotEmpty) {
                  resolvedPlaylistId = pid;
                  return;
                }
              }
              for (final v in node.values) {
                findPlayListId(v);
                if (resolvedPlaylistId != null) return;
              }
            } else if (node is List) {
              for (final item in node) {
                findPlayListId(item);
                if (resolvedPlaylistId != null) return;
              }
            }
          }

          findPlayListId(headerNode);
        }

        // Walk entire payload for musicResponsiveListItemRenderer track rows
        void walkTracks(dynamic node) {
          if (tracks.length >= 100) return;
          if (node is Map<String, dynamic>) {
            final item = node['musicResponsiveListItemRenderer'];
            if (item is Map<String, dynamic>) {
              final t = _parseInnertubeMusicItem(
                item,
                sourceProvider: 'youtube',
                overrideAlbum: title,
                overrideArtworkUrl:
                    kind == OnlineCatalogItemKind.album ||
                        kind == OnlineCatalogItemKind.single
                    ? artworkUrl
                    : null,
                defaultArtist: artistName,
                hideExplicit: hideExplicit,
                hideVideos: false,
                hideShorts: false,
              );
              if (t != null && t.sourceId != null && seenIds.add(t.sourceId!)) {
                tracks.add(t);
              }
            }
            for (final v in node.values) {
              walkTracks(v);
              if (tracks.length >= 100) return;
            }
          } else if (node is List) {
            for (final entry in node) {
              walkTracks(entry);
              if (tracks.length >= 100) return;
            }
          }
        }

        walkTracks(decoded);
      }
    }

    // Fallback 1: youtubei/v1/next watch playlist endpoint
    if (tracks.isEmpty &&
        resolvedPlaylistId != null &&
        resolvedPlaylistId!.isNotEmpty) {
      final watchTracks = await fetchPlaylistWatchTracks(
        resolvedPlaylistId!,
        overrideAlbum: title,
        overrideArtworkUrl: artworkUrl,
        limit: 50,
      );
      tracks.addAll(watchTracks);
    }

    // Fallback 2: Search match so user always gets playable songs
    if (tracks.isEmpty && title.isNotEmpty) {
      final searchTracks = await _searchYouTubeMusic(
        '$title $artistName album audio',
        limit: 12,
        overrideAlbum: title,
      ).catchError((_) => const <NeodymTrack>[]);
      tracks.addAll(searchTracks);
    }

    final detail = OnlineCollectionDetail(
      browseId: normalizedBrowseId,
      playlistId: resolvedPlaylistId,
      kind: kind,
      title: title,
      artistName: artistName,
      artistBrowseId: artistBrowseId,
      year: year,
      subtitle: subtitle,
      description: description,
      artworkUrl: artworkUrl,
      isExplicit: isExplicit,
      tracks: tracks,
    );

    if (cacheKey.isNotEmpty && tracks.isNotEmpty) {
      _collectionCache[cacheKey] = (detail, now);
    }
    return detail;
  }

  /// Fetches playable tracks from a YouTube Music `playlistId` (Album `OLAK5uy_...`,
  /// Playlist `PL...`/`RDCLAK...`, or Artist Radio `RDEM...`) via `youtubei/v1/next`.
  Future<List<NeodymTrack>> fetchPlaylistWatchTracks(
    String playlistId, {
    String? videoId,
    String? overrideAlbum,
    String? overrideArtworkUrl,
    int limit = 30,
  }) async {
    final cleanPl = playlistId.startsWith('VL')
        ? playlistId.substring(2)
        : playlistId;
    if (cleanPl.isEmpty) return const [];

    final decoded = await _postInnertube('next', {
      'playlistId': cleanPl,
      if (videoId != null && videoId.length == 11) 'videoId': videoId,
      'isAudioOnly': true,
      'enablePersistentPlaylistPanel': true,
    });
    if (decoded == null) return const [];

    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final tracks = <NeodymTrack>[];
    final seenIds = <String>{};

    void walk(dynamic node) {
      if (tracks.length >= limit) return;
      if (node is Map<String, dynamic>) {
        final panel = node['playlistPanelVideoRenderer'];
        if (panel is Map<String, dynamic>) {
          final vid = panel['videoId']?.toString().trim() ?? '';
          final title = _joinRuns(panel['title']);
          if (isYouTubeVideoId(vid) && title.isNotEmpty && seenIds.add(vid)) {
            final isExplicit = _hasExplicitBadge(panel['badges']);
            if (!hideExplicit || !isExplicit) {
              final durText = _joinRuns(panel['lengthText']);
              final duration = _parseColonDuration(durText) ?? Duration.zero;
              final byline = _joinRuns(panel['shortBylineText']);
              final artist = byline
                  .split('•')
                  .first
                  .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
                  .trim();
              final thumb = _lastThumbUrl(
                panel['thumbnail']?['thumbnails'],
                width: 544,
                height: 544,
              );
              tracks.add(
                NeodymTrack.online(
                  sourceId: vid,
                  title: title,
                  artist: artist.isEmpty ? 'YouTube Music' : artist,
                  album: overrideAlbum ?? 'YouTube Music',
                  duration: duration,
                  artworkUrl:
                      overrideArtworkUrl ??
                      thumb ??
                      'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
                  isExplicit: isExplicit,
                  sourceProvider: 'youtube',
                  format: 'AAC',
                ),
              );
            }
          }
        }
        for (final v in node.values) {
          walk(v);
          if (tracks.length >= limit) return;
        }
      } else if (node is List) {
        for (final item in node) {
          walk(item);
          if (tracks.length >= limit) return;
        }
      }
    }

    walk(decoded);
    return tracks;
  }

  /// Fetches real YouTube Music New Releases (`FEmusic_new_releases_albums`)
  /// with search fallback for the Home `New releases` carousel.
  Future<List<OnlineCatalogItem>> _fetchNewReleasesCatalog({
    required String hl,
    required String gl,
  }) async {
    final hideExplicit = _playerPrefs?.hideExplicitContent ?? false;
    final decoded = await _postInnertube(
      'browse',
      {'browseId': 'FEmusic_new_releases_albums'},
      hl: hl,
      gl: gl,
      timeout: const Duration(seconds: 7),
    );
    final items = <OnlineCatalogItem>[];
    final seen = <String>{};

    if (decoded != null) {
      void walk(dynamic node) {
        if (items.length >= 14) return;
        if (node is Map<String, dynamic>) {
          final twoRow = node['musicTwoRowItemRenderer'];
          if (twoRow is Map<String, dynamic>) {
            final parsed = _parseTwoRowCatalogItem(
              twoRow,
              defaultKind: OnlineCatalogItemKind.album,
              hideExplicit: hideExplicit,
            );
            if (parsed != null && seen.add(parsed.id)) {
              items.add(parsed);
            }
          }
          for (final v in node.values) {
            walk(v);
            if (items.length >= 14) return;
          }
        } else if (node is List) {
          for (final entry in node) {
            walk(entry);
            if (items.length >= 14) return;
          }
        }
      }

      walk(decoded);
    }

    if (items.isNotEmpty) return items;

    // Fallback to new release song search wrapped as catalog items
    final fallback = await _searchYouTubeMusic(
      'new release albums singles $gl audio',
      limit: 10,
    ).catchError((_) => const <NeodymTrack>[]);
    return fallback
        .where((t) => t.sourceId != null)
        .map(
          (t) => OnlineCatalogItem(
            id: t.sourceId!,
            kind: OnlineCatalogItemKind.single,
            title: t.title,
            subtitle: t.artist,
            artworkUrl: t.artworkUrl,
            videoId: t.sourceId,
            artistName: t.artist,
            isExplicit: t.isExplicit,
          ),
        )
        .toList(growable: false);
  }

  /// Fetches real YouTube Music Community Playlists (`params: EgWKAQIoA...`)
  /// with actual titles, covers, and curator names for `Trending community playlists`.
  Future<List<OnlineCatalogItem>> _fetchCommunityPlaylistsCatalog({
    required String hl,
    required String gl,
  }) async {
    final isId = hl.toLowerCase().startsWith('id') || gl.toUpperCase() == 'ID';
    final query = isId
        ? 'playlist viral galau indo inggris mix'
        : 'trending community playlist top hits mix';
    return searchCommunityPlaylists(query, hl: hl, gl: gl, limit: 10);
  }

  /// Searches real YouTube Music Community & Viral Playlists for any [query]
  /// (used by both Home `Trending community playlists` and Neodym AI).
  Future<List<OnlineCatalogItem>> searchCommunityPlaylists(
    String query, {
    String hl = 'id',
    String gl = 'ID',
    int limit = 10,
  }) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return const [];
    final safeLimit = limit.clamp(1, 20);
    final decoded = await _postInnertube(
      'search',
      {
        'query': cleaned,
        'params': 'EgWKAQIoAWoKEAkQBRAKEAMQBA%3D%3D',
      },
      hl: hl,
      gl: gl,
      timeout: const Duration(seconds: 6),
    );
    if (decoded == null) return const [];

    final items = <OnlineCatalogItem>[];
    final seen = <String>{};

    void walk(dynamic node) {
      if (items.length >= safeLimit) return;
      if (node is Map<String, dynamic>) {
        final item = node['musicResponsiveListItemRenderer'];
        if (item is Map<String, dynamic>) {
          final browseId =
              item['navigationEndpoint']?['browseEndpoint']?['browseId']
                  ?.toString() ??
              '';
          if ((browseId.startsWith('VL') ||
                  browseId.startsWith('PL') ||
                  browseId.startsWith('RDCLAK')) &&
              seen.add(browseId)) {
            final flex = item['flexColumns'];
            var title = '';
            var sub = '';
            if (flex is List && flex.isNotEmpty) {
              title = _joinRuns(
                flex[0]?['musicResponsiveListItemFlexColumnRenderer']?['text'],
              );
              if (flex.length > 1) {
                sub = _joinRuns(
                  flex[1]?['musicResponsiveListItemFlexColumnRenderer']?['text'],
                );
              }
            }
            if (title.isNotEmpty) {
              final thumb = _lastThumbUrl(
                item['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
                    ?['thumbnails'],
                width: 544,
                height: 544,
              );
              final cleanSub = sub
                  .split('•')
                  .map((s) => s.trim())
                  .where(
                    (s) =>
                        s.isNotEmpty &&
                        s.toLowerCase() != 'playlist' &&
                        !s.toLowerCase().contains('views') &&
                        !s.toLowerCase().contains('ditonton'),
                  )
                  .join(' • ');
              items.add(
                OnlineCatalogItem(
                  id: browseId,
                  kind: OnlineCatalogItemKind.playlist,
                  title: title,
                  subtitle: cleanSub.isNotEmpty ? cleanSub : 'Playlist',
                  artworkUrl: thumb,
                  playlistId: browseId.startsWith('VL')
                      ? browseId.substring(2)
                      : browseId,
                  artistName: cleanSub.isNotEmpty ? cleanSub : 'Community',
                ),
              );
            }
          }
        }
        for (final v in node.values) {
          walk(v);
          if (items.length >= safeLimit) return;
        }
      } else if (node is List) {
        for (final entry in node) {
          walk(entry);
          if (items.length >= safeLimit) return;
        }
      }
    }

    walk(decoded);
    return items;
  }

  AudioQualityLevel _effectiveAudioQuality({required bool forOfflineDownload}) {
    final configured = _playerPrefs?.audioQuality ?? AudioQualityLevel.auto;
    if (configured != AudioQualityLevel.auto) return configured;
    final dataSaver = _playerPrefs?.effectiveDataSaver ?? false;
    if (dataSaver) {
      return AudioQualityLevel.low;
    }
    return forOfflineDownload
        ? AudioQualityLevel.high
        : AudioQualityLevel.normal;
  }

  /// Resolves a playable, 100% ad-free audio stream for ANY [NeodymTrack]
  /// (YT Music, Deezer, Apple Music, Spotify, or SoundCloud) inside a dedicated
  /// background [Isolate] via [UnifiedAudioResolver].
  Future<ResolvedAudioStream?> resolveTrackStream(
    NeodymTrack track, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) {
    final quality = _effectiveAudioQuality(
      forOfflineDownload: forOfflineDownload,
    );
    return audioResolver.resolveTrack(
      track,
      quality: quality,
      forceRefresh: forceRefresh,
      forOfflineDownload: forOfflineDownload,
    );
  }

  /// Resolves a specific 11-character YouTube [videoId] in a background isolate.
  Future<ResolvedAudioStream?> resolveAudioStream(
    String videoId, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) {
    final quality = _effectiveAudioQuality(
      forOfflineDownload: forOfflineDownload,
    );
    return audioResolver.resolveVideoId(
      videoId,
      quality: quality,
      forceRefresh: forceRefresh,
      forOfflineDownload: forOfflineDownload,
    );
  }

  /// Opens the raw audio byte stream for offline downloads with optional
  /// byte-range resume support ([rangeStart]).
  Stream<List<int>> openResolvedByteStream(
    ResolvedAudioStream resolved, {
    int rangeStart = 0,
  }) {
    return streamResolvedAudioBytes(
      resolved: resolved,
      httpClient: _http,
      rangeStart: rangeStart,
    );
  }

  /// Legacy helper retained for compatibility.
  Stream<List<int>> openByteStream(AudioOnlyStreamInfo info) =>
      _yt.videos.streamsClient.get(info);

  void dispose() {
    audioResolver.clearCache();
    _yt.close();
    _http.close();
  }
}
