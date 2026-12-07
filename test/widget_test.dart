import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/main.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/about_screen.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/screens/backup_restore_screen.dart';
import 'package:neodym/screens/content_settings_screen.dart';
import 'package:neodym/screens/equalizer_screen.dart';
import 'package:neodym/screens/history_screen.dart';
import 'package:neodym/screens/listen_together_screen.dart';
import 'package:neodym/screens/lyrics_translation_screen.dart';
import 'package:neodym/screens/neodym_ai_screen.dart';
import 'package:neodym/screens/online_collection_screen.dart';
import 'package:neodym/screens/player_audio_settings_screen.dart';
import 'package:neodym/screens/privacy_screen.dart';
import 'package:neodym/screens/storage_cache_screen.dart';
import 'package:neodym/screens/theme_appearance_screen.dart';
import 'package:neodym/services/backup_restore_service.dart';
import 'package:neodym/services/connectivity_service.dart';
import 'package:neodym/services/display_mode_service.dart';
import 'package:neodym/services/library_service.dart';
import 'package:neodym/services/listen_together_service.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/lyrics_service.dart';
import 'package:neodym/services/neodym_ai_service.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:neodym/services/network_image_cache_service.dart';
import 'package:neodym/services/offline_download_service.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/storage_cache_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/services/unified_online_search_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/audio_visualizer.dart';
import 'package:neodym/widgets/neodym_dynamic_island.dart';
import 'package:neodym/widgets/platform_logo.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLibraryService extends LibraryService {
  _FakeLibraryService({
    required this.permission,
    required this.result,
  });

  final AudioPermissionState permission;
  final LibraryScanResult result;

  @override
  Future<AudioPermissionState> checkPermissionStatus() async => permission;

  @override
  Future<AudioPermissionState> requestPermission() async => permission;

  @override
  Future<LibraryScanResult> scanLibrary({NeodymDatabase? database}) async =>
      result;
}

class _FakeOnlineMusicService extends OnlineMusicService {
  int homeFetchCalls = 0;
  int resolveCalls = 0;
  int searchCalls = 0;

  @override
  Future<RegionalHomeShelves> fetchRegionalHomeShelves({
    required String hl,
    required String gl,
  }) async {
    homeFetchCalls++;
    return RegionalHomeShelves(
      quickPicks: List.generate(
        6,
        (i) => NeodymTrack.online(
          sourceId: 'yt_qp_${gl}_$i',
          title: 'Online Hit ${i + 1}',
          artist: 'Global Artist ${i + 1}',
          duration: const Duration(minutes: 3, seconds: 20),
        ),
      ),
      trendingAndNewReleases: List.generate(
        4,
        (i) => NeodymTrack.online(
          sourceId: 'yt_trend_${gl}_$i',
          title: 'Trending Single ${i + 1}',
          artist: 'Chart Star ${i + 1}',
          duration: const Duration(minutes: 3, seconds: 5),
        ),
      ),
    );
  }

  @override
  Future<List<HomeDiscoveryShelf>> fetchExtendedHomeShelves({
    required String hl,
    required String gl,
    List<NeodymTrack> seedArtists = const [],
    List<SubscribedArtistRecord> subscribedArtists = const [],
  }) async {
    final isId = hl.toLowerCase().startsWith('id') || gl.toUpperCase() == 'ID';
    List<NeodymTrack> makeTracks(String prefix, String artist, int count) =>
        List.generate(
          count,
          (i) => NeodymTrack.online(
            sourceId: '${prefix}_$i',
            title: '$prefix Track ${i + 1}',
            artist: artist,
            duration: const Duration(minutes: 3, seconds: 35),
          ),
        );
    return [
      HomeDiscoveryShelf(
        id: 'vibe_cozy',
        eyebrow: isId ? 'TEMAN SANTAI PILIHANMU' : 'YOUR COZY COMPANION',
        title: 'Rain + Feels',
        kind: HomeShelfKind.squareCards,
        tracks: makeTracks('Cozy', 'Hindia', 4),
      ),
      HomeDiscoveryShelf(
        id: 'community_playlists',
        title: 'Trending community playlists',
        kind: HomeShelfKind.collagePlaylists,
        tracks: makeTracks('Community', 'Various Artists', 8),
      ),
      HomeDiscoveryShelf(
        id: 'similar_the_weeknd',
        eyebrow: isId ? 'SERUPA DENGAN' : 'SIMILAR TO',
        title: 'The Weeknd',
        kind: HomeShelfKind.similarArtist,
        tracks: makeTracks('WeekndMix', 'The Weeknd', 4),
      ),
      HomeDiscoveryShelf(
        id: 'all_time_hits',
        eyebrow: 'CERTIFIED CLASSICS',
        title: 'All Time Hits',
        kind: HomeShelfKind.squareCards,
        tracks: makeTracks('Classic', 'Pop Legends', 4),
      ),
      HomeDiscoveryShelf(
        id: 'covers_remixes',
        title: 'Covers and remixes',
        kind: HomeShelfKind.fourRowList,
        tracks: makeTracks('Slowed', 'Remix Studio', 4),
      ),
    ];
  }

  @override
  Future<List<NeodymTrack>> fetchMoodRecommendations(
    NeodymMood mood, {
    bool forceRefresh = false,
  }) async {
    homeFetchCalls++;
    return [
      NeodymTrack.online(
        sourceId: 'yt_${mood.key}_1',
        title: 'Drift Away (${mood.key})',
        artist: 'Neodym Online',
        duration: const Duration(minutes: 3, seconds: 45),
      ),
    ];
  }

  @override
  Future<List<NeodymTrack>> searchOnline(
    String query, {
    int limit = 50,
  }) async {
    searchCalls++;
    final lower = query.toLowerCase();
    if (lower.contains('mix audio')) {
      return List.generate(
        limit.clamp(1, 30),
        (i) => NeodymTrack.online(
          sourceId: 'yt_mix_${i + 100}',
          title: 'Related Mix ${i + 1}: $query',
          artist: 'Genre Artist ${i % 10}',
          duration: const Duration(minutes: 3, seconds: 50),
        ),
      );
    }
    if (lower.contains('denny caknan')) {
      return List.generate(
        limit.clamp(1, 36),
        (i) => NeodymTrack.online(
          sourceId: 'yt_dc_${i + 1}',
          title: 'Denny Caknan Hit ${i + 1}',
          artist: 'Denny Caknan',
          duration: const Duration(minutes: 4, seconds: 10),
        ),
      );
    }
    return [
      NeodymTrack.online(
        sourceId: 'yt_search_1',
        title: 'Stream Result: $query',
        artist: 'YouTube Music',
        duration: const Duration(minutes: 4, seconds: 2),
      ),
    ];
  }

  @override
  Future<List<OnlineCatalogItem>> searchCommunityPlaylists(
    String query, {
    String hl = 'id',
    String gl = 'ID',
    int limit = 10,
  }) async {
    return const [
      OnlineCatalogItem(
        id: 'VLPL_VIRAL_TIKTOK_INDO',
        kind: OnlineCatalogItemKind.playlist,
        title: 'Viral TikTok Indo Hits',
        subtitle: 'Neodym Community • 45 songs',
        playlistId: 'PL_VIRAL_TIKTOK_INDO',
        artistName: 'Neodym Community',
      ),
      OnlineCatalogItem(
        id: 'VLPL_GLOBAL_VIRAL',
        kind: OnlineCatalogItemKind.playlist,
        title: 'Global Viral Hits',
        subtitle: 'Trending Worldwide • 50 songs',
        playlistId: 'PL_GLOBAL_VIRAL',
        artistName: 'Trending Worldwide',
      ),
      OnlineCatalogItem(
        id: 'VLPL_CHILL_NIGHT',
        kind: OnlineCatalogItemKind.playlist,
        title: 'Chill Night Community Mix',
        subtitle: 'Late Night Vibes • 30 songs',
        playlistId: 'PL_CHILL_NIGHT',
        artistName: 'Late Night Vibes',
      ),
    ];
  }

  @override
  Future<List<OnlineCatalogItem>> searchOnlineArtists(
    String query, {
    int limit = 4,
  }) async {
    return [
      OnlineCatalogItem(
        id: 'UCERrDZ8oM0U_n9MphMKERcg',
        kind: OnlineCatalogItemKind.artist,
        title: query.trim().isEmpty ? 'Billie Eilish' : query.trim(),
        subtitle: '58.8M subscribers',
        artistName: query.trim().isEmpty ? 'Billie Eilish' : query.trim(),
        artistBrowseId: 'UCERrDZ8oM0U_n9MphMKERcg',
      ),
    ];
  }

  @override
  Future<OnlineArtistProfile> fetchArtistProfile({
    String? browseId,
    required String artistName,
    String? fallbackAvatarUrl,
    bool forceRefresh = false,
  }) async {
    final isBruno = artistName.toLowerCase().contains('bruno');
    final isSabrina = artistName.toLowerCase().contains('sabrina');
    final resolvedId =
        browseId != null && browseId.startsWith('UC')
        ? browseId
        : (isBruno
              ? 'UCoUM-UJ7bZLA83b66j54F5g'
              : (isSabrina
                    ? 'UCPKWE1H6xhxwPlqVMkged_w'
                    : 'UCERrDZ8oM0U_n9MphMKERcg'));
    return OnlineArtistProfile(
      browseId: resolvedId,
      name: artistName,
      subscriberCountText: isBruno ? '44.7M subscribers' : '58.8M subscribers',
      monthlyAudienceText:
          isBruno ? '584M monthly audience' : '336M monthly audience',
      description:
          '$artistName is a globally acclaimed singer, songwriter, and multi-GRAMMY award winning artist known for genre-defining vocals, studio craftsmanship, and record-breaking albums across the worldwide charts.',
      descriptionAttribution:
          'From Wikipedia (https://en.wikipedia.org/wiki/${artistName.replaceAll(' ', '_')}) under Creative Commons Attribution CC-BY-SA 3.0',
      radioPlaylistId: 'RDEM_TEST_$resolvedId',
      songsBrowseId: 'VLOLAK5uy_TEST_SONGS',
      topSongs: [
        NeodymTrack.online(
          sourceId: 'yt_top_${resolvedId}_1',
          title: isBruno ? 'Die With A Smile' : 'BIRDS OF A FEATHER',
          artist: artistName,
          duration: const Duration(minutes: 3, seconds: 31),
          isExplicit: false,
        ),
        NeodymTrack.online(
          sourceId: 'yt_top_${resolvedId}_2',
          title: isBruno ? 'APT.' : 'WILDFLOWER',
          artist: artistName,
          duration: const Duration(minutes: 4, seconds: 22),
          isExplicit: true,
        ),
      ],
      sections: [
        OnlineArtistSection(
          title: 'Albums',
          kind: OnlineArtistSectionKind.albums,
          moreBrowseId: 'MPAD_TEST_ALBUMS',
          items: [
            OnlineCatalogItem(
              id: 'MPREb_TEST_ALBUM_1',
              kind: OnlineCatalogItemKind.album,
              title: isBruno ? '24K Magic' : 'HIT ME HARD AND SOFT',
              subtitle: '2024',
              year: '2024',
              artistName: artistName,
              artistBrowseId: resolvedId,
              playlistId: 'OLAK5uy_TEST_ALBUM_1',
              isExplicit: true,
            ),
          ],
        ),
        OnlineArtistSection(
          title: 'Singles & EPs',
          kind: OnlineArtistSectionKind.singlesAndEps,
          items: [
            OnlineCatalogItem(
              id: 'MPREb_TEST_SINGLE_1',
              kind: OnlineCatalogItemKind.single,
              title: 'What Was I Made For?',
              subtitle: '2025',
              year: '2025',
              artistName: artistName,
              playlistId: 'OLAK5uy_TEST_SINGLE_1',
            ),
          ],
        ),
        OnlineArtistSection(
          title: 'Videos',
          kind: OnlineArtistSectionKind.videos,
          items: [
            OnlineCatalogItem(
              id: 'dQw4w9WgXcQ',
              kind: OnlineCatalogItemKind.video,
              title: 'Official Music Video',
              subtitle: '$artistName • 240M views',
              videoId: 'dQw4w9WgXcQ',
              artistName: artistName,
              isWidescreen: true,
            ),
          ],
        ),
        OnlineArtistSection(
          title: 'Live performances',
          kind: OnlineArtistSectionKind.livePerformances,
          items: [
            OnlineCatalogItem(
              id: 'jNQXAC9IVRw',
              kind: OnlineCatalogItemKind.video,
              title: 'Live Studio Session',
              subtitle: artistName,
              videoId: 'jNQXAC9IVRw',
              artistName: artistName,
              isWidescreen: true,
            ),
          ],
        ),
        OnlineArtistSection(
          title: 'Featured on',
          kind: OnlineArtistSectionKind.featuredOn,
          items: [
            OnlineCatalogItem(
              id: 'VLRDCLAK_TEST_1',
              kind: OnlineCatalogItemKind.playlist,
              title: 'Presenting $artistName',
              subtitle: 'Playlist',
              artistName: artistName,
              playlistId: 'RDCLAK_TEST_1',
            ),
          ],
        ),
        OnlineArtistSection(
          title: 'Playlists by $artistName',
          kind: OnlineArtistSectionKind.artistPlaylists,
          items: [
            OnlineCatalogItem(
              id: 'VLPL_TEST_1',
              kind: OnlineCatalogItemKind.playlist,
              title: '$artistName Official Mix',
              subtitle: 'Playlist',
              artistName: artistName,
              playlistId: 'PL_TEST_1',
            ),
          ],
        ),
        const OnlineArtistSection(
          title: 'Fans might also like',
          kind: OnlineArtistSectionKind.similarArtists,
          items: [
            OnlineCatalogItem(
              id: 'UCPKWE1H6xhxwPlqVMkged_w',
              kind: OnlineCatalogItemKind.artist,
              title: 'Sabrina Carpenter',
              subtitle: '14M subscribers',
              artistName: 'Sabrina Carpenter',
              artistBrowseId: 'UCPKWE1H6xhxwPlqVMkged_w',
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<OnlineCollectionDetail> fetchOnlineCollection({
    required String browseId,
    String? playlistId,
    String? fallbackTitle,
    String? fallbackArtist,
    String? fallbackArtworkUrl,
    OnlineCatalogItemKind kind = OnlineCatalogItemKind.album,
    bool forceRefresh = false,
  }) async {
    final title = fallbackTitle ?? 'HIT ME HARD AND SOFT';
    final artist = fallbackArtist ?? 'Billie Eilish';
    return OnlineCollectionDetail(
      browseId: browseId,
      playlistId: playlistId ?? 'OLAK5uy_TEST_ALBUM_1',
      kind: kind,
      title: title,
      artistName: artist,
      artistBrowseId: 'UCERrDZ8oM0U_n9MphMKERcg',
      year: '2024',
      isExplicit: true,
      tracks: [
        NeodymTrack.online(
          sourceId: 'yt_col_1',
          title: 'SKINNY',
          artist: artist,
          album: title,
          duration: const Duration(minutes: 3, seconds: 39),
        ),
        NeodymTrack.online(
          sourceId: 'yt_col_2',
          title: 'LUNCH',
          artist: artist,
          album: title,
          duration: const Duration(minutes: 2, seconds: 59),
          isExplicit: true,
        ),
      ],
    );
  }

  @override
  Future<List<NeodymTrack>> fetchPlaylistWatchTracks(
    String playlistId, {
    String? videoId,
    String? overrideAlbum,
    String? overrideArtworkUrl,
    int limit = 30,
  }) async {
    return [
      NeodymTrack.online(
        sourceId: 'yt_rad_1',
        title: 'Radio Essential 1',
        artist: 'Billie Eilish',
        album: overrideAlbum ?? 'Artist Radio',
        duration: const Duration(minutes: 3, seconds: 25),
      ),
      NeodymTrack.online(
        sourceId: 'yt_rad_2',
        title: 'Radio Essential 2',
        artist: 'The Weeknd',
        album: overrideAlbum ?? 'Artist Radio',
        duration: const Duration(minutes: 3, seconds: 45),
      ),
    ];
  }

  @override
  Future<ResolvedAudioStream?> resolveTrackStream(
    NeodymTrack track, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) async {
    resolveCalls++;
    return ResolvedAudioStream(
      uri: Uri.parse('https://cdn.example.com/audio/${track.sourceId}.m4a'),
      bitrateKbps: 256,
      codec: 'AAC',
      totalBytes: 131072,
      headers: kStandardBrowserAudioHeaders,
    );
  }

  @override
  Stream<List<int>> openResolvedByteStream(
    ResolvedAudioStream resolved, {
    int rangeStart = 0,
  }) async* {
    final data = Uint8List(131072);
    const ftypHeader = <int>[
      0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x4D, 0x34, 0x41, 0x20,
    ];
    data.setRange(0, ftypHeader.length, ftypHeader);
    for (var i = ftypHeader.length; i < data.length; i++) {
      data[i] = (i * 31) & 0xFF;
    }
    final start = rangeStart.clamp(0, data.length);
    final remaining = data.sublist(start);
    const chunkSize = 65536;
    for (var offset = 0; offset < remaining.length; offset += chunkSize) {
      final end = (offset + chunkSize).clamp(offset, remaining.length);
      yield remaining.sublist(offset, end);
    }
  }
}

class _FakeAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler
    implements NeodymAudioHandler {
  final BehaviorSubject<NeodymTrack?> _currentTrack =
      BehaviorSubject<NeodymTrack?>.seeded(null);
  final BehaviorSubject<bool> _playing = BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<bool> _shuffle = BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<NeodymRepeatMode> _repeat =
      BehaviorSubject<NeodymRepeatMode>.seeded(NeodymRepeatMode.off);
  final BehaviorSubject<PositionData> _position =
      BehaviorSubject<PositionData>.seeded(PositionData.zero);
  final BehaviorSubject<AudioOutputRoute> _outputRoute =
      BehaviorSubject<AudioOutputRoute>.seeded(AudioOutputRoute.defaultSpeaker);
  final BehaviorSubject<bool> _hiResDirect =
      BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<double> _speed = BehaviorSubject<double>.seeded(1.0);
  final BehaviorSubject<double> _pitch = BehaviorSubject<double>.seeded(1.0);
  final BehaviorSubject<double> _volume = BehaviorSubject<double>.seeded(0.8);

  final List<NeodymTrack> _queue = [];
  int? _index;

  @override
  Future<void> Function(NeodymTrack track)? onNotificationLikeToggle;

  @override
  VoidCallback? onQueueCompleted;

  @override
  Future<bool> Function(NeodymTrack track, Duration resumePosition)?
  onRecoverOnlineStream;

  @override
  Future<NeodymTrack?> Function(NeodymTrack track)? onResolveOnlineTrack;

  @override
  bool get isRecovering => false;

  @override
  void setStreamCacheDirectory(Directory? dir) {}

  @override
  void setShuffleVisualState(bool enabled) => _shuffle.add(enabled);

  @override
  Future<void> purgeStreamCacheForTrack(NeodymTrack track) async {}

  @override
  Future<void> reloadCurrentTrackAtPosition(
    NeodymTrack refreshedTrack,
    Duration position,
  ) async {
    final idx = _queue.indexWhere((t) => t.id == refreshedTrack.id);
    if (idx >= 0) {
      _queue[idx] = refreshedTrack;
      _index = idx;
    } else {
      _queue
        ..clear()
        ..add(refreshedTrack);
      _index = 0;
    }
    _currentTrack.add(refreshedTrack);
    _position.add(
      PositionData(
        position: position,
        bufferedPosition: position + const Duration(seconds: 30),
        duration: refreshedTrack.duration,
      ),
    );
    _playing.add(true);
  }

  @override
  void registerResolvedStream(int trackId, ResolvedAudioStream resolved) {}

  @override
  void registerStreamHeaders(int trackId, Map<String, String> headers) {}

  @override
  int? get androidAudioSessionId => 0;

  @override
  List<NeodymTrack> get activeQueue => List.unmodifiable(_queue);

  @override
  int? get currentIndex => _index;

  @override
  NeodymRepeatMode get currentRepeatMode => _repeat.value;

  @override
  NeodymTrack? get currentTrack => _currentTrack.value;

  @override
  Stream<NeodymTrack?> get currentTrackStream => _currentTrack.stream;

  @override
  AudioOutputRoute get currentOutputRoute => _outputRoute.value;

  @override
  Stream<AudioOutputRoute> get outputRouteStream => _outputRoute.stream;

  @override
  bool get isHiResDirectMode => _hiResDirect.value;

  @override
  Stream<bool> get hiResDirectModeStream => _hiResDirect.stream;

  @override
  double get playbackSpeed => _speed.value;

  @override
  Stream<double> get playbackSpeedStream => _speed.stream;

  @override
  double get playbackPitch => _pitch.value;

  @override
  Stream<double> get playbackPitchStream => _pitch.stream;

  @override
  double get currentVolume => _volume.value;

  @override
  Stream<double> get volumeStream => _volume.stream;

  @override
  bool get isPlaying => _playing.value;

  @override
  bool get isShuffleEnabled => _shuffle.value;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Stream<PositionData> get positionDataStream => _position.stream;

  @override
  Stream<NeodymRepeatMode> get repeatModeStream => _repeat.stream;

  @override
  Stream<bool> get shuffleEnabledStream => _shuffle.stream;

  @override
  void setCurrentTrackLiked(bool liked) {}

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    _speed.add(speed.clamp(0.5, 2.0));
  }

  @override
  Future<void> setPlaybackPitch(double pitch) async {
    _pitch.add(pitch.clamp(0.5, 2.0));
  }

  @override
  Future<void> setMediaVolume(double volume) async {
    _volume.add(volume.clamp(0.0, 1.0));
  }

  @override
  Future<double> syncSystemVolume() async => _volume.value;

  @override
  Future<bool> openSystemEqualizer() async => false;

  @override
  Future<void> applyPlayerPreferences({
    required bool skipSilence,
    required bool audioNormalization,
    required double loudnessTargetDb,
    required bool pauseWhenMuted,
    required bool resumeOnBluetoothConnect,
    required bool autoSkipOnError,
    bool stopMusicOnTaskRemoval = false,
    bool crossfadeEnabled = false,
    int crossfadeSeconds = 4,
    bool enableVarispeed = true,
  }) async {}

  @override
  Future<void> seekRelative(Duration delta) async {
    final current = _position.value;
    final totalMs = current.duration.inMilliseconds;
    final nextMs = (current.position.inMilliseconds + delta.inMilliseconds)
        .clamp(0, totalMs > 0 ? totalMs : 86400000);
    _position.add(
      PositionData(
        position: Duration(milliseconds: nextMs),
        bufferedPosition: current.bufferedPosition,
        duration: current.duration,
      ),
    );
  }

  @override
  Future<void> applyDspSettings({
    required bool hiResDirectMode,
    required List<double> eqBandGains,
    required double bassBoost,
    required double reverb,
    required double virtualizer,
  }) async {
    _hiResDirect.add(hiResDirectMode);
  }

  @override
  void updateCurrentTrackMetadata(NeodymTrack enriched) {
    _currentTrack.add(enriched);
  }

  @override
  Future<void> setQueueAndPlay(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    _queue
      ..clear()
      ..addAll(tracks);
    _index = initialIndex;
    _currentTrack.add(tracks[initialIndex]);
    _position.add(
      PositionData(
        position: const Duration(seconds: 19),
        bufferedPosition: const Duration(seconds: 60),
        duration: tracks[initialIndex].duration,
      ),
    );
    _playing.add(autoPlay);
  }

  @override
  Future<void> playNext(NeodymTrack track) async {
    _queue.add(track);
  }

  @override
  Future<void> appendTrackToQueue(NeodymTrack track) async {
    _queue.add(track);
  }

  @override
  Future<void> togglePlayPause() async => _playing.add(!_playing.value);

  @override
  Future<void> toggleShuffle() async => _shuffle.add(!_shuffle.value);

  @override
  Future<void> cycleRepeatMode() async {
    final next = switch (_repeat.value) {
      NeodymRepeatMode.off => NeodymRepeatMode.all,
      NeodymRepeatMode.all => NeodymRepeatMode.one,
      NeodymRepeatMode.one => NeodymRepeatMode.off,
    };
    _repeat.add(next);
  }

  @override
  Future<void> disposeHandler() async {
    await _currentTrack.close();
    await _playing.close();
    await _shuffle.close();
    await _repeat.close();
    await _position.close();
    await _outputRoute.close();
    await _hiResDirect.close();
    await _speed.close();
    await _pitch.close();
    await _volume.close();
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('High-Performance Glass defaults glassBlurEnabled to false & caches metadata', () async {
    final theme = NeodymThemeController();
    await theme.load();
    expect(theme.settings.glassBlurEnabled, isFalse);

    final db = NeodymDatabase(inMemoryFallback: true);
    await db.init();
    await db.saveLocalMetadataBatch({
      '/music/track.flac': const AudioTechInfo(
        codec: 'FLAC',
        bitDepth: 24,
        sampleRateHz: 192000,
      ),
    });
    final cached = await db.getAllLocalMetadataCache();
    expect(cached['/music/track.flac']?.isHiRes, isTrue);
    expect(cached['/music/track.flac']?.technicalSummary, '24-bit / 192kHz • FLAC');
  });

  test('LocaleController (System Default & World Languages), DisplayMode & StorageCache persist preferences', () async {
    expect(LocaleController.worldLanguages.first.code, LocaleController.systemCode);
    expect(LocaleController.supportedLocales.length, greaterThanOrEqualTo(16));

    final localeController = LocaleController();
    await localeController.load();
    expect(localeController.isSystemDefault, isTrue);
    expect(localeController.explicitLocale, isNull);

    await localeController.setLanguageCode('ja');
    final reloadedJa = LocaleController();
    await reloadedJa.load();
    expect(reloadedJa.selectedCode, 'ja');
    expect(reloadedJa.explicitLocale, const Locale('ja'));

    await reloadedJa.setLocale(const Locale('id'));
    final reloadedId = LocaleController();
    await reloadedId.load();
    expect(reloadedId.locale, const Locale('id'));

    localeController.dispose();
    reloadedJa.dispose();
    reloadedId.dispose();

    final cache = StorageCacheService(disableDiskIo: true);
    await cache.initialize();
    await cache.setMaxAudioCacheMb(2048);
    await cache.setAudioCacheEnabled(false);

    final reloadedCache = StorageCacheService(disableDiskIo: true);
    await reloadedCache.initialize();
    expect(reloadedCache.maxAudioCacheMb, 2048);
    expect(reloadedCache.audioCacheEnabled, isFalse);
  });

  testWidgets(
    'New Now Playing screen, Song Options DraggableSheet, Sleep Timer & Version 1.0.0 work seamlessly',
    (WidgetTester tester) async {
      const sampleTracks = [
        NeodymTrack(
          id: 1,
          title: 'Neon Horizon',
          artist: 'Neodym Studio',
          album: 'Midnight Pulse',
          albumId: 10,
          duration: Duration(minutes: 3, seconds: 28),
          uri: 'file:///storage/emulated/0/Music/HiRes/neon_horizon.flac',
          filePath: '/storage/emulated/0/Music/HiRes/neon_horizon.flac',
          format: 'FLAC',
          dateAdded: 200,
          techInfo: AudioTechInfo(
            codec: 'FLAC',
            bitDepth: 24,
            sampleRateHz: 96000,
          ),
        ),
      ];

      final fakeLibrary = _FakeLibraryService(
        permission: AudioPermissionState.granted,
        result: LibraryScanResult(
          songs: sampleTracks,
          albums: LibraryService.groupAlbums(sampleTracks),
          folders: LibraryService.groupFolders(sampleTracks),
          playlists: const [],
        ),
      );

      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: fakeLibrary,
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
      );

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // Play the local Hi-Res track from Library
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neon Horizon'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Tap Floating Mini-Player to open the redesigned Now Playing screen
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.tap(find.text('Neon Horizon').last);
      await tester.pumpAndSettle();

      // Verify redesigned Now Playing elements
      expect(find.text('NOW PLAYING'), findsOneWidget);
      expect(find.text('HI-RES LOSSLESS'), findsOneWidget);
      expect(find.text('0:19'), findsOneWidget);
      expect(find.text('-3:09'), findsOneWidget);
      expect(find.text('Lyrics'), findsOneWidget);
      expect(find.text('Queue'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Sleep Timer'), findsOneWidget);

      // Test Sleep Timer shortcut
      await tester.tap(find.text('Sleep Timer'));
      await tester.pumpAndSettle();
      expect(find.text('15 min'), findsOneWidget);
      expect(find.text('30 min'), findsOneWidget);
      expect(find.text('45 min'), findsOneWidget);
      expect(find.text('60 min'), findsOneWidget);
      await tester.tap(find.text('15 min'));
      await tester.pumpAndSettle();
      expect(controller.sleepTimerRemaining.value, isNotNull);
      controller.cancelSleepTimer();

      // Open `⋮` Song Options DraggableScrollableSheet
      await tester.tap(find.byTooltip('Track Options'));
      await tester.pumpAndSettle();

      expect(find.text('Start Radio'), findsOneWidget);
      expect(find.text('Copy Link'), findsOneWidget);
      expect(find.text('Share Song Card'), findsOneWidget);

      // Mock clipboard for Copy Link (in top Quick Actions grid)
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText =
                  (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.tap(find.text('Copy Link'));
      await tester.pumpAndSettle();
      expect(copiedText, isNotNull);

      // Re-open `⋮` Song Options and scroll to verify Menu Groups 1 & 2
      await tester.tap(find.byTooltip('Track Options'));
      await tester.pumpAndSettle();

      final sheetScrollable = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Pin to Speed Dial'),
        220,
        scrollable: sheetScrollable,
      );
      await tester.ensureVisible(find.text('Pin to Speed Dial'));
      await tester.pumpAndSettle();
      expect(find.text('View Artist'), findsOneWidget);
      expect(find.text('Pin to Speed Dial'), findsOneWidget);

      // Pin to Speed Dial and verify (toggles in-place inside open sheet)
      await tester.tap(find.text('Pin to Speed Dial'));
      await tester.pumpAndSettle();
      expect(controller.isPinnedToSpeedDial(1), isTrue);

      // Verify Group 2 items exist when scrolling further down
      await tester.scrollUntilVisible(
        find.text('Advanced'),
        220,
        scrollable: sheetScrollable,
      );
      await tester.ensureVisible(find.text('Advanced'));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Equalizer'), findsOneWidget);
      expect(find.text('System Equalizer'), findsOneWidget);
      expect(find.text('Advanced'), findsOneWidget);

      controller.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  test(
    'LyricsService parses synced LRC timestamps, binary-searches active line & caches offline',
    () async {
      const sampleLrc = '''
[ar:Neodym Studio]
[ti:Neon Horizon]
[00:12.50]First glowing line
[00:19.00]Active chorus at nineteen seconds
[00:28.75]Third skyline verse
''';
      final parsed = LyricsService.parseLrcText(sampleLrc);
      expect(parsed.isSynced, isTrue);
      expect(parsed.syncedLines.length, 3);
      expect(parsed.syncedLines[0].timestamp, const Duration(milliseconds: 12500));
      expect(parsed.activeIndexAt(const Duration(seconds: 5)), -1);
      expect(parsed.activeIndexAt(const Duration(seconds: 19)), 1);
      expect(parsed.activeIndexAt(const Duration(seconds: 35)), 2);

      final plain = LyricsService.parseLyrics(
        plainRaw: 'Static line one\nStatic line two',
      );
      expect(plain.isSynced, isFalse);
      expect(plain.plainLines.length, 2);

      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      const track = NeodymTrack(
        id: 77,
        title: 'Neon Horizon',
        artist: 'Neodym Studio',
        album: 'Midnight Pulse',
        albumId: 10,
        duration: Duration(minutes: 3, seconds: 28),
        uri: '',
        filePath: '',
        format: 'FLAC',
      );
      final key = LyricsService.buildCacheKey(track);
      await db.saveCachedLyrics(
        CachedLyricsRecord(
          cacheKey: key,
          syncedLyrics: sampleLrc,
          source: 'lrclib',
          updatedAtMs: 1000,
        ),
      );

      final service = LyricsService(database: db);
      final fromCache = await service.getLyricsForTrack(track);
      expect(fromCache.isSynced, isTrue);
      expect(fromCache.source, LyricsSource.cached);
      expect(fromCache.syncedLines[1].text, 'Active chorus at nineteen seconds');
      service.dispose();
    },
  );

  testWidgets(
    'Synced Lyrics Share Card & Listen Together Host/Guest sync + EN/ID UI work seamlessly',
    (WidgetTester tester) async {
      final bus = StreamController<String>.broadcast(sync: true);
      addTearDown(bus.close);

      Future<ListenTogetherTransport> memoryTransportFactory(
        Uri uri,
        String code, {
        required bool isHost,
      }) async {
        return _InMemoryBroadcastTransport(bus);
      }

      const sampleTrack = NeodymTrack(
        id: 1,
        title: 'Neon Horizon',
        artist: 'Neodym Studio',
        album: 'Midnight Pulse',
        albumId: 10,
        duration: Duration(minutes: 3, seconds: 28),
        uri: 'file:///storage/emulated/0/Music/HiRes/neon_horizon.flac',
        filePath: '/storage/emulated/0/Music/HiRes/neon_horizon.flac',
        format: 'FLAC',
        techInfo: AudioTechInfo(
          codec: 'FLAC',
          bitDepth: 24,
          sampleRateHz: 96000,
        ),
      );

      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      await db.saveCachedLyrics(
        CachedLyricsRecord(
          cacheKey: LyricsService.buildCacheKey(sampleTrack),
          syncedLyrics:
              '[00:10.00]Drifting past the crystal sky\n[00:18.50]Pulse of neodymium light\n[00:26.00]Echoes in the midnight glass',
          source: 'lrclib',
          updatedAtMs: 2000,
        ),
      );

      final fakeLibrary = _FakeLibraryService(
        permission: AudioPermissionState.granted,
        result: LibraryScanResult(
          songs: const [sampleTrack],
          albums: LibraryService.groupAlbums(const [sampleTrack]),
          folders: LibraryService.groupFolders(const [sampleTrack]),
          playlists: const [],
        ),
      );

      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final hostLt = ListenTogetherService(
        transportFactory: memoryTransportFactory,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: fakeLibrary,
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        listenTogetherService: hostLt,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // Start playback & open Now Playing -> Lyrics
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neon Horizon'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.tap(find.text('Neon Horizon').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lyrics'));
      await tester.pumpAndSettle();

      expect(find.text('Pulse of neodymium light'), findsOneWidget);
      expect(find.text('Share Lyrics'), findsOneWidget);

      // Select 2 lyric lines and send to Share Song Card
      await tester.tap(find.text('Share Lyrics'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Drifting past the crystal sky'));
      await tester.pump();
      await tester.tap(find.text('Pulse of neodymium light'));
      await tester.pumpAndSettle();
      expect(find.text('Share Card (2)'), findsOneWidget);

      await tester.tap(find.text('Share Card (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Copy Share Card'), findsOneWidget);

      // Dismiss Share Card dialog & Synced Lyrics sheet
      Navigator.of(tester.element(find.text('Copy Share Card'))).pop();
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Pulse of neodymium light'))).pop();
      await tester.pumpAndSettle();

      // Open Listen Together from Now Playing `⋮` menu
      await tester.tap(find.byTooltip('Track Options'));
      await tester.pumpAndSettle();
      expect(find.text('Listen Together'), findsOneWidget);
      await tester.tap(find.text('Listen Together'));
      await tester.pumpAndSettle();

      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Create Room'), findsOneWidget);

      // Host creates a room -> gets 6-char code & Connected state
      await tester.tap(find.text('Create Room'));
      await tester.pumpAndSettle();
      expect(find.text('Connected'), findsOneWidget);
      expect(hostLt.sessionCode.length, 6);

      // Verify Guest joining over WebSocket transport & auto-approval toggle
      await hostLt.setAutoApproveJoins(true);
      final guestLt = ListenTogetherService(
        transportFactory: memoryTransportFactory,
      );
      await guestLt.initialize();
      await guestLt.setUsername('FriendGuest');
      final joined = await guestLt.joinRoom(hostLt.sessionCode);
      expect(joined, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(hostLt.participants.any((p) => p.username == 'FriendGuest'), isTrue);

      // Open Listen Together Settings & verify EN -> ID localization switch
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();

      expect(find.text('Blocked users'), findsOneWidget);
      expect(find.text('No blocked users'), findsOneWidget);
      expect(find.text('Auto-approve join requests'), findsOneWidget);
      expect(find.text('Sync host volume'), findsOneWidget);
      expect(find.text('View logs'), findsOneWidget);

      await localeController.setLocale(const Locale('id'));
      await tester.pumpAndSettle();
      expect(find.text('Pengguna yang diblokir'), findsOneWidget);
      expect(find.text('Tidak ada pengguna yang diblokir'), findsOneWidget);
      expect(find.text('Sinkronkan volume host'), findsOneWidget);

      await guestLt.leaveRoom();
      await hostLt.leaveRoom();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      guestLt.dispose();
      controller.dispose();
      hostLt.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  test(
    'UI Styles (4 modes), PlayerPreferences, Apple Music parser & ZIP/JSON Backup Restore work seamlessly',
    () async {
      // 1. All 4 UI Styles resolve cleanly (including pure #000000 AMOLED)
      final amoled = NeodymPalette.resolve(
        const NeodymThemeSettings(uiStyle: NeodymUiStyle.amoledPureBlack),
      );
      expect(amoled.backgroundMid, Colors.black);
      expect(amoled.glassBlurEnabled, isFalse);

      final tonal = NeodymPalette.resolve(
        const NeodymThemeSettings(uiStyle: NeodymUiStyle.materialTonal),
        adaptivePrimary: const Color(0xFF00E5FF),
      );
      expect(tonal.uiStyle, NeodymUiStyle.materialTonal);
      expect(tonal.glassBlurEnabled, isFalse);

      final minimalist = NeodymPalette.resolve(
        const NeodymThemeSettings(uiStyle: NeodymUiStyle.cleanMinimalist),
      );
      expect(minimalist.uiStyle, NeodymUiStyle.cleanMinimalist);

      // 2. Apple Music & Spotify external URL detection + HTML JSON-LD parser
      expect(
        OnlineMusicService.isAppleMusicLink(
          'https://music.apple.com/us/playlist/midnight-drive/pl.u-12345',
        ),
        isTrue,
      );
      expect(
        OnlineMusicService.isSpotifyLink(
          'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
        ),
        isTrue,
      );

      const sampleAppleHtml = '''
      <html><head>
      <meta property="og:image" content="https://example.com/cover.jpg" />
      <script type="application/ld+json">
      {
        "@type": "MusicPlaylist",
        "name": "Midnight Drive",
        "track": [
          {"@type": "MusicRecording", "name": "Starlight", "byArtist": {"name": "Neodym Studio"}},
          {"@type": "MusicRecording", "name": "Velocity", "byArtist": "Neodym"}
        ]
      }
      </script>
      </head></html>
      ''';
      final parsedApple = OnlineMusicService.parseAppleMusicHtmlMetadata(
        sampleAppleHtml,
      );
      expect(parsedApple, isNotNull);
      expect(parsedApple!.title, 'Midnight Drive');
      expect(parsedApple.entries.length, 2);
      expect(parsedApple.entries.first.title, 'Starlight');
      expect(parsedApple.entries.first.artist, 'Neodym Studio');

      // 3. PlayerPreferences persistence
      final prefs = PlayerPreferencesService();
      await prefs.initialize(startAlarmTicker: false);
      await prefs.setAudioQuality(AudioQualityLevel.highestOpus);
      await prefs.setCrossfadeEnabled(true);
      await prefs.setCrossfadeSeconds(7);
      await prefs.setAddToPlaylistAtTop(true);
      await prefs.setContentCountry('ID');

      final reloadedPrefs = PlayerPreferencesService();
      await reloadedPrefs.initialize(startAlarmTicker: false);
      expect(reloadedPrefs.audioQuality, AudioQualityLevel.highestOpus);
      expect(reloadedPrefs.crossfadeEnabled, isTrue);
      expect(reloadedPrefs.crossfadeSeconds, 7);
      expect(reloadedPrefs.addToPlaylistAtTop, isTrue);
      expect(reloadedPrefs.effectiveContentCountryCode, 'ID');
      prefs.dispose();
      reloadedPrefs.dispose();

      // 4. Backup & Restore ZIP round-trip
      final db1 = NeodymDatabase(inMemoryFallback: true);
      final audio1 = _FakeAudioHandler();
      final theme1 = NeodymThemeController();
      await theme1.load();
      await theme1.setUiStyle(NeodymUiStyle.amoledPureBlack);
      final storage1 = StorageCacheService(disableDiskIo: true);
      await storage1.initialize();
      final online1 = _FakeOnlineMusicService();

      final ctrl1 = NeodymController(
        audioHandler: audio1,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: const LibraryScanResult(
            songs: [],
            albums: [],
            folders: [],
            playlists: [],
          ),
        ),
        database: db1,
        themeController: theme1,
        onlineMusicService: online1,
        storageCacheService: storage1,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await ctrl1.initialize();

      final onlineTrack = NeodymTrack.online(
        sourceId: 'yt_backup_1',
        title: 'Backup Song',
        artist: 'Nanda_18',
        duration: const Duration(minutes: 3),
      );
      await ctrl1.toggleFavorite(onlineTrack);
      await ctrl1.createPlaylist('Roadtrip', initial: [onlineTrack]);

      const backupService = BackupRestoreService();
      final zipBytes = await backupService.encodeBackupBytes(
        ctrl1,
        asZip: true,
      );
      expect(zipBytes.length, greaterThan(40));

      // Restore into a brand-new empty database
      final db2 = NeodymDatabase(inMemoryFallback: true);
      final audio2 = _FakeAudioHandler();
      final theme2 = NeodymThemeController();
      await theme2.load();
      final storage2 = StorageCacheService(disableDiskIo: true);
      await storage2.initialize();
      final online2 = _FakeOnlineMusicService();
      final ctrl2 = NeodymController(
        audioHandler: audio2,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: const LibraryScanResult(
            songs: [],
            albums: [],
            folders: [],
            playlists: [],
          ),
        ),
        database: db2,
        themeController: theme2,
        onlineMusicService: online2,
        storageCacheService: storage2,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await ctrl2.initialize();

      final summary = await backupService.restoreFromBytes(
        rawBytes: zipBytes,
        controller: ctrl2,
      );
      expect(summary, isNotNull);
      expect(summary!.playlistsCount, 1);
      expect(summary.likedSongsCount, 1);
      expect(ctrl2.customPlaylists.first.name, 'Roadtrip');
      expect(theme2.settings.uiStyle, NeodymUiStyle.amoledPureBlack);

      ctrl1.dispose();
      ctrl2.dispose();
      theme1.dispose();
      theme2.dispose();
      online1.dispose();
      online2.dispose();
      await audio1.disposeHandler();
      await audio2.disposeHandler();
    },
  );

  testWidgets(
    'Dynamic Island expands/collapses, obeys On/Off toggle & Arabic RTL renders cleanly',
    (WidgetTester tester) async {
      const sampleTrack = NeodymTrack(
        id: 5,
        title: 'Crystal Pulse',
        artist: 'Neodym Studio',
        album: 'Liquid Sky',
        albumId: 9,
        duration: Duration(minutes: 3, seconds: 10),
        uri: 'file:///storage/emulated/0/Music/crystal.flac',
        filePath: '/storage/emulated/0/Music/crystal.flac',
        format: 'FLAC',
      );
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult(
            songs: const [sampleTrack],
            albums: LibraryService.groupAlbums(const [sampleTrack]),
            folders: LibraryService.groupFolders(const [sampleTrack]),
            playlists: const [],
          ),
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.playTracks(const [sampleTrack], initialIndex: 0);

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Dynamic Island is visible at top by default when music plays
      final islandFinder = find.byType(NeodymDynamicIsland);
      expect(islandFinder, findsOneWidget);
      await tester.tap(
        find.descendant(
          of: islandFinder,
          matching: find.text('Crystal Pulse'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);

      // Turn Dynamic Island OFF -> capsule hides completely
      await themeController.setDynamicIslandEnabled(false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsNothing);

      // Switch to Arabic -> verifies RTL TextDirection without any crash
      await localeController.setLanguageCode('ar');
      await tester.pump(const Duration(milliseconds: 200));
      final dir = Directionality.of(tester.element(find.byType(Scaffold).first));
      expect(dir, TextDirection.rtl);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Full Audit: 320x640 compact viewport zero-overflow, WCAG contrast & Progressive Seek work in EN/ID',
    (WidgetTester tester) async {
      // 1. WCAG luminance-aware onPrimary check across light & dark accents
      final cyanPalette = NeodymPalette.resolve(
        const NeodymThemeSettings(),
        adaptivePrimary: const Color(0xFF00F0FF),
      );
      expect(cyanPalette.onPrimary, const Color(0xFF06080E));
      final deepVioletPalette = NeodymPalette.resolve(
        const NeodymThemeSettings(adaptiveAlbumGlow: true),
        adaptivePrimary: const Color(0xFF3F1D8A),
      );
      expect(deepVioletPalette.onPrimary, Colors.white);

      // 2. Compact 320x640 phone screen layout audit
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const sampleTrack = NeodymTrack(
        id: 42,
        title: 'Extremely Long Hi-Res Symphonic Track Title For Compact Screens',
        artist: 'Nanda_18 Orchestral Ensemble',
        album: 'Liquid Glass Master Edition',
        albumId: 12,
        duration: Duration(minutes: 4, seconds: 15),
        uri: 'file:///storage/emulated/0/Music/master.flac',
        filePath: '/storage/emulated/0/Music/master.flac',
        format: 'FLAC',
        techInfo: AudioTechInfo(
          codec: 'FLAC',
          bitDepth: 24,
          sampleRateHz: 192000,
        ),
      );

      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      await themeController.setDynamicIslandEnabled(true);
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult(
            songs: const [sampleTrack],
            albums: LibraryService.groupAlbums(const [sampleTrack]),
            folders: LibraryService.groupFolders(const [sampleTrack]),
            playlists: const [],
          ),
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.playerPrefs.setProgressiveSeek(true);
      await controller.playTracks(const [sampleTrack], initialIndex: 0);

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final homeErr = tester.takeException();
      expect(
        homeErr,
        isNull,
        reason: homeErr is FlutterError
            ? homeErr.toStringDeep()
            : homeErr?.toString(),
      );

      // Open Now Playing on 320x640 and test Progressive Seek (+5s / -5s)
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.tap(
        find.text(
          'Extremely Long Hi-Res Symphonic Track Title For Compact Screens',
        ).last,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final npErr = tester.takeException();
      expect(
        npErr,
        isNull,
        reason: npErr is FlutterError ? npErr.toStringDeep() : npErr?.toString(),
      );
      expect(find.text('+5s'), findsOneWidget);
      expect(find.text('-5s'), findsOneWidget);

      await tester.tap(find.text('+5s'));
      await tester.pump();
      expect(find.text('0:24'), findsOneWidget);

      // Dismiss Now Playing
      Navigator.of(tester.element(find.text('+5s'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      // Push every major Settings & Feature screen at 320x640 in EN & ID
      final navContext = tester.element(find.byType(Scaffold).first);
      final screens = <Widget>[
        EqualizerScreen(controller: controller),
        StorageCacheScreen(controller: controller),
        const AboutNeodymScreen(),
        ListenTogetherScreen(controller: controller),
        ListenTogetherLogsScreen(service: controller.listenTogetherService),
        const ThemeAppearanceScreen(),
        PlayerAudioSettingsScreen(controller: controller),
        ContentSettingsScreen(controller: controller),
        BackupRestoreScreen(controller: controller),
      ];

      for (final locale in const [Locale('en'), Locale('id')]) {
        await localeController.setLocale(locale);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        for (final screen in screens) {
          Navigator.of(navContext).push(
            MaterialPageRoute<void>(builder: (_) => screen),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
          final screenErr = tester.takeException();
          expect(
            screenErr,
            isNull,
            reason:
                '${screen.runtimeType} overflowed or threw on 320x640 (${locale.languageCode}): ${screenErr is FlutterError ? screenErr.toStringDeep() : screenErr}',
          );
          if (screen is AboutNeodymScreen) {
            expect(find.textContaining('Nanda_18'), findsWidgets);
          }
          Navigator.of(navContext).pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }
      }

      // Cycle all 4 UI Theme Styles on 320x640 without errors
      for (final style in NeodymUiStyle.values) {
        await themeController.setUiStyle(style);
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Settings relocation (Language in Content, Support Developer in About only), Online Search filter, MQTT framing & MP3 Lyrics cleaning',
    (WidgetTester tester) async {
      // 1. MQTT 3.1.1 split-chunk framing round-trip for Listen Together Cloud Relay
      final topic = 'neodym/lt/v1/AB12CD';
      const jsonPayload = '{"proto":"neodym_lt_v1","room":"AB12CD","type":"state_sync"}';
      final rawPacket = MqttOverWssTransport.encodePublish(topic, jsonPayload);
      final parser = MqttFrameParser();
      // Feed packet split across 2 arbitrary chunks to verify incremental framing
      final splitAt = rawPacket.length ~/ 2;
      expect(parser.addBytes(rawPacket.sublist(0, splitAt)), isEmpty);
      final decoded = parser.addBytes(rawPacket.sublist(splitAt));
      expect(decoded.length, 1);
      expect(
        MqttOverWssTransport.decodePublishPayload(decoded.first),
        jsonPayload,
      );

      // 2. Noisy local MP3 filename cleaning for LRCLIB lyrics fallback
      final candidates = LyricsService.cleanSearchCandidates(
        '1 ATAU 2 - Difarina Indra Adella ft Fendik Adella - OM ADELLA.mp3',
        'Henny Adella',
      );
      expect(candidates, contains('1 ATAU 2 Difarina Indra Adella'));
      expect(candidates, contains('1 ATAU 2'));

      // 3. Online search results stay visible even if hiResOnly was toggled ON,
      //    and Settings tab no longer contains Language or Support Developer
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: const LibraryScanResult(
            songs: [],
            albums: [],
            folders: [],
            playlists: [],
          ),
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      controller.setHiResOnly(true);
      controller.setSearchSourceFilter(SearchSourceFilter.online);
      final foundCount = await controller.submitOnlineSearch('Hindia');
      expect(foundCount, 1);
      expect(controller.filteredSongs.length, 1);
      expect(controller.filteredSongs.first.title, 'Stream Result: Hindia');

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // Open main Settings tab -> Language & Support Developer must NOT be on main Settings
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Language / Bahasa'), findsNothing);
      expect(find.text('Support Developer'), findsNothing);
      expect(find.text('Support via Saweria'), findsNothing);

      // Scroll down to open Content -> Language / Bahasa IS inside Content
      final settingsList = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Content'),
        160,
        scrollable: settingsList,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Content')),
        alignment: 0.35,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Content'));
      await tester.pumpAndSettle();
      expect(find.text('Language / Bahasa'), findsOneWidget);

      // Go back and open About Neodym -> Support Developer & Saweria ARE inside About
      Navigator.of(tester.element(find.text('Language / Bahasa'))).pop();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('About Neodym'),
        160,
        scrollable: settingsList,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('About Neodym')),
        alignment: 0.35,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('About Neodym'));
      await tester.pumpAndSettle();
      final aboutScroll = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Support via Saweria'),
        220,
        scrollable: aboutScroll,
      );
      expect(find.text('Support via Saweria'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Strict Local vs Online separation, YouTube Music Home Online Mode, Cache & Offline Mode auto-switch',
    (WidgetTester tester) async {
      const localTrack = NeodymTrack(
        id: 101,
        title: 'Device Master Track',
        artist: 'Local Hi-Res Artist',
        album: 'Phone Storage FLAC',
        albumId: 5,
        duration: Duration(minutes: 4, seconds: 10),
        uri: 'file:///storage/emulated/0/Music/device_master.flac',
        filePath: '/storage/emulated/0/Music/device_master.flac',
        format: 'FLAC',
        techInfo: AudioTechInfo(
          codec: 'FLAC',
          bitDepth: 24,
          sampleRateHz: 96000,
        ),
      );

      final connectivity = ConnectivityService(
        initialOnline: true,
        listenToPlatform: false,
      );
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult(
            songs: const [localTrack],
            albums: LibraryService.groupAlbums(const [localTrack]),
            folders: LibraryService.groupFolders(const [localTrack]),
            playlists: const [],
          ),
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);

      // 1. Verify Home Online Feed loaded & cached in SharedPreferences
      expect(controller.quickPicks.length, 6);
      expect(controller.trendingReleases.length, 4);
      expect(fakeOnline.homeFetchCalls, 1);

      // Re-selecting same mood hits cache without extra network call!
      await controller.selectMood(NeodymMood.all);
      expect(fakeOnline.homeFetchCalls, 1);

      // 2. Verify strict Search separation: Online mode NEVER includes local device track
      controller.setSearchTabMode(SearchTabMode.online);
      await controller.submitOnlineSearch('Device Master');
      expect(
        controller.onlineSearchTracks.any((t) => !t.isOnline),
        isFalse,
      );
      expect(
        controller.onlineSearchTracks.any((t) => t.title == 'Device Master Track'),
        isFalse,
      );

      // Switching Search to Device mode shows ONLY local device files (no online tracks)
      controller.setSearchTabMode(SearchTabMode.device);
      expect(controller.deviceSearchTracks.length, 1);
      expect(controller.deviceSearchTracks.first.title, 'Device Master Track');
      expect(controller.deviceSearchTracks.every((t) => !t.isOnline), isTrue);

      // Library Songs strictly contains physical local tracks independent of search query
      expect(controller.libraryDeviceSongs.length, 1);
      expect(controller.libraryDeviceSongs.first.title, 'Device Master Track');

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // 3. Online Home Tab shows Mood Chips (All..Focus), Quick Picks + Play All, & Trending
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Relax'), findsOneWidget);
      expect(find.text('Feel Good'), findsOneWidget);
      expect(find.text('Quick Picks'), findsOneWidget);
      expect(find.text('Play All'), findsWidgets);
      expect(find.text('Online Hit 1'), findsOneWidget);
      expect(find.text('Trending & New Releases'), findsOneWidget);
      expect(find.text('Trending Single 1'), findsOneWidget);

      // 4. Switch to Offline Mode in real time -> Home switches cleanly to Device Music
      connectivity.setOnlineForTest(false);
      await tester.pumpAndSettle();
      expect(find.text('Offline Mode — Showing Device Music'), findsOneWidget);
      expect(find.text('Liked Songs'), findsOneWidget);
      expect(find.text('Recently Added'), findsOneWidget);
      expect(find.text('Most Played'), findsOneWidget);
      expect(find.text('Device Master Track'), findsOneWidget);
      expect(find.text('Trending & New Releases'), findsNothing);

      // 5. Verify dedicated Search tab (Online vs Device toggle + 5 platform chips)
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Device'), findsOneWidget);
      await tester.tap(find.text('Online'));
      await tester.pumpAndSettle();
      expect(find.text('YT Music'), findsOneWidget);
      expect(find.text('Spotify'), findsOneWidget);
      expect(find.text('Apple Music'), findsOneWidget);
      expect(find.text('Deezer'), findsOneWidget);
      expect(find.text('SoundCloud'), findsOneWidget);

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('Songs'), findsOneWidget);
      expect(find.text('Albums'), findsOneWidget);
      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('Playlists'), findsOneWidget);
      expect(find.text('Downloaded'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    '5-Platform Search parsers, Sunset Terracotta live theme switch, Offline Download & Start Radio work seamlessly',
    (WidgetTester tester) async {
      // 1. Verify "Auralys Terracotta" is completely replaced by "Sunset Terracotta"
      expect(
        NeodymThemePreset.values.any((p) => p.label.contains('Auralys')),
        isFalse,
      );
      expect(
        NeodymThemePreset.terracottaSunset.label,
        'Sunset Terracotta',
      );

      // 2. Verify Deezer, Apple Music, and SoundCloud JSON parsers
      final deezerTracks = UnifiedOnlineSearchService.parseDeezerJson({
        'data': [
          {
            'id': 998877,
            'title': 'Midnight Neon',
            'duration': 214,
            'explicit_lyrics': false,
            'preview': 'https://cdns-preview.dzcdn.net/stream/sample.mp3',
            'artist': {'name': 'Synth Horizon'},
            'album': {
              'title': 'Cyber Dreams',
              'cover_xl': 'https://e-cdns-images.dzcdn.net/images/cover/xl.jpg',
            },
          },
        ],
      });
      expect(deezerTracks.length, 1);
      expect(deezerTracks.first.sourceProvider, 'deezer');
      expect(deezerTracks.first.qualityBadgeLabel, 'DEEZER');
      expect(
        deezerTracks.first.previewUrl,
        'https://cdns-preview.dzcdn.net/stream/sample.mp3',
      );
      expect(
        deezerTracks.first.artworkUrl,
        'https://e-cdns-images.dzcdn.net/images/cover/xl.jpg',
      );

      final appleTracks = UnifiedOnlineSearchService.parseAppleMusicJson({
        'results': [
          {
            'trackId': 445566,
            'trackName': 'Crystal Echoes',
            'artistName': 'Nova Pulse',
            'collectionName': 'Aurora EP',
            'trackTimeMillis': 198000,
            'trackExplicitness': 'notExplicit',
            'previewUrl': 'https://audio-ssl.itunes.apple.com/sample.m4a',
            'artworkUrl100': 'https://is1-ssl.mzstatic.com/image/100x100bb.jpg',
          },
        ],
      });
      expect(appleTracks.length, 1);
      expect(appleTracks.first.sourceProvider, 'apple_music');
      expect(appleTracks.first.qualityBadgeLabel, 'APPLE MUSIC');
      expect(
        appleTracks.first.artworkUrl,
        'https://is1-ssl.mzstatic.com/image/600x600bb.jpg',
      );

      final scTracks = UnifiedOnlineSearchService.parseSoundCloudV2Json({
        'collection': [
          {
            'id': 776655,
            'title': 'Sunset Bassline (VIP)',
            'duration': 240000,
            'artwork_url': 'https://i1.sndcdn.com/artworks-abc-large.jpg',
            'user': {'username': 'DJ Neodym'},
          },
        ],
      });
      expect(scTracks.length, 1);
      expect(scTracks.first.sourceProvider, 'soundcloud');
      expect(scTracks.first.qualityBadgeLabel, 'SOUNDCLOUD');

      // 3. Verify Offline Download writes to offline_music/ & appears in Library > Downloaded
      final tempOfflineRoot = Directory.systemTemp.createTempSync(
        'neodym_offline_test_',
      );
      addTearDown(() {
        if (tempOfflineRoot.existsSync()) {
          tempOfflineRoot.deleteSync(recursive: true);
        }
      });

      final connectivity = ConnectivityService(
        initialOnline: true,
        listenToPlatform: false,
      );
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(
        disableDiskIo: true,
        customOfflineDir: tempOfflineRoot,
      );
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      final downloadedOk = await tester.runAsync(
        () => controller.downloadTrackOffline(deezerTracks.first),
      );
      expect(downloadedOk, isTrue);
      expect(controller.offlineDownloads.length, 1);
      expect(controller.offlineDownloads.first.title, 'Midnight Neon');
      expect(
        File(controller.offlineDownloads.first.offlineFilePath!).existsSync(),
        isTrue,
      );

      // 4. Verify Start Radio builds a 15+ related song queue
      // Note: _FakeOnlineMusicService returns 12 YT mix tracks; add 5 local artist tracks to exceed 15
      final radioCount = await controller.startRadioForTrack(
        NeodymTrack.online(
          sourceId: 'dz_seed_1',
          title: 'Midnight Neon',
          artist: 'Synth Horizon',
          duration: const Duration(minutes: 3, seconds: 34),
          sourceProvider: 'deezer',
        ),
      );
      expect(radioCount, greaterThanOrEqualTo(15));
      expect(controller.activeSourceName, 'Radio • Midnight Neon');

      // 5. Verify live UI Style & Sunset Terracotta Color Preset reactivity in UI
      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Settings'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Tap AMOLED Pure Black -> MaterialApp scaffoldBackgroundColor immediately becomes #000000
      await tester.tap(find.text('AMOLED Pure Black'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(themeController.settings.uiStyle, NeodymUiStyle.amoledPureBlack);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!
            .scaffoldBackgroundColor,
        Colors.black,
      );

      // Scroll to Sunset Terracotta & tap -> primary color immediately updates & persists
      final themeScroll11 = find.descendant(
        of: find.byType(ThemeAppearanceScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Sunset Terracotta'),
        220,
        scrollable: themeScroll11,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Sunset Terracotta')),
        alignment: 0.35,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Sunset Terracotta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        themeController.settings.preset,
        NeodymThemePreset.terracottaSunset,
      );
      expect(
        themeController.palette.primary,
        NeodymThemePreset.terracottaSunset.primary,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  test(
    'OnlineAudioResolver, NeodymChunkedRangeAudioSource (206 chunks), _isLoadingStream lock & Deezer preview rescue work cleanly',
    () async {
      // 1. Test NeodymChunkedRangeAudioSource against a real local loopback HTTP 206 server
      //    rejecting open-ended GET with 403 (exact behavior of YouTube googlevideo.com)
      final payload = Uint8List.fromList(
        List<int>.generate(1200 * 1024, (i) => i % 251), // 1.2 MB (> 2 chunks)
      );
      var rangeRequestsSeen = 0;
      var sawBrowserUa = false;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((req) async {
        final ua = req.headers.value(HttpHeaders.userAgentHeader) ?? '';
        if (ua.startsWith('Mozilla/5.0')) sawBrowserUa = true;
        final range = req.headers.value(HttpHeaders.rangeHeader);
        final match = range == null
            ? null
            : RegExp(r'^bytes=(\d+)-(\d+)$').firstMatch(range);
        if (match == null) {
          req.response.statusCode = HttpStatus.forbidden;
          await req.response.close();
          return;
        }
        rangeRequestsSeen++;
        final start = int.parse(match.group(1)!);
        final end = int.parse(match.group(2)!).clamp(start, payload.length - 1);
        final slice = payload.sublist(start, end + 1);
        req.response.statusCode = HttpStatus.partialContent;
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'audio/mp4');
        req.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/${payload.length}',
        );
        req.response.contentLength = slice.length;
        req.response.add(slice);
        await req.response.close();
      });

      final chunkedSource = NeodymChunkedRangeAudioSource(
        uri: Uri.http(
          '${server.address.address}:${server.port}',
          '/videoplayback',
        ),
        totalBytes: payload.length,
        contentType: 'audio/mp4',
        headers: kStandardBrowserAudioHeaders,
      );

      final collected = <int>[];
      await HttpOverrides.runWithHttpOverrides(() async {
        final response = await chunkedSource.request(0, payload.length);
        expect(response.sourceLength, payload.length);
        expect(response.contentLength, payload.length);
        expect(response.offset, 0);
        expect(response.contentType, 'audio/mp4');
        expect(response.rangeRequestsSupported, isTrue);
        await for (final part in response.stream) {
          collected.addAll(part);
        }
      }, _PassThroughHttpOverrides());

      expect(collected.length, payload.length);
      expect(collected, payload);
      expect(rangeRequestsSeen, greaterThanOrEqualTo(3)); // 512KB + 512KB + remainder
      expect(sawBrowserUa, isTrue);

      // 2. Test OnlineAudioResolver immediate Deezer preview emergency fallback
      final deezerTrack = NeodymTrack.online(
        sourceId: 'dz_999123',
        title: 'Beat It',
        artist: 'Michael Jackson',
        duration: const Duration(minutes: 4, seconds: 18),
        sourceProvider: 'deezer',
        previewUrl: 'https://cdns-preview.dzcdn.net/stream/beat_it.mp3',
      );
      final preview = OnlineAudioResolver.buildImmediatePreviewFallback(
        deezerTrack,
      );
      expect(preview, isNotNull);
      expect(preview!.isPreviewFallback, isTrue);
      expect(preview.requiresChunkedRange, isFalse);
      expect(preview.codec, 'MP3');
      expect(preview.contentType, 'audio/mpeg');
      expect(preview.headers['User-Agent'], startsWith('Mozilla/5.0'));

      // 3. Test NeodymController _isLoadingStream lock + automatic Deezer preview rescue
      //    when ExoPlayer setQueueAndPlay fails on the primary stream
      expect(kStandardBrowserAudioHeaders['Accept-Encoding'], 'identity');
      SharedPreferences.setMockInitialValues({});
      final slowOnline = _SlowFailPrimaryOnlineService();
      final flakyHandler = _FailFirstOnlineAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final cacheService = StorageCacheService(disableDiskIo: true);
      await cacheService.initialize();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );
      final controller = NeodymController(
        audioHandler: flakyHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: const LibraryScanResult(
            songs: [],
            albums: [],
            folders: [],
            playlists: [],
          ),
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: slowOnline,
        storageCacheService: cacheService,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      // Rapid double-tap on the same track must NOT invoke resolveTrackStream twice
      final firstPlay = controller.playTracks([deezerTrack]);
      final duplicateTap = controller.playTracks([deezerTrack]);
      expect(await duplicateTap, isTrue);
      slowOnline.release();
      final result = await firstPlay;

      expect(result, isTrue);
      expect(slowOnline.resolveCount, 1);
      expect(controller.isLoadingStream, isFalse);
      expect(controller.isResolvingStreamNotifier.value, isFalse);
      // Primary failed in ExoPlayer -> automatically rescued via Deezer preview MP3!
      expect(controller.lastPlaybackUsedPreviewFallback, isTrue);
      expect(
        flakyHandler.currentTrack?.uri,
        'https://cdns-preview.dzcdn.net/stream/beat_it.mp3',
      );

      // 4. Test 1x smart mid-track recovery refreshes URL and reloads at 01:02
      expect(flakyHandler.onRecoverOnlineStream, isNotNull);
      final recovered = await flakyHandler.onRecoverOnlineStream!(
        deezerTrack,
        const Duration(seconds: 62),
      );
      expect(recovered, isTrue);
      expect(slowOnline.resolveCount, 2);
      expect(
        flakyHandler.currentTrack?.uri,
        'https://broken.googlevideo.com/stream.m4a',
      );
      expect(
        (await flakyHandler.positionDataStream.first).position,
        const Duration(seconds: 62),
      );

      // 5. Test OfflineDownloadService header/size validation & Airplane Mode playback
      final offlineTestDir = Directory.systemTemp.createTempSync(
        'neodym_dl_verify_',
      );
      addTearDown(() {
        if (offlineTestDir.existsSync()) {
          offlineTestDir.deleteSync(recursive: true);
        }
      });

      final htmlFake = File('${offlineTestDir.path}/bad.m4a')
        ..writeAsStringSync('<!DOCTYPE html><html><body>403 Forbidden</body></html>');
      expect(await OfflineDownloadService.hasValidAudioHeader(htmlFake), isFalse);

      final tinyService = _TinyCorruptOnlineService();
      final dlService = OfflineDownloadService();
      final tinyRes = await dlService.downloadTrack(
        track: deezerTrack,
        onlineService: tinyService,
        targetDir: offlineTestDir,
      );
      expect(tinyRes, isNull);
      dlService.dispose();
      tinyService.dispose();

      // Valid >100 KB download succeeds and plays immediately offline with 0 network calls
      final offlineCache = StorageCacheService(
        disableDiskIo: true,
        customOfflineDir: offlineTestDir,
      );
      await offlineCache.initialize();
      final offlineOnline = _FakeOnlineMusicService();
      final offlineHandler = _FakeAudioHandler();
      final offlineConnectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );
      final offlineController = NeodymController(
        audioHandler: offlineHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: offlineOnline,
        storageCacheService: offlineCache,
        connectivityService: offlineConnectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await offlineController.initialize();

      final savedOk = await offlineController.downloadTrackOffline(deezerTrack);
      expect(savedOk, isTrue);
      expect(offlineController.offlineDownloads.length, 1);
      final savedTrack = offlineController.offlineDownloads.first;
      expect(
        File(savedTrack.offlineFilePath!).lengthSync(),
        greaterThan(OfflineDownloadService.minValidAudioBytes),
      );

      // Switch to Airplane Mode -> playing downloaded track makes 0 new resolveCalls!
      final callsBeforeOfflinePlay = offlineOnline.resolveCalls;
      offlineConnectivity.setOnlineForTest(false);
      final playedOffline = await offlineController.playTracks([savedTrack]);
      expect(playedOffline, isTrue);
      expect(offlineOnline.resolveCalls, callsBeforeOfflinePlay);
      expect(offlineHandler.currentTrack?.filePath, savedTrack.offlineFilePath);
      expect(offlineHandler.isPlaying, isTrue);

      offlineController.dispose();
      offlineConnectivity.dispose();
      offlineOnline.dispose();
      await offlineHandler.disposeHandler();

      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      slowOnline.dispose();
      await flakyHandler.disposeHandler();
    },
  );

  testWidgets(
    'Home Listen Together header button, 35-track Playlist Play All/Shuffle full queue (zero auto-download) & Now Playing Visualizer',
    (WidgetTester tester) async {
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        initialOnline: true,
        listenToPlatform: false,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);

      // 1. Build a 35-song imported Spotify playlist
      final importedTracks = List.generate(
        35,
        (i) => NeodymTrack.online(
          sourceId: 'sp_import_$i',
          title: 'Imported Track ${i + 1}',
          artist: 'Playlist Artist ${i + 1}',
          album: 'Spotify Mix 35',
          duration: const Duration(minutes: 3, seconds: 30),
          sourceProvider: 'spotify',
        ),
      );
      final playlist = await controller.createPlaylist(
        'Spotify Mix 35',
        initial: importedTracks,
      );
      expect(playlist.tracks.length, 35);

      // 2. "Putar Semua" (shuffle: false) syncs ALL 35 songs in normal order,
      //    resolves ONLY the 1st track on demand, and NEVER auto-downloads!
      final playAllOk = await controller.playTracks(
        playlist.tracks,
        initialIndex: 0,
        shuffle: false,
        sourceName: playlist.name,
      );
      expect(playAllOk, isTrue);
      expect(audioHandler.activeQueue.length, 35);
      expect(audioHandler.activeQueue.first.title, 'Imported Track 1');
      expect(audioHandler.activeQueue.last.title, 'Imported Track 35');
      expect(audioHandler.isShuffleEnabled, isFalse);
      expect(fakeOnline.resolveCalls, 1);
      expect(controller.offlineDownloads, isEmpty);

      // 3. "Acak" (shuffle: true) syncs ALL 35 songs in shuffled order,
      //    sets shuffle ON, resolves ONLY track 0, and NEVER auto-downloads!
      final shuffleOk = await controller.playTracks(
        playlist.tracks,
        shuffle: true,
        sourceName: playlist.name,
      );
      expect(shuffleOk, isTrue);
      expect(audioHandler.activeQueue.length, 35);
      expect(audioHandler.isShuffleEnabled, isTrue);
      expect(fakeOnline.resolveCalls, 2);
      expect(controller.offlineDownloads, isEmpty);

      // 4. Verify Home Header has Listen Together icon (no header Search icon)
      //    and tapping it navigates straight to ListenTogetherScreen.
      await audioHandler.togglePlayPause(); // Pause before opening widgets for pumpAndSettle
      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Listen Together'), findsOneWidget);
      expect(find.byIcon(Icons.group_rounded), findsOneWidget);
      expect(find.byTooltip('Search'), findsNothing);

      await tester.tap(find.byTooltip('Listen Together'));
      await tester.pumpAndSettle();
      expect(find.byType(ListenTogetherScreen), findsOneWidget);

      // Return to Home
      Navigator.of(
        tester.element(find.byType(ListenTogetherScreen)),
      ).pop();
      await tester.pumpAndSettle();

      // 5. Open Now Playing -> verify Visualizer renders & reacts to all 3 styles
      //    AND Queue modal displays all 35 tracks!
      await tester.tap(find.text(audioHandler.currentTrack!.title).last);
      await tester.pumpAndSettle();

      expect(find.byType(NeodymAudioVisualizer), findsOneWidget);
      expect(
        tester
            .widget<NeodymAudioVisualizer>(find.byType(NeodymAudioVisualizer))
            .style,
        VisualizerStyle.glowingWave,
      );

      await themeController.setVisualizerStyle(VisualizerStyle.spectrumBars);
      await tester.pump();
      expect(
        tester
            .widget<NeodymAudioVisualizer>(find.byType(NeodymAudioVisualizer))
            .style,
        VisualizerStyle.spectrumBars,
      );

      await themeController.setVisualizerStyle(VisualizerStyle.circularPulse);
      await tester.pump();
      expect(
        tester
            .widget<NeodymAudioVisualizer>(find.byType(NeodymAudioVisualizer))
            .style,
        VisualizerStyle.circularPulse,
      );

      // Open Queue sheet & verify all 35 tracks are listed
      await tester.tap(find.text('Queue'));
      await tester.pumpAndSettle();
      expect(find.text('35 tracks'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'v1.0.2 YT Music Modern multi-theme UI, uncapped search (>30 hits) & 1-song search genre AutoMix queue',
    (WidgetTester tester) async {
      expect(AboutNeodymScreen.fallbackVersion, '1.0.2');
      expect(
        const NeodymThemeSettings().uiStyle,
        NeodymUiStyle.ytMusicModern,
      );

      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      expect(themeController.settings.uiStyle, NeodymUiStyle.ytMusicModern);

      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        initialOnline: true,
        listenToPlatform: false,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);

      // 1. Uncapped online search returns all 36 relevant songs (no 12-item cap)
      final foundCount = await controller.submitOnlineSearch('denny caknan');
      expect(foundCount, greaterThanOrEqualTo(30));
      expect(controller.onlineSearchTracks.length, greaterThanOrEqualTo(30));

      // 2. Playing 1 tapped Search song starts ONLY that song at index 0 and
      //    populates a randomized genre-relevant Up Next AutoMix queue in background
      //    with zero auto-downloads.
      final firstResult = controller.onlineSearchTracks.first;
      final ok = await controller.playSearchTrackWithAutoMix(firstResult);
      expect(ok, isTrue);
      expect(audioHandler.activeQueue.first.id, firstResult.id);

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      expect(audioHandler.activeQueue.length, greaterThanOrEqualTo(15));
      expect(controller.activeSourceName, 'AutoMix • ${firstResult.title}');
      expect(controller.offlineDownloads, isEmpty);

      // 3. Render Home, Moods & Genres grid, and cycle all 5 UI styles cleanly
      await audioHandler.togglePlayPause();
      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      for (final style in NeodymUiStyle.values) {
        await themeController.setUiStyle(style);
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'v1.0.2 Thumbnail-Color Adaptive Album Glow (online tracks) & Video-Exact Home shelves (Speed Dial Dice, 36 Genres, Collage & Similar To)',
    (WidgetTester tester) async {
      // 1. Verify RGBA extractor ignores pure-black letterbox bars & extracts icy blue
      final rgba = Uint8List(48 * 48 * 4);
      for (var y = 0; y < 48; y++) {
        for (var x = 0; x < 48; x++) {
          final off = (y * 48 + x) * 4;
          if (y < 8 || y >= 40) {
            // Simulated YouTube black letterbox bars
            rgba[off] = 0;
            rgba[off + 1] = 0;
            rgba[off + 2] = 0;
            rgba[off + 3] = 255;
          } else {
            // Icy blue thumbnail (like "Hate Me" in reference video)
            rgba[off] = 56;
            rgba[off + 1] = 178;
            rgba[off + 2] = 235;
            rgba[off + 3] = 255;
          }
        }
      }
      final extracted = NeodymThemeController.extractColorsFromRgba(rgba);
      expect(extracted, isNotNull);
      expect(extracted!.$1.b, greaterThan(extracted.$1.r));

      // 2. Verify Adaptive Album Glow defaults ON and reacts to an ONLINE track's thumbnail
      final themeController = NeodymThemeController();
      await themeController.load();
      expect(themeController.settings.adaptiveAlbumGlow, isTrue);

      final onlineTrack = NeodymTrack.online(
        sourceId: 'yt_hate_me_1',
        title: 'Hate Me',
        artist: 'Ellie Goulding',
        duration: const Duration(minutes: 3, seconds: 6),
        artworkUrl: 'https://i.ytimg.com/vi/UZwi9SHgzGY/hqdefault.jpg',
      );
      await themeController.updateAdaptiveGlowFromTrack(
        onlineTrack,
        overrideRgbaPixels: rgba,
      );
      expect(themeController.activeThumbnailColor, isNotNull);
      expect(
        themeController.palette.primary.b,
        greaterThan(themeController.palette.primary.r),
      );

      // 3. Verify Video-Exact Home shelves render cleanly with Speed Dial + Dice tile,
      //    expanded moods, 36-genre carousel, Collage playlists & SIMILAR TO artist shelf
      final audioHandler = _FakeAudioHandler();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        initialOnline: true,
        listenToPlatform: false,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: NeodymDatabase(inMemoryFallback: true),
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);
      await controller.refreshExtendedHomeShelves(force: true);
      expect(controller.homeExtraShelves.length, 5);

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // Speed dial + Random Mix dice tile right at the top of Home
      expect(find.text('Speed dial'), findsOneWidget);
      expect(find.byTooltip('Random Mix'), findsOneWidget);
      expect(find.text('Sad'), findsOneWidget);
      expect(find.text('Romance'), findsOneWidget);

      // Scroll down to verify Moods & Genres 36-item carousel & extended shelves
      final homeScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Moods & Genres'),
        300,
        scrollable: homeScroll,
      );
      expect(find.text('Moods & Genres'), findsOneWidget);
      expect(find.text('Chill'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Trending community playlists'),
        300,
        scrollable: homeScroll,
      );
      expect(find.text('Trending community playlists'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('SIMILAR TO'),
        300,
        scrollable: homeScroll,
      );
      expect(find.text('SIMILAR TO'), findsOneWidget);
      expect(find.text('The Weeknd'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Covers and remixes'),
        300,
        scrollable: homeScroll,
      );
      expect(find.text('Covers and remixes'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Also verify zero overflow on compact 320x640 viewport with extended Home shelves!
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'v1.0.2 Artist Profile Screen (Subscribe, Radio, Expandable About, Copy Link, Discography -> OnlineCollectionScreen, Similar Artists, & Speed Dial Artist Tile)',
    (WidgetTester tester) async {
      // Intercept Clipboard.setData so we can verify the exact copied channel URL
      String? copiedClipboardText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map?;
            copiedClipboardText = args?['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final db = NeodymDatabase(inMemoryFallback: true);
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        initialOnline: true,
        listenToPlatform: false,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);
      await controller.refreshExtendedHomeShelves(force: true);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Speed dial includes circular Artist tile ("The Weeknd") alongside tracks + Dice
      expect(find.text('Speed dial'), findsOneWidget);
      expect(find.byTooltip('Random Mix'), findsOneWidget);

      // 2. Scroll to SIMILAR TO -> The Weeknd and tap header to open ArtistDetailScreen
      final homeScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('SIMILAR TO'),
        300,
        scrollable: homeScroll,
      );
      await tester.tap(find.text('SIMILAR TO'));
      await tester.pumpAndSettle();

      expect(find.byType(ArtistDetailScreen), findsOneWidget);
      expect(find.text('ARTIST'), findsOneWidget);
      expect(find.text('58.8M subscribers'), findsOneWidget);
      expect(find.text('336M monthly audience'), findsOneWidget);

      Future<void> centerAndTap(Finder finder) async {
        ScaffoldMessenger.of(
          tester.element(find.byType(Scaffold).last),
        ).clearSnackBars();
        await tester.pump();
        await Scrollable.ensureVisible(
          tester.element(finder.first),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        await tester.tap(finder.first);
        await tester.pumpAndSettle();
      }

      // 3. Subscribe toggles & persists in SQLite + Backup/Restore export
      expect(find.text('Subscribe'), findsOneWidget);
      await centerAndTap(find.text('Subscribe'));
      expect(find.text('Subscribed'), findsOneWidget);
      expect(controller.subscribedArtists.length, 1);

      final exported = await db.exportAllData();
      expect((exported['subscribedArtists'] as List).length, 1);
      final restoredDb = NeodymDatabase(inMemoryFallback: true);
      await restoredDb.restoreAllData(exported);
      expect((await restoredDb.getSubscribedArtists()).length, 1);

      // 4. Expandable About bio ("Show more" -> "Show less" + Wikipedia credit)
      await centerAndTap(find.text('Show more'));
      expect(find.text('Show less'), findsOneWidget);
      expect(find.textContaining('From Wikipedia'), findsOneWidget);
      await centerAndTap(find.text('Show less'));
      expect(find.text('Show more'), findsOneWidget);

      // 5. Copy Link copies exact https://music.youtube.com/channel/UC... URL
      await tester.tap(find.byIcon(Icons.link_rounded));
      await tester.pumpAndSettle();
      expect(
        copiedClipboardText,
        'https://music.youtube.com/channel/UCERrDZ8oM0U_n9MphMKERcg',
      );
      ScaffoldMessenger.of(
        tester.element(find.byType(Scaffold).last),
      ).clearSnackBars();
      await tester.pump();

      // 6. Scroll through Albums -> open OnlineCollectionScreen -> Save to Library
      final artistScroll = find.descendant(
        of: find.byType(ArtistDetailScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      ).first;
      await tester.scrollUntilVisible(
        find.text('HIT ME HARD AND SOFT'),
        220,
        scrollable: artistScroll,
      );
      expect(find.text('Albums'), findsOneWidget);
      await centerAndTap(find.text('HIT ME HARD AND SOFT'));
      expect(find.byType(OnlineCollectionScreen), findsOneWidget);
      expect(find.text('SKINNY'), findsOneWidget);
      expect(find.text('LUNCH'), findsOneWidget);

      await centerAndTap(find.text('Save'));
      expect(find.text('Saved'), findsOneWidget);

      // Return to ArtistDetailScreen
      Navigator.of(
        tester.element(find.byType(OnlineCollectionScreen)),
      ).pop();
      await tester.pumpAndSettle();

      // 7. Scroll down to Fans might also like -> tap Sabrina Carpenter -> pushes new ArtistDetailScreen
      await tester.scrollUntilVisible(
        find.text('Sabrina Carpenter'),
        220,
        scrollable: artistScroll,
      );
      expect(find.text('Fans might also like'), findsOneWidget);
      await centerAndTap(find.text('Sabrina Carpenter'));
      expect(find.text('Sabrina Carpenter'), findsWidgets);

      // Start Artist Radio on Sabrina Carpenter's profile
      await centerAndTap(find.text('Radio'));
      expect(audioHandler.activeQueue.length, greaterThanOrEqualTo(2));
      await audioHandler.togglePlayPause();

      // 8. Verify zero overflow on compact 320x640 viewport
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Phase 2: HistoryScreen date buckets & Local filter, ListeningStatsScreen, PrivacyScreen (pause/clear history & FLAG_SECURE), AI Lyrics Translation & Android Auto',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Capture native audio_system MethodChannel calls (FLAG_SECURE, supported links)
      final secureCalls = <bool>[];
      const audioSystemChannel = MethodChannel('com.neodym.neodym/audio_system');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioSystemChannel, (call) async {
            if (call.method == 'setSecureScreen') {
              final args = call.arguments as Map<dynamic, dynamic>?;
              secureCalls.add(args?['enabled'] == true);
              return true;
            }
            if (call.method == 'openSupportedLinksSettings') {
              return false;
            }
            if (call.method == 'consumeInitialLink') {
              return null;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(audioSystemChannel, null);
      });

      SharedPreferences.setMockInitialValues({});
      final localFlacTrack = const NeodymTrack(
        id: 7001,
        title: 'Local Studio Master',
        artist: 'Bruno Mars',
        album: 'Silk Sonic Hi-Res',
        albumId: 71,
        duration: Duration(minutes: 3, seconds: 42),
        uri: 'file:///storage/emulated/0/Music/local_master.flac',
        filePath: '/storage/emulated/0/Music/local_master.flac',
        format: 'FLAC',
        techInfo: AudioTechInfo(
          codec: 'FLAC',
          bitDepth: 24,
          sampleRateHz: 96000,
        ),
      );
      final onlineWeekTrack = NeodymTrack.online(
        sourceId: 'yt_hist_week',
        title: 'Die With A Smile',
        artist: 'Lady Gaga & Bruno Mars',
        album: 'Single',
        duration: const Duration(minutes: 4, seconds: 11),
        sourceProvider: 'youtube',
      );
      final onlineLastWeekTrack = NeodymTrack.online(
        sourceId: 'yt_hist_last_week',
        title: 'Blinding Lights',
        artist: 'The Weeknd',
        album: 'After Hours',
        duration: const Duration(minutes: 3, seconds: 20),
        sourceProvider: 'youtube',
        isExplicit: true,
      );
      final extraUnrecordedTrack = NeodymTrack.online(
        sourceId: 'yt_paused_track',
        title: 'Unrecorded While Paused',
        artist: 'Paused Artist',
        duration: const Duration(minutes: 3, seconds: 0),
        sourceProvider: 'youtube',
      );

      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      await db.upsertOnlineTrack(onlineWeekTrack);
      await db.upsertOnlineTrack(onlineLastWeekTrack);

      final now = DateTime.now();
      final todayMs = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute,
      ).millisecondsSinceEpoch;
      final threeDaysAgoMs = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 3)).millisecondsSinceEpoch;
      final tenDaysAgoMs = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 10)).millisecondsSinceEpoch;

      await db.recordPlayWithTimestamp(
        localFlacTrack.id,
        playedAtMs: todayMs,
        playCount: 5,
      );
      await db.recordPlayWithTimestamp(
        onlineWeekTrack.id,
        playedAtMs: threeDaysAgoMs,
        playCount: 3,
      );
      await db.recordPlayWithTimestamp(
        onlineLastWeekTrack.id,
        playedAtMs: tenDaysAgoMs,
        playCount: 2,
      );
      await db.recordSearchQuery('Bruno Mars');
      await db.recordSearchQuery('The Weeknd');

      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final cacheService = StorageCacheService(disableDiskIo: true);
      await cacheService.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult(
            songs: [localFlacTrack],
            albums: const [],
            folders: const [],
            playlists: const [],
          ),
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: cacheService,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);
      await controller.refreshExtendedHomeShelves(force: true);

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      Future<void> centerAndTap(Finder finder) async {
        final scaffolds = find.byType(Scaffold);
        if (scaffolds.evaluate().isNotEmpty) {
          ScaffoldMessenger.of(
            tester.element(scaffolds.last),
          ).clearSnackBars();
          await tester.pump();
        }
        await Scrollable.ensureVisible(
          tester.element(finder.first),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        await tester.tap(finder.first);
        await tester.pumpAndSettle();
      }

      // 1. Open HistoryScreen from Home header History icon -> verify chronological date sections
      await tester.tap(find.byIcon(Icons.history_rounded).first);
      await tester.pumpAndSettle();
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Last week'), findsOneWidget);
      expect(find.text('Local Studio Master'), findsOneWidget);
      expect(find.text('Die With A Smile'), findsOneWidget);

      // Tap 'Local' chip -> strictly local FLAC track visible, online tracks filtered out
      await tester.tap(find.text('Local'));
      await tester.pumpAndSettle();
      expect(find.text('Local Studio Master'), findsOneWidget);
      expect(find.text('Die With A Smile'), findsNothing);
      expect(find.text('Blinding Lights'), findsNothing);

      // Tap 'All' chip & use inline search bar inside HistoryScreen
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.search_rounded).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Blinding');
      await tester.pumpAndSettle();
      expect(find.text('Blinding Lights'), findsOneWidget);
      expect(find.text('Local Studio Master'), findsNothing);

      // Return to Home
      Navigator.of(tester.element(find.byType(HistoryScreen))).pop();
      await tester.pumpAndSettle();

      // 2. Open ListeningStatsScreen from Home header Stats icon
      await tester.tap(find.byIcon(Icons.bar_chart_rounded).first);
      await tester.pumpAndSettle();
      expect(find.byType(ListeningStatsScreen), findsOneWidget);
      expect(find.text('Stats'), findsOneWidget);
      expect(find.text('Local Studio Master'), findsOneWidget);
      Navigator.of(tester.element(find.byType(ListeningStatsScreen))).pop();
      await tester.pumpAndSettle();

      // 3. Navigate to Settings -> Open PrivacyScreen
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final settingsScroll = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ).last;
      await tester.scrollUntilVisible(
        find.text('Privacy'),
        180,
        scrollable: settingsScroll,
      );
      await centerAndTap(find.text('Privacy'));
      expect(find.byType(PrivacyScreen), findsOneWidget);

      // 3a. Pause listening history -> playing a new track must NOT add it to history
      await centerAndTap(find.text('Pause listening history'));
      expect(controller.playerPrefs.pauseListenHistory, isTrue);
      final beforeCount = controller.playHistoryEntries.length;
      await controller.playTracks([extraUnrecordedTrack]);
      await audioHandler.togglePlayPause();
      await tester.pumpAndSettle();
      expect(controller.playHistoryEntries.length, beforeCount);
      expect(
        controller.playHistoryEntries.any(
          (e) => e.$1.title == 'Unrecorded While Paused',
        ),
        isFalse,
      );

      // 3b. Clear listening history dialog -> Cancel keeps history, OK clears it
      await centerAndTap(find.text('Clear listening history'));
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(controller.playHistoryEntries.length, beforeCount);

      await centerAndTap(find.text('Clear listening history'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(controller.playHistoryEntries, isEmpty);

      // 3c. Pause search history -> recording blocked; Clear search history -> OK empties it
      await centerAndTap(find.text('Pause search history'));
      expect(controller.playerPrefs.pauseSearchHistory, isTrue);
      await controller.recordSearchQueryIfAllowed('Should Not Save');
      expect(controller.searchHistory, isNot(contains('Should Not Save')));

      await centerAndTap(find.text('Clear search history'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(controller.searchHistory, isEmpty);

      // 3d. Disable screenshot toggle -> invokes native FLAG_SECURE (setSecureScreen: true)
      await centerAndTap(find.text('Disable screenshot'));
      expect(controller.playerPrefs.disableScreenshots, isTrue);
      expect(secureCalls, contains(true));

      // Verify PrivacyScreen zero overflow at 320x640
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();

      // Pop back to Settings
      Navigator.of(tester.element(find.byType(PrivacyScreen))).pop();
      await tester.pumpAndSettle();

      // 4. Open AI lyrics translation & Android Auto settings screens + check 320x640
      await tester.scrollUntilVisible(
        find.text('AI lyrics translation'),
        -220,
        scrollable: settingsScroll,
      );
      await centerAndTap(find.text('AI lyrics translation'));
      expect(find.byType(LyricsTranslationScreen), findsOneWidget);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(LyricsTranslationScreen))).pop();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Android Auto'),
        180,
        scrollable: settingsScroll,
      );
      await centerAndTap(find.text('Android Auto'));
      expect(find.byType(AndroidAutoSettingsScreen), findsOneWidget);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Navigator.of(
        tester.element(find.byType(AndroidAutoSettingsScreen)),
      ).pop();
      await tester.pumpAndSettle();

      // 5. Return to Home at compact 320x640 (verifies 5-icon Home Header + stacked FABs)
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    '5 Distinct UI Styles (Neodym Studio rename, NeodymStyleGeometry shapes, polymorphic Bottom Nav, Mini-Player & Now Playing across 412x915 and 320x640)',
    (WidgetTester tester) async {
      // 1. Verify rename & distinct structural geometry across all 5 styles
      expect(NeodymUiStyle.ytMusicModern.label, 'Neodym Studio');
      final cardRadii = NeodymUiStyle.values
          .map((s) => s.geometry.resolveCardRadius(20))
          .toSet();
      expect(cardRadii.length, 5);
      expect(NeodymUiStyle.ytMusicModern.geometry.navBarDocked, isTrue);
      expect(NeodymUiStyle.liquidGlass.geometry.navBarDocked, isFalse);
      expect(NeodymUiStyle.amoledPureBlack.geometry.navBarDocked, isFalse);
      expect(NeodymUiStyle.materialTonal.geometry.navBarDocked, isTrue);
      expect(NeodymUiStyle.cleanMinimalist.geometry.navBarDocked, isTrue);
      expect(NeodymUiStyle.ytMusicModern.geometry.heroArtworkRadius, 16.0);
      expect(NeodymUiStyle.liquidGlass.geometry.heroArtworkRadius, 28.0);
      expect(NeodymUiStyle.amoledPureBlack.geometry.heroArtworkRadius, 10.0);
      expect(NeodymUiStyle.materialTonal.geometry.heroArtworkRadius, 44.0);
      expect(NeodymUiStyle.cleanMinimalist.geometry.heroArtworkRadius, 4.0);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      const sampleTrack = NeodymTrack(
        id: 8001,
        title: 'Polymorphic Horizon',
        artist: 'Neodym Studio',
        album: 'Architecture Vol. 2',
        albumId: 81,
        duration: Duration(minutes: 3, seconds: 45),
        uri: 'file:///storage/emulated/0/Music/poly.flac',
        filePath: '/storage/emulated/0/Music/poly.flac',
        format: 'FLAC',
        techInfo: AudioTechInfo(
          codec: 'FLAC',
          bitDepth: 24,
          sampleRateHz: 96000,
        ),
      );

      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final cacheService = StorageCacheService(disableDiskIo: true);
      await cacheService.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult(
            songs: const [sampleTrack],
            albums: LibraryService.groupAlbums(const [sampleTrack]),
            folders: LibraryService.groupFolders(const [sampleTrack]),
            playlists: const [],
          ),
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: cacheService,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.selectMood(NeodymMood.all);
      await controller.playTracks(const [sampleTrack]);
      await audioHandler.togglePlayPause(); // Pause so animations settle cleanly

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // 2. Open Settings -> duplicate quick UI style strip is removed (lives inside Theme & Appearance)
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Studio'), findsNothing);
      expect(find.text('YT Music Modern'), findsNothing);

      // Open Theme & Appearance -> verify 'Neodym Studio' label and cycle all 5 UI styles
      // (ThemeAppearanceScreen animates its live NeodymAudioVisualizer continuously, so use pump)
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(ThemeAppearanceScreen), findsOneWidget);
      expect(find.text('Neodym Studio'), findsWidgets);
      expect(find.text('YT Music Modern'), findsNothing);

      for (final pair in const [
        (NeodymUiStyle.liquidGlass, 'Liquid Glass'),
        (NeodymUiStyle.amoledPureBlack, 'AMOLED Pure Black'),
        (NeodymUiStyle.materialTonal, 'Material Tonal'),
        (NeodymUiStyle.cleanMinimalist, 'Clean Minimalist'),
        (NeodymUiStyle.ytMusicModern, 'Neodym Studio'),
      ]) {
        await Scrollable.ensureVisible(
          tester.element(find.text(pair.$2).last),
          alignment: 0.35,
        );
        await tester.pump(const Duration(milliseconds: 220));
        await tester.tap(find.text(pair.$2).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(themeController.settings.uiStyle, pair.$1);
        expect(tester.takeException(), isNull);
      }

      // Return to Home shell
      Navigator.of(tester.element(find.byType(ThemeAppearanceScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();

      // 3. Cycle all 5 UI styles on Home (Mini-Player + 5-Mode Bottom Nav + Dynamic Island)
      //    at both 412x915 and compact 320x640, verifying zero overflow & all nav labels visible
      for (final size in const [Size(412, 915), Size(320, 640)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        for (final style in NeodymUiStyle.values) {
          await themeController.setUiStyle(style);
          await tester.pumpAndSettle();
          expect(find.text('Home'), findsOneWidget);
          expect(find.text('Search'), findsOneWidget);
          expect(find.text('Library'), findsOneWidget);
          expect(find.text('Settings'), findsOneWidget);
          expect(find.byTooltip('Play'), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      }

      // 4. Open NowPlayingSheet & cycle all 5 UI styles cleanly at 320x640
      await tester.tap(find.text('Polymorphic Horizon').last);
      await tester.pumpAndSettle();
      for (final style in NeodymUiStyle.values) {
        await themeController.setUiStyle(style);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Play'), findsWidgets);
        expect(find.text('Lyrics'), findsOneWidget);
        expect(find.text('Queue'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Dynamic Thumbnail Color rename (EN/ID), Manual Custom HSV/Hex Color Palette, & Personal Photo App Wallpaper',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const audioSystemChannel = MethodChannel('com.neodym.neodym/audio_system');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioSystemChannel, (call) async {
            if (call.method == 'pickWallpaperImage') {
              return '/tmp/neodym_custom_photo_test.jpg';
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(audioSystemChannel, null);
      });

      SharedPreferences.setMockInitialValues({});
      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final cacheService = StorageCacheService(disableDiskIo: true);
      await cacheService.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: cacheService,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // Open Settings -> Theme & Appearance
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Theme & Appearance'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(ThemeAppearanceScreen), findsOneWidget);

      final themeScroll = find.descendant(
        of: find.byType(ThemeAppearanceScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      ).first;

      // 1. Verify rename: 'Dynamic Thumbnail Color' (EN) & 'Warna Dinamis Thumbnail' (ID), no 'Adaptive Album Glow'
      await tester.scrollUntilVisible(
        find.text('Dynamic Thumbnail Color'),
        220,
        scrollable: themeScroll,
      );
      expect(find.text('Dynamic Thumbnail Color'), findsOneWidget);
      expect(find.text('Adaptive Album Glow'), findsNothing);

      await localeController.setLocale(const Locale('id'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Warna Dinamis Thumbnail'), findsOneWidget);
      expect(find.text('Adaptive Album Glow'), findsNothing);

      await localeController.setLocale(const Locale('en'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 2. Open Manual Custom Color Palette Studio & apply custom HEX #FF2E93
      await tester.scrollUntilVisible(
        find.text('Custom Palette'),
        200,
        scrollable: themeScroll,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Custom Palette')),
        alignment: 0.35,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Custom Palette'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Custom Color Studio'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'FF2E93');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(themeController.settings.useCustomColors, isTrue);
      expect(themeController.palette.primary, const Color(0xFFFF2E93));
      expect(themeController.settings.activeColorLabel, 'Custom #FF2E93');

      await tester.tap(find.text('Apply Custom Colors'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Selecting a standard preset cleanly exits custom color mode
      await tester.scrollUntilVisible(
        find.text('Neodym Cyan'),
        180,
        scrollable: themeScroll,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Neodym Cyan')),
        alignment: 0.35,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Neodym Cyan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(themeController.settings.useCustomColors, isFalse);
      expect(themeController.settings.preset, NeodymThemePreset.neodymCyan);

      // 3. Pick Personal Photo Wallpaper -> MaterialApp scaffoldBackgroundColor becomes transparent
      await tester.scrollUntilVisible(
        find.text('Choose Photo'),
        220,
        scrollable: themeScroll,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Choose Photo')),
        alignment: 0.35,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Choose Photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(themeController.palette.hasCustomWallpaper, isTrue);
      expect(
        themeController.settings.customWallpaperPath,
        '/tmp/neodym_custom_photo_test.jpg',
      );
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!
            .scaffoldBackgroundColor,
        Colors.transparent,
      );

      // Adjust wallpaper dimness & blur + verify compact 320x640 zero overflow
      await themeController.setWallpaperDimOpacity(0.40);
      await themeController.setWallpaperBlurSigma(6.0);
      await tester.pump(const Duration(milliseconds: 200));
      expect(themeController.palette.wallpaperDimOpacity, closeTo(0.40, 0.01));
      expect(themeController.palette.wallpaperBlurSigma, closeTo(6.0, 0.01));

      tester.view.physicalSize = const Size(320, 640);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);

      // Reset wallpaper -> restores solid scaffoldBackgroundColor
      tester.view.physicalSize = const Size(412, 915);
      await tester.pump(const Duration(milliseconds: 200));
      await Scrollable.ensureVisible(
        tester.element(find.text('Reset')),
        alignment: 0.35,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Reset'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(themeController.palette.hasCustomWallpaper, isFalse);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!
            .scaffoldBackgroundColor,
        themeController.palette.backgroundMid,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Top-left neodym.png header logo & authentic vector MusicPlatformLogo on Search platform chips and online badges',
    (WidgetTester tester) async {
      // 1. Asset file assets/images/neodym.png must exist on disk
      expect(File('assets/images/neodym.png').existsSync(), isTrue);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final cacheService = StorageCacheService(disableDiskIo: true);
      await cacheService.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: cacheService,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();
      await controller.submitOnlineSearch('Hindia');

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // 2. Verify top-left header renders Image with AssetImage('assets/images/neodym.png')
      final neodymLogoFinder = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == 'assets/images/neodym.png',
      );
      expect(neodymLogoFinder, findsOneWidget);

      // 3. Switch to Search tab & verify authentic MusicPlatformLogo widgets on all platform chips
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      Finder logoOf(MusicPlatformBrand brand) => find.byWidgetPredicate(
        (w) => w is MusicPlatformLogo && w.brand == brand,
      );

      expect(logoOf(MusicPlatformBrand.all), findsOneWidget);
      expect(logoOf(MusicPlatformBrand.youtubeMusic), findsWidgets);
      expect(logoOf(MusicPlatformBrand.spotify), findsWidgets);

      // Tap Spotify chip -> updates selectedOnlinePlatform
      await tester.tap(find.text('Spotify'));
      await tester.pumpAndSettle();
      expect(controller.selectedOnlinePlatform, OnlineSearchPlatform.spotify);

      // Scroll horizontal platform bar to reveal Deezer & SoundCloud logos
      final platformScroll = find.ancestor(
        of: find.text('Spotify'),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        ),
      ).first;
      await tester.scrollUntilVisible(
        find.text('SoundCloud'),
        120,
        scrollable: platformScroll,
      );
      expect(logoOf(MusicPlatformBrand.deezer), findsWidgets);
      expect(logoOf(MusicPlatformBrand.soundCloud), findsWidgets);

      await Scrollable.ensureVisible(
        tester.element(find.text('SoundCloud')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('SoundCloud'));
      await tester.pumpAndSettle();
      expect(
        controller.selectedOnlinePlatform,
        OnlineSearchPlatform.soundCloud,
      );

      // 4. Verify zero overflow on compact 320x640 viewport
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Neodym AI replaces Home Mic & Shuffle FABs and handles playlist creation, viral playlists & song info',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      const midnightTrack = NeodymTrack(
        id: 901,
        title: 'Midnight Echoes',
        artist: 'Billie Eilish',
        album: 'Late Night',
        albumId: 101,
        duration: Duration(minutes: 3, seconds: 44),
        uri: '',
        filePath: '',
        format: 'FLAC',
      );
      await db.saveCachedLyrics(
        CachedLyricsRecord(
          cacheKey: LyricsService.buildCacheKey(midnightTrack),
          syncedLyrics:
              '[00:08.00]Whispering neon under silver rain\n[00:14.00]Midnight echoes calling out your name',
          source: 'lrclib',
          updatedAtMs: 2000,
        ),
      );
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('en'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: const LibraryScanResult(
            songs: [midnightTrack],
            albums: [],
            folders: [],
            playlists: [],
          ),
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Home displays Neodym AI FAB and no longer displays Mic FAB
      expect(find.byTooltip('Neodym AI'), findsOneWidget);
      expect(find.byIcon(Icons.mic_rounded), findsNothing);

      // 2. Tap Neodym AI FAB -> opens NeodymAiScreen
      await tester.tap(find.byTooltip('Neodym AI'));
      await tester.pumpAndSettle();
      expect(find.byType(NeodymAiScreen), findsOneWidget);
      expect(find.text('Neodym AI'), findsWidgets);

      // 3. Create an example playlist & save it into Library
      final initialPlaylistsCount = controller.customPlaylists.length;
      await tester.enterText(
        find.byType(TextField),
        'Create an example chill night playlist',
      );
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      expect(find.text('Save Playlist'), findsOneWidget);
      await tester.ensureVisible(find.text('Save Playlist'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Playlist'));
      await tester.pumpAndSettle();

      expect(controller.customPlaylists.length, initialPlaylistsCount + 1);
      expect(find.text('Open in Library'), findsOneWidget);

      // 4. Find viral playlists -> renders real community playlists strip
      await tester.enterText(find.byType(TextField), 'Find viral playlists');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Viral TikTok Indo Hits'), findsOneWidget);

      // 5. Ask about a song -> displays song info + Play & Artist actions
      await tester.enterText(
        find.byType(TextField),
        'Tell me about Midnight Echoes',
      );
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Midnight Echoes'), findsWidgets);
      expect(find.text('Artist'), findsWidgets);

      // 6. Verify compact 320x640 viewport renders NeodymAiScreen without overflow
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );

  testWidgets(
    'Manual Search only (no typing auto-search), Multi-Provider AI (Gemini/ChatGPT/Claude/DeepSeek), conversational accuracy & Data Saver / RAM optimization',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. Thumbnail URL downsizing optimizer (cuts image bandwidth up to 95%)
      expect(
        NetworkImageCacheService.optimizeArtworkUrl(
          'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg',
          targetPx: 120,
          dataSaver: false,
        ),
        'https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg',
      );
      expect(
        NetworkImageCacheService.optimizeArtworkUrl(
          'https://lh3.googleusercontent.com/abc123=w1200-h1200-l90-rj',
          targetPx: 120,
          dataSaver: true,
        ),
        'https://lh3.googleusercontent.com/abc123=w120-h120-l72-rj',
      );

      SharedPreferences.setMockInitialValues({});
      final db = NeodymDatabase(inMemoryFallback: true);
      await db.init();
      final audioHandler = _FakeAudioHandler();
      final themeController = NeodymThemeController();
      await themeController.load();
      final displayModeService = DisplayModeService();
      await displayModeService.initialize();
      final localeController = LocaleController();
      await localeController.load();
      await localeController.setLocale(const Locale('id'));
      final storageCache = StorageCacheService(disableDiskIo: true);
      await storageCache.initialize();
      final fakeOnline = _FakeOnlineMusicService();
      final connectivity = ConnectivityService(
        listenToPlatform: false,
        initialOnline: true,
      );

      // RAM imageCache is capped at <= 48 MB so high disk cache budgets never bloat RAM
      expect(
        PaintingBinding.instance.imageCache.maximumSizeBytes,
        lessThanOrEqualTo(48 * 1024 * 1024),
      );

      final controller = NeodymController(
        audioHandler: audioHandler,
        libraryService: _FakeLibraryService(
          permission: AudioPermissionState.granted,
          result: LibraryScanResult.empty,
        ),
        database: db,
        themeController: themeController,
        onlineMusicService: fakeOnline,
        storageCacheService: storageCache,
        connectivityService: connectivity,
        autoInitialize: false,
        autoFetchHomeMood: false,
      );
      await controller.initialize();

      // 2. Data Saver Auto activates automatically on mobile cellular data
      expect(controller.playerPrefs.dataSaverMode, DataSaverMode.auto);
      expect(controller.playerPrefs.effectiveDataSaver, isFalse);
      connectivity.setMobileDataForTest(true);
      expect(controller.playerPrefs.effectiveDataSaver, isTrue);
      connectivity.setMobileDataForTest(false);
      expect(controller.playerPrefs.effectiveDataSaver, isFalse);

      // 3. Manual Search ONLY: typing 'cham' triggers ZERO online network calls
      fakeOnline.searchCalls = 0;
      controller.setSearchQuery('cham');
      await tester.pump(const Duration(milliseconds: 600));
      expect(controller.searchQuery, 'cham');
      expect(controller.isSearchingOnline, isFalse);
      expect(fakeOnline.searchCalls, 0);

      // Explicitly submitting searches online, and repeating hits the LRU cache (0 extra calls)
      await controller.submitOnlineSearch('cham');
      final callsAfterFirstSubmit = fakeOnline.searchCalls;
      expect(callsAfterFirstSubmit, greaterThan(0));
      await controller.submitOnlineSearch('cham');
      expect(fakeOnline.searchCalls, callsAfterFirstSubmit);

      // 4. Conversational AI precision: "hai" & "apa kabar?" reply naturally (NO bogus playlist!)
      final hiReply = await NeodymAiService.instance.sendPrompt(
        'hai',
        controller: controller,
        isId: true,
      );
      expect(hiReply.kind, AiResponseKind.generalMusic);
      expect(hiReply.playlistDraft, isNull);
      expect(hiReply.text.toLowerCase(), contains('neodym ai'));

      final howAreYou = await NeodymAiService.instance.sendPrompt(
        'apa kabar?',
        controller: controller,
        isId: true,
      );
      expect(howAreYou.playlistDraft, isNull);
      expect(howAreYou.text.isNotEmpty, isTrue);

      // 5. Multi-Provider AI (Gemini fallback, ChatGPT, Claude, DeepSeek) via mock HTTP
      var geminiAttempts = 0;
      final mockClient = MockClient((req) async {
        final url = req.url.toString();
        if (url.contains('generativelanguage.googleapis.com')) {
          geminiAttempts++;
          if (url.contains('gemini-2.5-flash')) {
            return http.Response('{"error":{"code":404}}', 404);
          }
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text':
                            '{"intent":"chat_only","reply":"Halo dari Gemini Fallback!"}',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('api.openai.com')) {
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'content':
                        '{"intent":"chat_only","reply":"Halo dari ChatGPT!"}',
                  },
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('api.anthropic.com')) {
          return http.Response(
            jsonEncode({
              'content': [
                {
                  'text': '{"intent":"chat_only","reply":"Halo dari Claude!"}',
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('api.deepseek.com')) {
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'content':
                        '{"intent":"chat_only","reply":"Halo dari DeepSeek!"}',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      // Gemini auto-fallback (2.5-flash 404 -> 2.0-flash 200)
      await controller.playerPrefs.setAiProvider(AiProviderType.gemini);
      await controller.playerPrefs.setApiKeyForProvider(
        AiProviderType.gemini,
        'AIzaTestKey123',
      );
      final gemMsg = await NeodymAiService.instance.sendPrompt(
        'halo gemini',
        controller: controller,
        isId: true,
        httpClient: mockClient,
      );
      expect(geminiAttempts, 2);
      expect(gemMsg.text, contains('Halo dari Gemini Fallback!'));

      // ChatGPT (OpenAI)
      await controller.playerPrefs.setAiProvider(AiProviderType.openai);
      await controller.playerPrefs.setApiKeyForProvider(
        AiProviderType.openai,
        'sk-openai-test',
      );
      final gptMsg = await NeodymAiService.instance.sendPrompt(
        'halo chatgpt',
        controller: controller,
        isId: true,
        httpClient: mockClient,
      );
      expect(gptMsg.text, contains('Halo dari ChatGPT!'));

      // Claude (Anthropic)
      await controller.playerPrefs.setAiProvider(AiProviderType.claude);
      await controller.playerPrefs.setApiKeyForProvider(
        AiProviderType.claude,
        'sk-ant-test',
      );
      final claudeMsg = await NeodymAiService.instance.sendPrompt(
        'halo claude',
        controller: controller,
        isId: true,
        httpClient: mockClient,
      );
      expect(claudeMsg.text, contains('Halo dari Claude!'));

      // DeepSeek
      await controller.playerPrefs.setAiProvider(AiProviderType.deepseek);
      await controller.playerPrefs.setApiKeyForProvider(
        AiProviderType.deepseek,
        'sk-deepseek-test',
      );
      final dsTest = await NeodymAiService.instance.testProviderConnection(
        provider: AiProviderType.deepseek,
        apiKey: 'sk-deepseek-test',
        isId: true,
        httpClient: mockClient,
      );
      expect(dsTest.ok, isTrue);

      // Persistence check across PlayerPreferencesService reload
      final reloadedPrefs = PlayerPreferencesService();
      await reloadedPrefs.initialize(startAlarmTicker: false);
      expect(reloadedPrefs.aiProvider, AiProviderType.deepseek);
      expect(
        reloadedPrefs.apiKeyForProvider(AiProviderType.claude),
        'sk-ant-test',
      );
      reloadedPrefs.dispose();

      // 6. Verify compact 320x640 rendering across updated screens (zero overflow)
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpWidget(
        NeodymApp(
          controller: controller,
          themeController: themeController,
          displayModeService: displayModeService,
          localeController: localeController,
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      final navCtx = tester.element(find.byType(Navigator).first);
      for (final screen in <Widget>[
        NeodymAiScreen(controller: controller),
        LyricsTranslationScreen(controller: controller),
        PlayerAudioSettingsScreen(controller: controller),
        StorageCacheScreen(controller: controller),
      ]) {
        Navigator.of(navCtx).push(
          MaterialPageRoute<void>(builder: (_) => screen),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${screen.runtimeType} overflowed on 320x640',
        );
        Navigator.of(navCtx).pop();
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.dispose();
      connectivity.dispose();
      themeController.dispose();
      localeController.dispose();
      fakeOnline.dispose();
      await audioHandler.disposeHandler();
    },
  );
}

class _PassThroughHttpOverrides extends HttpOverrides {}

class _TinyCorruptOnlineService extends _FakeOnlineMusicService {
  @override
  Future<ResolvedAudioStream?> resolveTrackStream(
    NeodymTrack track, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) async {
    return ResolvedAudioStream(
      uri: Uri.parse('https://cdn.example.com/tiny.m4a'),
      bitrateKbps: 128,
      codec: 'AAC',
      totalBytes: 4096,
      headers: kStandardBrowserAudioHeaders,
    );
  }

  @override
  Stream<List<int>> openResolvedByteStream(
    ResolvedAudioStream resolved, {
    int rangeStart = 0,
  }) async* {
    yield List<int>.filled(4096, 0x00);
  }
}

class _SlowFailPrimaryOnlineService extends _FakeOnlineMusicService {
  final Completer<void> _gate = Completer<void>();
  int resolveCount = 0;

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<ResolvedAudioStream?> resolveTrackStream(
    NeodymTrack track, {
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) async {
    resolveCount++;
    await _gate.future;
    return ResolvedAudioStream(
      uri: Uri.parse('https://broken.googlevideo.com/stream.m4a'),
      bitrateKbps: 128,
      codec: 'AAC',
      contentType: 'audio/mp4',
      totalBytes: 2048,
      requiresChunkedRange: true,
    );
  }
}

class _FailFirstOnlineAudioHandler extends _FakeAudioHandler {
  int _attempts = 0;

  @override
  Future<void> setQueueAndPlay(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    _attempts++;
    if (_attempts == 1) {
      throw TimeoutException('Simulated 8s ExoPlayer load timeout');
    }
    await super.setQueueAndPlay(
      tracks,
      initialIndex: initialIndex,
      autoPlay: autoPlay,
    );
  }
}

class _InMemoryBroadcastTransport implements ListenTogetherTransport {
  _InMemoryBroadcastTransport(this._bus);

  final StreamController<String> _bus;

  @override
  Stream<String> get incomingMessages => _bus.stream;

  @override
  void send(String rawJson) {
    if (!_bus.isClosed) {
      _bus.add(rawJson);
    }
  }

  @override
  Future<void> close() async {}
}
