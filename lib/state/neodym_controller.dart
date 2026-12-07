import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/repositories/local_music_repository.dart';
import 'package:neodym/repositories/online_music_repository.dart';
import 'package:neodym/services/connectivity_service.dart';
import 'package:neodym/services/library_service.dart';
import 'package:neodym/services/listen_together_service.dart';
import 'package:neodym/services/lyrics_service.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:neodym/services/network_image_cache_service.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/storage_cache_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/services/unified_online_search_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Legacy filter enum retained for backward compatibility.
enum SearchSourceFilter { all, online, local }

/// Strict Search tab toggle separating **Online** internet search (default)
/// from **Device / Local** storage filtering.
enum SearchTabMode { online, device }

/// Central application controller strictly separating [LocalMusicRepository]
/// (device storage & offline files) from [OnlineMusicRepository] (YouTube Music
/// Home/Explore recommendations, online search, & streaming), driven by live
/// [ConnectivityService] status.
class NeodymController extends ChangeNotifier {
  NeodymController({
    required this.audioHandler,
    required this.libraryService,
    required this.database,
    required this.themeController,
    required this.onlineMusicService,
    required this.storageCacheService,
    LocalMusicRepository? localRepository,
    OnlineMusicRepository? onlineRepository,
    ConnectivityService? connectivityService,
    LyricsService? lyricsService,
    ListenTogetherService? listenTogetherService,
    PlayerPreferencesService? playerPrefs,
    bool autoInitialize = true,
    this.autoFetchHomeMood = true,
  }) : localRepository =
           localRepository ??
           LocalMusicRepository(libraryService: libraryService),
       onlineRepository =
           onlineRepository ??
           OnlineMusicRepository(onlineService: onlineMusicService),
       connectivityService =
           connectivityService ??
           ConnectivityService(listenToPlatform: autoFetchHomeMood),
       lyricsService =
           lyricsService ??
           LyricsService(database: database, libraryService: libraryService),
       listenTogetherService =
           listenTogetherService ?? ListenTogetherService(),
       playerPrefs = playerPrefs ?? PlayerPreferencesService(),
       _ownsConnectivityService = connectivityService == null,
       _ownsLyricsService = lyricsService == null,
       _ownsListenTogetherService = listenTogetherService == null,
       _ownsPlayerPrefs = playerPrefs == null {
    this.listenTogetherService.attachController(this);
    onlineMusicService.attachPlayerPreferences(this.playerPrefs);
    this.onlineRepository.attachPlayerPreferences(this.playerPrefs);
    this.playerPrefs.onTriggerAlarm = _handleMusicAlarmTriggered;
    this.playerPrefs.addListener(_syncPlayerPreferencesWithEngine);
    this.playerPrefs.contentRegionNotifier.addListener(
      _onContentRegionChanged,
    );
    this.connectivityService.addListener(_onConnectivityChanged);
    _trackSubscription = audioHandler.currentTrackStream.listen(
      _onActiveTrackChanged,
    );
    audioHandler.onNotificationLikeToggle = toggleFavorite;
    audioHandler.onQueueCompleted = _handleQueueCompleted;
    audioHandler.onRecoverOnlineStream = _recoverActiveOnlineStream;
    audioHandler.onResolveOnlineTrack = _resolveOnlineTrackForQueue;
    themeController.addListener(_syncDspWithEngine);
    storageCacheService.addListener(notifyListeners);
    if (autoInitialize) {
      initialize();
    }
  }

  final NeodymAudioHandler audioHandler;
  final LibraryService libraryService;
  final NeodymDatabase database;
  final NeodymThemeController themeController;
  final OnlineMusicService onlineMusicService;
  final StorageCacheService storageCacheService;
  final LocalMusicRepository localRepository;
  final OnlineMusicRepository onlineRepository;
  final ConnectivityService connectivityService;
  final LyricsService lyricsService;
  final ListenTogetherService listenTogetherService;
  final PlayerPreferencesService playerPrefs;
  final bool autoFetchHomeMood;
  final bool _ownsConnectivityService;
  final bool _ownsLyricsService;
  final bool _ownsListenTogetherService;
  final bool _ownsPlayerPrefs;

  StreamSubscription<NeodymTrack?>? _trackSubscription;
  int? _lastRecordedTrackId;
  Timer? _historyThresholdTimer;
  bool _sleepTimerCompletedOnce = false;
  bool _disposed = false;
  int _onlineQueueGen = 0;

  AudioPermissionState _permissionState = AudioPermissionState.unknown;
  bool _isScanning = false;
  bool _isLoadingStream = false;
  bool _isRecovering = false;
  int? _loadingTrackId;
  bool _lastPlaybackUsedPreviewFallback = false;
  String? _errorMessage;
  String? _activeSourceName;

  List<StoredPlaylistRecord> _storedPlaylists = [];

  final Map<int, NeodymTrack> _knownOnlineTracks = {};
  final List<int> _likedTrackIds = [];
  final List<int> _pinnedSpeedDialIds = [];
  final Map<int, PlayHistoryEntry> _historyByTrackId = {};
  final List<SubscribedArtistRecord> _subscribedArtists = [];
  final List<String> _searchHistory = [];

  static const MethodChannel _audioSystemChannel = MethodChannel(
    'com.neodym.neodym/audio_system',
  );

  // Isolated ValueNotifiers for stream resolution & Sleep Timer so loading
  // spinners and countdown ticks NEVER trigger global rebuilds on ListViews.
  final ValueNotifier<bool> isResolvingStreamNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<int?> resolvingTrackIdNotifier = ValueNotifier<int?>(
    null,
  );
  final ValueNotifier<Duration?> sleepTimerRemaining = ValueNotifier<Duration?>(
    null,
  );
  Timer? _sleepTimerTicker;
  DateTime? _sleepTimerEndsAt;

  // Unified Search State (strictly separated: Online vs Device)
  String _searchQuery = '';
  String? _selectedFormat;
  bool _hiResOnly = false;
  SearchTabMode _searchTabMode = SearchTabMode.online;
  SearchSourceFilter _searchSourceFilter = SearchSourceFilter.online;
  OnlineSearchPlatform _selectedOnlinePlatform = OnlineSearchPlatform.all;
  List<NeodymTrack> _onlineSearchResults = [];
  List<OnlineCatalogItem> _onlineArtistSearchResults = [];
  bool _isSearchingOnline = false;
  bool _isLoadingMoreSearch = false;
  bool _hasMoreOnlineSearch = true;
  int _onlineSearchOffset = 0;
  bool _onlineSearchFailed = false;
  Timer? _searchDebounceTimer;
  int _onlineSearchToken = 0;
  final Set<String> _sessionAutoMixSignatures = {};
  int _autoMixGen = 0;

  // Dynamic YouTube Music Home State (Online Feed + Mood Chips)
  NeodymMood _selectedMood = NeodymMood.all;
  OnlineHomeFeed _currentHomeFeed = OnlineHomeFeed.empty;
  bool _isLoadingMood = false;
  int _homeFeedToken = 0;

  bool get isOnline => connectivityService.isOnline;
  AudioPermissionState get permissionState => _permissionState;
  bool get hasPermission => _permissionState == AudioPermissionState.granted;
  bool get isScanning => _isScanning;
  bool get isResolvingStream => _isLoadingStream;
  bool get isLoadingStream => _isLoadingStream;
  bool get isRecoveringStream => _isRecovering;
  bool get lastPlaybackUsedPreviewFallback => _lastPlaybackUsedPreviewFallback;
  String? get errorMessage => _errorMessage;
  String? get activeSourceName => _activeSourceName;

  String get searchQuery => _searchQuery;
  String? get selectedFormat => _selectedFormat;
  bool get hiResOnly => _hiResOnly;
  SearchTabMode get searchTabMode => _searchTabMode;
  SearchSourceFilter get searchSourceFilter => _searchSourceFilter;
  OnlineSearchPlatform get selectedOnlinePlatform => _selectedOnlinePlatform;
  List<NeodymTrack> get onlineSearchResults =>
      List.unmodifiable(_onlineSearchResults);
  List<OnlineCatalogItem> get onlineArtistSearchResults =>
      List.unmodifiable(_onlineArtistSearchResults);
  List<SubscribedArtistRecord> get subscribedArtists =>
      List.unmodifiable(_subscribedArtists);
  List<String> get searchHistory => List.unmodifiable(_searchHistory);
  bool get isSearchingOnline => _isSearchingOnline;
  bool get isLoadingMoreSearch => _isLoadingMoreSearch;
  bool get hasMoreOnlineSearch => _hasMoreOnlineSearch;
  bool get onlineSearchFailed => _onlineSearchFailed;

  NeodymMood get selectedMood => _selectedMood;
  List<NeodymTrack> get moodRecommendations => quickPicks;
  bool get isLoadingMood => _isLoadingMood;

  List<NeodymTrack> get _localSongs => localRepository.songs;
  List<NeodymPlaylist> get _systemPlaylists => localRepository.systemPlaylists;

  List<NeodymTrack> get allSongs => localRepository.songs;

  int get hiResTrackCount => localRepository.hiResCount;

  Map<int, NeodymTrack> get _allTracksById {
    final map = <int, NeodymTrack>{
      for (final s in _localSongs) s.id: s,
    };
    map.addAll(_knownOnlineTracks);
    return map;
  }

  // ---- Smart Lists & Speed Dial (Local + Online Unified) ----

  List<NeodymTrack> get likedSongs {
    final map = _allTracksById;
    return _likedTrackIds
        .map((id) => map[id])
        .whereType<NeodymTrack>()
        .toList();
  }

  List<NeodymTrack> get pinnedSpeedDialTracks {
    final map = _allTracksById;
    return _pinnedSpeedDialIds
        .map((id) => map[id])
        .whereType<NeodymTrack>()
        .toList();
  }

  bool isPinnedToSpeedDial(int trackId) =>
      _pinnedSpeedDialIds.contains(trackId);

  List<NeodymTrack> get recentlyPlayed {
    final map = _allTracksById;
    final entries = _historyByTrackId.values.toList()
      ..sort((a, b) => b.lastPlayedAtMs.compareTo(a.lastPlayedAtMs));
    return entries
        .map((e) => map[e.trackId])
        .whereType<NeodymTrack>()
        .take(30)
        .toList();
  }

  /// Complete chronological play history records (newest first) for [HistoryScreen]
  /// and [ListeningStatsScreen].
  List<(NeodymTrack, PlayHistoryEntry)> get playHistoryEntries {
    final map = _allTracksById;
    final entries = _historyByTrackId.values.toList()
      ..sort((a, b) => b.lastPlayedAtMs.compareTo(a.lastPlayedAtMs));
    return [
      for (final entry in entries)
        if (map[entry.trackId] != null) (map[entry.trackId]!, entry),
    ];
  }

  /// Clears all listening history entries in SQLite and in memory.
  Future<void> clearPlayHistory() async {
    _historyByTrackId.clear();
    _lastRecordedTrackId = null;
    notifyListeners();
    await database.clearPlayHistory();
  }

  /// Removes a single track from listening history.
  Future<void> removePlayHistoryItem(int trackId) async {
    if (_historyByTrackId.remove(trackId) != null) {
      notifyListeners();
    }
    await database.removePlayHistoryEntry(trackId);
  }

  /// Records a search query unless `Pause search history` is enabled in Privacy.
  Future<void> recordSearchQueryIfAllowed(String rawQuery) async {
    final cleaned = rawQuery.trim();
    if (cleaned.isEmpty || playerPrefs.pauseSearchHistory) return;
    _searchHistory.removeWhere(
      (q) => q.toLowerCase() == cleaned.toLowerCase(),
    );
    _searchHistory.insert(0, cleaned);
    if (_searchHistory.length > 25) {
      _searchHistory.removeRange(25, _searchHistory.length);
    }
    notifyListeners();
    await database.recordSearchQuery(cleaned);
  }

  Future<void> removeSearchHistoryQuery(String query) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return;
    _searchHistory.removeWhere(
      (q) => q.toLowerCase() == cleaned.toLowerCase(),
    );
    notifyListeners();
    await database.removeSearchQuery(cleaned);
  }

  Future<void> clearSearchHistory() async {
    _searchHistory.clear();
    notifyListeners();
    await database.clearSearchHistory();
  }

  List<NeodymTrack> get continueListening => recentlyPlayed;

  List<NeodymTrack> get mostPlayed {
    final map = _allTracksById;
    final entries = _historyByTrackId.values.toList()
      ..sort((a, b) {
        final byCount = b.playCount.compareTo(a.playCount);
        if (byCount != 0) return byCount;
        return b.lastPlayedAtMs.compareTo(a.lastPlayedAtMs);
      });
    return entries
        .map((e) => map[e.trackId])
        .whereType<NeodymTrack>()
        .take(20)
        .toList();
  }

  List<NeodymTrack> get recentlyAdded {
    final sorted = List<NeodymTrack>.from(_localSongs)
      ..sort((a, b) => (b.dateAdded ?? b.id).compareTo(a.dateAdded ?? a.id));
    return sorted.take(30).toList();
  }

  List<NeodymTrack> get offlineDownloads =>
      localRepository.downloadedOfflineTracks(_knownOnlineTracks.values);

  /// Strictly online Quick Picks from [OnlineMusicRepository] (never mixes local device files).
  List<NeodymTrack> get quickPicks {
    return _currentHomeFeed.quickPicks
        .map((t) => _knownOnlineTracks[t.id] ?? t)
        .toList(growable: false);
  }

  /// Strictly online Trending & New Releases tailored to device/content `hl` & `gl`.
  List<NeodymTrack> get trendingReleases {
    return _currentHomeFeed.trendingReleases
        .map((t) => _knownOnlineTracks[t.id] ?? t)
        .toList(growable: false);
  }

  /// Rich YouTube Music / Metrolist-style extended Home shelves (`New releases`,
  /// `SERUPA DENGAN <Artist>`, `SERUPA DENGAN <Song>`, `Today's International
  /// hits`, `Trending community playlists`, `All Time Hits`, `Covers & remixes`).
  List<HomeDiscoveryShelf> get homeExtraShelves {
    return _currentHomeFeed.extraShelves
        .map(
          (shelf) => HomeDiscoveryShelf(
            id: shelf.id,
            title: shelf.title,
            eyebrow: shelf.eyebrow,
            avatarUrl: shelf.avatarUrl,
            artistBrowseId: shelf.artistBrowseId,
            kind: shelf.kind,
            tracks: shelf.tracks
                .map((t) => _knownOnlineTracks[t.id] ?? t)
                .toList(growable: false),
            catalogItems: shelf.catalogItems,
          ),
        )
        .where((s) => s.hasContent)
        .toList(growable: false);
  }

  /// Local/offline-playable Liked Songs for Offline Mode & Library Playlists.
  List<NeodymTrack> get localLikedSongs =>
      likedSongs.where((t) => !t.isOnline || t.isDownloadedOffline).toList();

  /// Local/offline-playable Most Played tracks for Offline Mode.
  List<NeodymTrack> get localMostPlayed =>
      mostPlayed.where((t) => !t.isOnline || t.isDownloadedOffline).toList();

  int playCountOf(int trackId) => _historyByTrackId[trackId]?.playCount ?? 0;

  bool isFavorite(int trackId) => _likedTrackIds.contains(trackId);

  bool isTrackDownloaded(NeodymTrack track) {
    if (!track.isOnline) return true;
    final known = _knownOnlineTracks[track.id];
    return (known?.isDownloadedOffline ?? false) || track.isDownloadedOffline;
  }

  // ---- Sleep Timer (Isolated ValueNotifier — zero global rebuilds!) ----

  bool _stopAfterCurrentTrack = false;

  void setSleepTimer(Duration duration) {
    _sleepTimerTicker?.cancel();
    _stopAfterCurrentTrack = false;
    _sleepTimerEndsAt = DateTime.now().add(duration);
    sleepTimerRemaining.value = duration;

    _sleepTimerTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      final endsAt = _sleepTimerEndsAt;
      if (endsAt == null) {
        timer.cancel();
        sleepTimerRemaining.value = null;
        return;
      }
      final remaining = endsAt.difference(DateTime.now());
      if (playerPrefs.sleepFadeOut &&
          remaining.inSeconds > 0 &&
          remaining.inSeconds <= 5) {
        final factor = remaining.inSeconds / 5.0;
        audioHandler.setMediaVolume(
          (audioHandler.currentVolume * factor).clamp(0.05, 1.0),
        );
      }
      if (remaining <= Duration.zero) {
        timer.cancel();
        _sleepTimerEndsAt = null;
        sleepTimerRemaining.value = null;
        _sleepTimerCompletedOnce = true;
        if (playerPrefs.stopAtEndOfSong) {
          _stopAfterCurrentTrack = true;
        } else {
          audioHandler.pause();
        }
      } else {
        sleepTimerRemaining.value = remaining;
      }
    });
  }

  void cancelSleepTimer() {
    _sleepTimerTicker?.cancel();
    _sleepTimerEndsAt = null;
    _stopAfterCurrentTrack = false;
    sleepTimerRemaining.value = null;
  }

  // ---- Strict Repository-Separated Views (Library vs Search) ----

  /// Physical device songs filtered ONLY by Library's codec & Hi-Res chips
  /// (completely independent of Search tab's online query).
  List<NeodymTrack> get libraryDeviceSongs => localRepository.filterDeviceSongs(
    format: _selectedFormat,
    hiResOnly: _hiResOnly,
  );

  /// Physical device albums filtered ONLY by Library's Hi-Res chip.
  List<NeodymAlbum> get libraryDeviceAlbums =>
      localRepository.filterDeviceAlbums(hiResOnly: _hiResOnly);

  /// Physical device folders filtered ONLY by Library's Hi-Res chip.
  List<NeodymFolder> get libraryDeviceFolders =>
      localRepository.filterDeviceFolders(hiResOnly: _hiResOnly);

  /// Strictly online tracks for Search > Online tab (NEVER includes local device files).
  List<NeodymTrack> get onlineSearchTracks {
    if (_searchQuery.trim().isNotEmpty) {
      return _onlineSearchResults
          .map((t) => _knownOnlineTracks[t.id] ?? t)
          .where((t) => t.isOnline)
          .toList(growable: false);
    }
    final seen = <int>{};
    final merged = <NeodymTrack>[];
    for (final t in [...quickPicks, ...trendingReleases]) {
      if (seen.add(t.id)) merged.add(t);
    }
    return merged;
  }

  /// Strictly local device files for Search > Device tab (NEVER includes online tracks).
  List<NeodymTrack> get deviceSearchTracks => localRepository.filterDeviceSongs(
    query: _searchQuery,
    format: _selectedFormat,
    hiResOnly: _hiResOnly,
  );

  List<NeodymTrack> get filteredLocalSongs => deviceSearchTracks;

  List<NeodymTrack> get filteredSongs {
    final local = deviceSearchTracks;
    final online = onlineSearchTracks;

    return switch (_searchSourceFilter) {
      SearchSourceFilter.local => local,
      SearchSourceFilter.online => online,
      SearchSourceFilter.all => [
        if (_searchQuery.trim().isNotEmpty) ...online,
        ...local,
      ],
    };
  }

  List<NeodymAlbum> get filteredAlbums => localRepository.filterDeviceAlbums(
    query: _searchQuery,
    hiResOnly: _hiResOnly,
  );

  List<NeodymFolder> get filteredFolders => localRepository.filterDeviceFolders(
    query: _searchQuery,
    hiResOnly: _hiResOnly,
  );

  List<NeodymPlaylist> get customPlaylists {
    final map = _allTracksById;
    return _storedPlaylists.map((record) {
      final tracks = record.trackIds
          .map((id) => map[id])
          .whereType<NeodymTrack>()
          .toList();
      return NeodymPlaylist(
        id: record.id,
        name: record.name,
        tracks: tracks,
        isSystem: false,
        isSmart: false,
      );
    }).toList();
  }

  List<NeodymPlaylist> get smartPlaylists => [
    NeodymPlaylist(
      id: 'smart_liked',
      name: 'Liked Songs',
      tracks: likedSongs,
      isSmart: true,
    ),
    NeodymPlaylist(
      id: 'smart_recent',
      name: 'Recently Played',
      tracks: recentlyPlayed,
      isSmart: true,
    ),
    NeodymPlaylist(
      id: 'smart_added',
      name: 'Recently Added',
      tracks: recentlyAdded,
      isSmart: true,
    ),
    NeodymPlaylist(
      id: 'smart_most_played',
      name: 'Most Played',
      tracks: mostPlayed,
      isSmart: true,
    ),
    NeodymPlaylist(
      id: 'smart_offline',
      name: 'Offline Downloads',
      tracks: offlineDownloads,
      isSmart: true,
    ),
  ];

  List<NeodymPlaylist> get allPlaylists {
    final combined = <NeodymPlaylist>[
      NeodymPlaylist(
        id: 'smart_liked',
        name: 'Liked Songs',
        tracks: likedSongs,
        isSmart: true,
      ),
      if (offlineDownloads.isNotEmpty)
        NeodymPlaylist(
          id: 'smart_offline',
          name: 'Offline Downloads',
          tracks: offlineDownloads,
          isSmart: true,
        ),
      ...customPlaylists,
      ..._systemPlaylists,
    ];

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return combined;
    return combined
        .where((playlist) => playlist.name.toLowerCase().contains(query))
        .toList();
  }

  NeodymPlaylist? findPlaylistById(String id) {
    for (final p in [...smartPlaylists, ...customPlaylists, ..._systemPlaylists]) {
      if (p.id == id) return p;
    }
    return null;
  }

  // ---- Lifecycle & Initialization ----

  Future<void> initialize() async {
    playerPrefs.mobileDataChecker = () => connectivityService.isMobileData;
    NetworkImageCacheService.instance.configure(
      dataSaverGetter: () => playerPrefs.effectiveDataSaver,
    );
    audioHandler.setStreamCacheDirectory(storageCacheService.streamCacheDir);
    await database.init();
    await playerPrefs.initialize(startAlarmTicker: autoFetchHomeMood);
    await listenTogetherService.initialize();
    await _reloadDatabaseState();
    _syncDspWithEngine();
    _syncPlayerPreferencesWithEngine();

    _permissionState = await localRepository.checkPermissionStatus();
    notifyListeners();

    if (_permissionState == AudioPermissionState.granted) {
      await scanLibrary();
    }

    await _restorePersistentSessionIfNeeded();

    unawaited(_initConnectivityAndHomeFeed());
    unawaited(_checkInitialSupportedLink());
  }

  Future<void> _checkInitialSupportedLink() async {
    if (kIsWeb || _disposed) return;
    try {
      final link = await _audioSystemChannel.invokeMethod<String>(
        'consumeInitialLink',
      );
      if (link != null && link.trim().isNotEmpty && !_disposed) {
        await submitOnlineSearch(link.trim());
      }
    } catch (_) {}
  }

  Future<void> _initConnectivityAndHomeFeed() async {
    await connectivityService.initialize();
    if (_disposed) return;
    if (autoFetchHomeMood && isOnline && _currentHomeFeed.isEmpty) {
      await selectMood(_selectedMood);
    }
  }

  void _onConnectivityChanged() {
    if (_disposed) return;
    notifyListeners();
    if (isOnline && _currentHomeFeed.isEmpty && autoFetchHomeMood) {
      unawaited(selectMood(_selectedMood));
    }
  }

  void _onContentRegionChanged() {
    if (_disposed) return;
    if (isOnline && autoFetchHomeMood) {
      unawaited(selectMood(_selectedMood, forceRefresh: true));
    }
  }

  Future<void> _restorePersistentSessionIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (playerPrefs.rememberShuffleRepeat) {
        final savedShuffle = prefs.getBool('neodym_saved_shuffle') ?? false;
        if (savedShuffle && !audioHandler.isShuffleEnabled) {
          await audioHandler.toggleShuffle();
        }
      }
      if (playerPrefs.persistentQueue && audioHandler.currentTrack == null) {
        final rawIds = prefs.getStringList('neodym_saved_queue_ids');
        final savedIdx = prefs.getInt('neodym_saved_queue_index') ?? 0;
        if (rawIds != null && rawIds.isNotEmpty) {
          final map = _allTracksById;
          final restored = rawIds
              .map(int.tryParse)
              .whereType<int>()
              .map((id) => map[id])
              .whereType<NeodymTrack>()
              .where((t) => !t.isOnline || t.uri.isNotEmpty)
              .toList();
          if (restored.isNotEmpty) {
            await audioHandler.setQueueAndPlay(
              restored,
              initialIndex: savedIdx.clamp(0, restored.length - 1),
              autoPlay: false,
            );
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _savePersistentQueueState(
    List<NeodymTrack> tracks,
    int index,
  ) async {
    if (!playerPrefs.persistentQueue && !playerPrefs.rememberShuffleRepeat) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (playerPrefs.persistentQueue) {
        await prefs.setStringList(
          'neodym_saved_queue_ids',
          tracks.take(100).map((t) => t.id.toString()).toList(),
        );
        await prefs.setInt('neodym_saved_queue_index', index);
      }
      if (playerPrefs.rememberShuffleRepeat) {
        await prefs.setBool(
          'neodym_saved_shuffle',
          audioHandler.isShuffleEnabled,
        );
      }
    } catch (_) {}
  }

  Future<void> _reloadDatabaseState() async {
    final onlineTracks = await database.getAllOnlineTracks();
    _knownOnlineTracks.clear();
    for (final t in onlineTracks) {
      var normalized = t;
      if (t.isDownloadedOffline &&
          t.offlineFilePath != null &&
          t.offlineFilePath!.isNotEmpty &&
          !kIsWeb) {
        final f = File(t.offlineFilePath!);
        if (!f.existsSync() ||
            f.lengthSync() <= StorageCacheService.minValidOfflineAudioBytes) {
          normalized = t.copyWith(
            isDownloadedOffline: false,
            offlineFilePath: '',
            filePath: '',
            uri: '',
          );
        }
      }
      _knownOnlineTracks[normalized.id] = normalized;
    }

    final liked = await database.getLikedSongIds();
    _likedTrackIds
      ..clear()
      ..addAll(liked);

    final pinned = await database.getPinnedSpeedDialIds();
    _pinnedSpeedDialIds
      ..clear()
      ..addAll(pinned);

    final history = await database.getAllPlayHistory();
    _historyByTrackId
      ..clear()
      ..addEntries(history.map((e) => MapEntry(e.trackId, e)));

    _storedPlaylists = await database.getCustomPlaylists();

    final subscribed = await database.getSubscribedArtists();
    _subscribedArtists
      ..clear()
      ..addAll(subscribed);

    final searches = await database.getSearchHistory();
    _searchHistory
      ..clear()
      ..addAll(searches);

    notifyListeners();
  }

  /// Public hook to reload SQLite library state (e.g. immediately after Restore).
  Future<void> reloadFromDatabase() => _reloadDatabaseState();

  void _syncPlayerPreferencesWithEngine() {
    audioHandler.applyPlayerPreferences(
      skipSilence: playerPrefs.skipSilence || playerPrefs.instantSkipSilence,
      audioNormalization: playerPrefs.audioNormalization,
      loudnessTargetDb: playerPrefs.loudnessLevel.lufsDb,
      pauseWhenMuted: playerPrefs.pauseWhenMuted,
      resumeOnBluetoothConnect: playerPrefs.resumeOnBluetoothConnect,
      autoSkipOnError: playerPrefs.autoSkipOnError,
      stopMusicOnTaskRemoval: playerPrefs.stopMusicOnTaskRemoval,
      crossfadeEnabled: playerPrefs.crossfadeEnabled,
      crossfadeSeconds: playerPrefs.crossfadeSeconds,
      enableVarispeed: playerPrefs.enableVarispeed,
    );
  }

  void _handleMusicAlarmTriggered(MusicAlarmItem alarm) {
    final targetPlaylist = findPlaylistById(alarm.playlistId);
    final tracks = targetPlaylist != null && targetPlaylist.tracks.isNotEmpty
        ? targetPlaylist.tracks
        : allSongs;
    if (tracks.isNotEmpty) {
      unawaited(
        playTracks(
          tracks,
          initialIndex: 0,
          shuffle: playerPrefs.shufflePlaylistFirst,
          sourceName: alarm.playlistName,
        ),
      );
    }
  }

  void _syncDspWithEngine() {
    final s = themeController.settings;
    audioHandler.applyDspSettings(
      hiResDirectMode: s.hiResDirectMode,
      eqBandGains: s.eqBandGains,
      bassBoost: s.bassBoost,
      reverb: s.reverb,
      virtualizer: s.virtualizer,
    );
    final activeTrack = audioHandler.currentTrack;
    if ((s.adaptiveAlbumGlow || s.uiStyle == NeodymUiStyle.materialTonal) &&
        themeController.activeThumbnailColor == null &&
        activeTrack != null &&
        !_disposed) {
      unawaited(
        themeController.updateAdaptiveGlowFromTrack(
          activeTrack,
          httpClient: onlineMusicService.httpClient,
        ),
      );
    }
  }

  Future<void> _onActiveTrackChanged(NeodymTrack? track) async {
    if (track == null || _disposed) return;
    if (_stopAfterCurrentTrack && _lastRecordedTrackId != track.id) {
      _stopAfterCurrentTrack = false;
      await audioHandler.pause();
      return;
    }
    audioHandler.setCurrentTrackLiked(isFavorite(track.id));

    if (track.isOnline) {
      _knownOnlineTracks[track.id] = track;
      await database.upsertOnlineTrack(track);
      if (_disposed) return;
    }

    if (_lastRecordedTrackId != track.id) {
      _lastRecordedTrackId = track.id;
      _historyThresholdTimer?.cancel();

      if (!playerPrefs.pauseListenHistory) {
        if (!_historyByTrackId.containsKey(track.id)) {
          await _commitPlayHistory(track.id);
          if (_disposed) return;
        } else {
          final delaySecs = playerPrefs.historyDurationSeconds.clamp(10, 120);
          _historyThresholdTimer = Timer(Duration(seconds: delaySecs), () {
            if (!_disposed &&
                !playerPrefs.pauseListenHistory &&
                audioHandler.currentTrack?.id == track.id &&
                audioHandler.isPlaying) {
              unawaited(_commitPlayHistory(track.id));
            }
          });
        }
      }
    }

    if (!_disposed) {
      unawaited(
        themeController.updateAdaptiveGlowFromTrack(
          track,
          httpClient: onlineMusicService.httpClient,
        ),
      );
    }
  }

  Future<void> _commitPlayHistory(int trackId) async {
    if (_disposed) return;
    await database.recordPlay(trackId);
    if (_disposed) return;
    final prev = _historyByTrackId[trackId];
    _historyByTrackId[trackId] = PlayHistoryEntry(
      trackId: trackId,
      playCount: (prev?.playCount ?? 0) + 1,
      lastPlayedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
  }

  Future<void> requestPermissionAndScan() async {
    _errorMessage = null;
    _permissionState = await localRepository.requestPermission();
    notifyListeners();

    if (_permissionState == AudioPermissionState.granted) {
      await scanLibrary();
    }
  }

  Future<void> openSettings() async {
    await localRepository.openSystemSettings();
  }

  Future<void> scanLibrary() async {
    _isScanning = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await localRepository.scanDeviceLibrary(database: database);
    } catch (e) {
      _errorMessage = 'Failed to scan local audio: $e';
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  // ---- Dynamic YouTube Music Home Recommendations (Two-Tier Cached) ----

  Future<void> selectMood(NeodymMood mood, {bool forceRefresh = false}) async {
    _selectedMood = mood;
    final token = ++_homeFeedToken;
    final hl = playerPrefs.effectiveContentLanguageCode;
    final gl = playerPrefs.effectiveContentCountryCode;

    // 1. Instant hot memory / SharedPreferences cache hit (0ms tab & chip switches)
    final cached = await onlineRepository.loadCachedFeed(
      mood: mood,
      hl: hl,
      gl: gl,
    );
    if (token != _homeFeedToken || _disposed) return;

    if (cached != null && !cached.isEmpty) {
      _currentHomeFeed = cached;
      if (!forceRefresh &&
          cached.isFresh(ttlMs: onlineRepository.effectiveHomeCacheTtlMs)) {
        _isLoadingMood = false;
        notifyListeners();
        return;
      }
      notifyListeners();
    }

    if (!isOnline) {
      _isLoadingMood = false;
      notifyListeners();
      return;
    }

    _isLoadingMood = cached == null || cached.isEmpty || forceRefresh;
    notifyListeners();

    try {
      final feed = await onlineRepository.fetchHomeFeed(
        mood: mood,
        hl: hl,
        gl: gl,
        forceRefresh: forceRefresh,
      );
      if (token != _homeFeedToken || _disposed) return;
      if (!feed.isEmpty) {
        _currentHomeFeed = feed;
        for (final track in [
          ...feed.quickPicks,
          ...feed.trendingReleases,
          for (final shelf in feed.extraShelves) ...shelf.tracks,
        ]) {
          _knownOnlineTracks.putIfAbsent(track.id, () => track);
        }
        if (autoFetchHomeMood &&
            mood == NeodymMood.all &&
            isOnline &&
            (forceRefresh || feed.extraShelves.isEmpty)) {
          unawaited(refreshExtendedHomeShelves(force: forceRefresh));
        }
      }
    } catch (_) {
      // Keep any cached feed gracefully without crashing UI
    } finally {
      if (token == _homeFeedToken && !_disposed) {
        _isLoadingMood = false;
        notifyListeners();
      }
    }
  }

  /// Loads personalized & curated Home discovery shelves (`SERUPA DENGAN`,
  /// community collage playlists, regional spotlight, classics, covers/remixes)
  /// asynchronously and caches them alongside the Home feed.
  Future<void> refreshExtendedHomeShelves({bool force = false}) async {
    if (_disposed || !isOnline) return;
    if (!force && _currentHomeFeed.extraShelves.isNotEmpty) return;
    final token = _homeFeedToken;
    final hl = playerPrefs.effectiveContentLanguageCode;
    final gl = playerPrefs.effectiveContentCountryCode;

    try {
      final seeds = <NeodymTrack>[
        ...continueListening,
        ...likedSongs,
        ...quickPicks,
      ];
      final shelves = await onlineMusicService.fetchExtendedHomeShelves(
        hl: hl,
        gl: gl,
        seedArtists: seeds,
        subscribedArtists: _subscribedArtists,
      );
      if (_disposed || token != _homeFeedToken || shelves.isEmpty) return;
      for (final shelf in shelves) {
        for (final track in shelf.tracks) {
          _knownOnlineTracks.putIfAbsent(track.id, () => track);
        }
      }
      final updated = _currentHomeFeed.copyWith(extraShelves: shelves);
      _currentHomeFeed = updated;
      unawaited(
        onlineRepository.cacheExtraShelves(
          mood: _selectedMood,
          hl: hl,
          gl: gl,
          updatedFeed: updated,
        ),
      );
      notifyListeners();
    } catch (_) {}
  }

  // ---- Strict Search Tab Controls (Online vs Device) ----

  void setSearchTabMode(SearchTabMode mode) {
    if (_searchTabMode == mode) return;
    _searchTabMode = mode;
    _searchSourceFilter = mode == SearchTabMode.online
        ? SearchSourceFilter.online
        : SearchSourceFilter.local;
    notifyListeners();

    if (mode == SearchTabMode.online) {
      final trimmed = _searchQuery.trim();
      if (trimmed.isNotEmpty &&
          _onlineSearchResults.isEmpty &&
          !_isSearchingOnline) {
        unawaited(submitOnlineSearch(trimmed));
      } else if (trimmed.isEmpty &&
          _currentHomeFeed.isEmpty &&
          !_isLoadingMood &&
          isOnline) {
        unawaited(selectMood(_selectedMood));
      }
    }
  }

  void setSearchQuery(String value) {
    if (_searchQuery == value) return;
    _searchQuery = value;
    _searchDebounceTimer?.cancel();

    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _onlineSearchToken++;
      _onlineSearchResults = [];
      _onlineArtistSearchResults = [];
      _isSearchingOnline = false;
      _onlineSearchFailed = false;
      notifyListeners();
      return;
    }

    // Never auto-search online while the user is still typing; online search
    // runs strictly when the user taps the Search/Cari button or submits.
    _onlineSearchFailed = false;
    notifyListeners();
  }

  void setSearchSourceFilter(SearchSourceFilter filter) {
    if (_searchSourceFilter == filter) return;
    _searchSourceFilter = filter;
    _searchTabMode = filter == SearchSourceFilter.local
        ? SearchTabMode.device
        : SearchTabMode.online;
    notifyListeners();

    if (filter == SearchSourceFilter.online ||
        filter == SearchSourceFilter.all) {
      final trimmed = _searchQuery.trim();
      if (trimmed.isNotEmpty &&
          _onlineSearchResults.isEmpty &&
          !_isSearchingOnline) {
        unawaited(submitOnlineSearch(trimmed));
      } else if (filter == SearchSourceFilter.online &&
          trimmed.isEmpty &&
          _currentHomeFeed.isEmpty &&
          !_isLoadingMood &&
          isOnline) {
        unawaited(selectMood(_selectedMood, forceRefresh: true));
      }
    }
  }

  void setSelectedFormat(String? format) {
    if (_selectedFormat == format) return;
    _selectedFormat = format;
    notifyListeners();
  }

  void setHiResOnly(bool enabled) {
    if (_hiResOnly == enabled) return;
    _hiResOnly = enabled;
    notifyListeners();
  }

  void setOnlineSearchPlatform(OnlineSearchPlatform platform) {
    if (_selectedOnlinePlatform == platform) return;
    _selectedOnlinePlatform = platform;
    notifyListeners();
    final trimmed = _searchQuery.trim();
    if (trimmed.isNotEmpty && _searchTabMode == SearchTabMode.online) {
      unawaited(submitOnlineSearch(trimmed));
    }
  }

  Future<int> submitOnlineSearch(String query) async {
    _searchDebounceTimer?.cancel();
    final cleaned = query.trim();
    _searchQuery = cleaned;
    final token = ++_onlineSearchToken;

    if (cleaned.isEmpty) {
      _onlineSearchResults = [];
      _onlineArtistSearchResults = [];
      _isSearchingOnline = false;
      _isLoadingMoreSearch = false;
      _hasMoreOnlineSearch = false;
      _onlineSearchOffset = 0;
      _onlineSearchFailed = false;
      notifyListeners();
      return 0;
    }

    _isSearchingOnline = true;
    _isLoadingMoreSearch = false;
    _hasMoreOnlineSearch = true;
    _onlineSearchOffset = 35;
    _onlineSearchFailed = false;
    notifyListeners();
    unawaited(recordSearchQueryIfAllowed(cleaned));

    try {
      final shouldSearchArtists =
          _selectedOnlinePlatform == OnlineSearchPlatform.all ||
          _selectedOnlinePlatform == OnlineSearchPlatform.youtubeMusic;
      final artistsFuture = shouldSearchArtists &&
              !OnlineMusicService.isExternalPlaylistLink(cleaned)
          ? onlineMusicService
                .searchOnlineArtists(cleaned, limit: 3)
                .catchError((_) => const <OnlineCatalogItem>[])
          : Future.value(const <OnlineCatalogItem>[]);
      final results = await onlineRepository.searchOnlineOnly(
        cleaned,
        platform: _selectedOnlinePlatform,
      );
      final artistHits = await artistsFuture;
      if (token != _onlineSearchToken || _disposed) return 0;
      _onlineArtistSearchResults = artistHits;
      _onlineSearchResults = results
          .map((t) => _knownOnlineTracks[t.id] ?? t)
          .toList();
      for (final track in _onlineSearchResults) {
        _knownOnlineTracks.putIfAbsent(track.id, () => track);
      }
      _hasMoreOnlineSearch = _onlineSearchResults.length >= 10;
      return _onlineSearchResults.length;
    } catch (_) {
      if (token != _onlineSearchToken || _disposed) return 0;
      _onlineSearchResults = const [];
      _onlineArtistSearchResults = const [];
      _hasMoreOnlineSearch = false;
      _onlineSearchFailed = true;
      return 0;
    } finally {
      if (token == _onlineSearchToken && !_disposed) {
        _isSearchingOnline = false;
        notifyListeners();
      }
    }
  }

  /// Appends additional paginated search results as the user scrolls deeper
  /// in the Search tab so matching songs are never capped.
  Future<int> loadMoreOnlineSearch() async {
    final cleaned = _searchQuery.trim();
    if (cleaned.isEmpty ||
        _isSearchingOnline ||
        _isLoadingMoreSearch ||
        !_hasMoreOnlineSearch ||
        !isOnline ||
        _disposed) {
      return 0;
    }

    final token = _onlineSearchToken;
    _isLoadingMoreSearch = true;
    notifyListeners();

    try {
      final more = await onlineRepository.searchMoreOnlineOnly(
        cleaned,
        platform: _selectedOnlinePlatform,
        offset: _onlineSearchOffset,
        limit: 40,
      );
      if (token != _onlineSearchToken || _disposed) return 0;

      final existingIds = <int>{for (final t in _onlineSearchResults) t.id};
      final existingSigs = <String>{
        for (final t in _onlineSearchResults) _normalizedTrackSignature(t),
      };

      var added = 0;
      final updated = List<NeodymTrack>.from(_onlineSearchResults);
      for (final raw in more) {
        final track = _knownOnlineTracks[raw.id] ?? raw;
        final sig = _normalizedTrackSignature(track);
        if (!existingIds.add(track.id) || !existingSigs.add(sig)) continue;
        _knownOnlineTracks.putIfAbsent(track.id, () => track);
        updated.add(track);
        added++;
      }

      _onlineSearchResults = updated;
      _onlineSearchOffset += 35;
      _hasMoreOnlineSearch = added > 0;
      return added;
    } catch (_) {
      return 0;
    } finally {
      if (token == _onlineSearchToken && !_disposed) {
        _isLoadingMoreSearch = false;
        notifyListeners();
      }
    }
  }

  static String _normalizedTrackSignature(NeodymTrack track) =>
      '${track.title.toLowerCase().trim()}|${track.artist.toLowerCase().trim()}';

  /// Plays a single tapped Search song immediately at index 0, then fetches and
  /// appends a randomized, genre-relevant Up Next AutoMix queue in the
  /// background (NEVER triggering [OfflineDownloadService]).
  Future<bool> playSearchTrackWithAutoMix(NeodymTrack seed) async {
    final ok = await playTracks(
      [seed],
      initialIndex: 0,
      sourceName: 'AutoMix • ${seed.title}',
    );
    if (!ok || _disposed) return false;

    if (_sessionAutoMixSignatures.length > 120) {
      _sessionAutoMixSignatures.clear();
    }
    _sessionAutoMixSignatures.add(_normalizedTrackSignature(seed));

    final queueGen = _onlineQueueGen;
    final mixGen = ++_autoMixGen;
    unawaited(
      _populateGenreAutoMixUpNext(seed, queueGen: queueGen, mixGen: mixGen),
    );
    return true;
  }

  Future<void> _populateGenreAutoMixUpNext(
    NeodymTrack seed, {
    required int queueGen,
    required int mixGen,
  }) async {
    try {
      final List<NeodymTrack> mixTracks;
      if (!seed.isOnline || !isOnline) {
        final sameArtist = _localSongs
            .where(
              (t) =>
                  t.id != seed.id &&
                  t.artist.toLowerCase().trim() ==
                      seed.artist.toLowerCase().trim(),
            )
            .toList()
          ..shuffle(Random());
        final sameFolder = _localSongs
            .where(
              (t) =>
                  t.id != seed.id &&
                  t.folderPath == seed.folderPath &&
                  t.artist.toLowerCase().trim() !=
                      seed.artist.toLowerCase().trim(),
            )
            .toList()
          ..shuffle(Random());
        final others = _localSongs
            .where(
              (t) =>
                  t.id != seed.id &&
                  t.folderPath != seed.folderPath &&
                  t.artist.toLowerCase().trim() !=
                      seed.artist.toLowerCase().trim(),
            )
            .toList()
          ..shuffle(Random());
        mixTracks = [...sameArtist, ...sameFolder, ...others].take(20).toList();
      } else {
        mixTracks = await onlineRepository.unifiedSearchService
            .fetchGenreRelevantAutoMix(
              seed,
              limit: 24,
              excludeSignatures: _sessionAutoMixSignatures,
            );
      }

      if (_disposed ||
          queueGen != _onlineQueueGen ||
          mixGen != _autoMixGen ||
          mixTracks.isEmpty) {
        return;
      }

      final existingIds = <int>{
        for (final t in audioHandler.activeQueue) t.id,
      };
      for (final raw in mixTracks) {
        if (_disposed || queueGen != _onlineQueueGen || mixGen != _autoMixGen) {
          return;
        }
        if (!existingIds.add(raw.id)) continue;
        final item = raw.isOnline
            ? (_asVerifiedLocalOfflineTrack(raw) ?? raw)
            : raw;
        if (item.isOnline) {
          _knownOnlineTracks.putIfAbsent(item.id, () => item);
        }
        _sessionAutoMixSignatures.add(_normalizedTrackSignature(item));
        await audioHandler.appendTrackToQueue(item);
      }
      if (!_disposed) {
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _appendEndlessGenreAutoMix(NeodymTrack current) async {
    if (_disposed || !isOnline) return;
    try {
      final nextBatch = await onlineRepository.unifiedSearchService
          .fetchGenreRelevantAutoMix(
            current,
            limit: 20,
            excludeSignatures: _sessionAutoMixSignatures,
          );
      if (_disposed) return;
      if (nextBatch.isEmpty) {
        await startRadioForTrack(current, appendOnly: true);
        return;
      }

      ++_onlineQueueGen;
      _activeSourceName = 'AutoMix • ${current.title}';
      final firstNext = nextBatch.first;
      final playable = firstNext.isOnline
          ? (_asVerifiedLocalOfflineTrack(firstNext) ??
                await _resolvePlayableTrack(firstNext))
          : firstNext;
      if (playable == null || _disposed) return;

      _sessionAutoMixSignatures.add(_normalizedTrackSignature(playable));
      await audioHandler.appendTrackToQueue(playable);
      for (final raw in nextBatch.skip(1)) {
        if (_disposed) return;
        final item = raw.isOnline
            ? (_asVerifiedLocalOfflineTrack(raw) ?? raw)
            : raw;
        if (item.isOnline) {
          _knownOnlineTracks.putIfAbsent(item.id, () => item);
        }
        _sessionAutoMixSignatures.add(_normalizedTrackSignature(item));
        await audioHandler.appendTrackToQueue(item);
      }
      await audioHandler.skipToNext();
    } catch (_) {
      if (!_disposed) {
        await startRadioForTrack(current, appendOnly: true);
      }
    }
  }

  void _handleQueueCompleted() {
    if (_disposed) return;
    if (!playerPrefs.autoRadioQueue && !playerPrefs.autoplay) return;
    final current = audioHandler.currentTrack;
    if (current == null || !isOnline) return;
    unawaited(_appendEndlessGenreAutoMix(current));
  }

  /// Starts an ad-free Radio queue of 15–20 related songs inspired by [seed]
  /// (combining local same-artist tracks + YouTube Music & Deezer recommendations).
  Future<int> startRadioForTrack(
    NeodymTrack seed, {
    bool appendOnly = false,
  }) async {
    final seenSignatures = <String>{
      '${seed.title.toLowerCase().trim()}|${seed.artist.toLowerCase().trim()}',
    };
    final related = <NeodymTrack>[];

    void addUnique(Iterable<NeodymTrack> candidates) {
      for (final c in candidates) {
        if (c.id == seed.id) continue;
        final sig =
            '${c.title.toLowerCase().trim()}|${c.artist.toLowerCase().trim()}';
        if (seenSignatures.add(sig)) {
          related.add(c);
          if (related.length >= 19) break;
        }
      }
    }

    // 1. Local tracks by same artist
    addUnique(
      _localSongs.where(
        (t) => t.artist.toLowerCase() == seed.artist.toLowerCase(),
      ),
    );

    // 2. Online related mix & artist essentials (15–20 tracks total)
    if (isOnline && related.length < 18) {
      final onlineFetches = await Future.wait<List<NeodymTrack>>([
        onlineMusicService
            .searchOnline('${seed.title} ${seed.artist} mix audio', limit: 16)
            .catchError((_) => const <NeodymTrack>[]),
        onlineRepository.unifiedSearchService
            .searchDeezer(seed.artist, limit: 10)
            .catchError((_) => const <NeodymTrack>[]),
      ]);
      addUnique(onlineFetches[0]);
      if (related.length < 18) {
        addUnique(onlineFetches[1]);
      }
    }

    if (related.isEmpty) return 0;

    final radioLabel = 'Radio • ${seed.title}';
    _activeSourceName = radioLabel;

    if (appendOnly) {
      ++_onlineQueueGen;
      final firstNext = related.first;
      final playable = firstNext.isOnline
          ? await _resolvePlayableTrack(firstNext)
          : firstNext;
      if (playable == null || _disposed) return 0;
      await audioHandler.appendTrackToQueue(playable);
      for (final item in related.skip(1)) {
        if (item.isOnline) {
          _knownOnlineTracks.putIfAbsent(item.id, () => item);
        }
        await audioHandler.appendTrackToQueue(item);
      }
      await audioHandler.skipToNext();
      return related.length;
    }

    final radioQueue = <NeodymTrack>[
      ...related.take(18),
    ];
    await playTracks(
      radioQueue,
      initialIndex: 0,
      sourceName: radioLabel,
    );
    return radioQueue.length;
  }

  Future<String?> loadLyricsForTrack(NeodymTrack track) async {
    if (!track.isOnline && track.filePath.isNotEmpty) {
      return libraryService.readEmbeddedLyrics(track.filePath);
    }
    return null;
  }

  /// Returns a verified local-disk copy of [track] if it is a device file or
  /// a valid (>100 KB) offline downloaded song, so Airplane Mode playback plays
  /// instantaneously via `AudioSource.file(...)` with zero network calls.
  NeodymTrack? _asVerifiedLocalOfflineTrack(NeodymTrack track) {
    if (!track.isOnline) return track;
    final known = _knownOnlineTracks[track.id] ?? track;
    String? verifiedPath;

    final candidatePath = known.offlineFilePath?.isNotEmpty == true
        ? known.offlineFilePath
        : (known.filePath.isNotEmpty ? known.filePath : null);
    if (candidatePath != null && candidatePath.isNotEmpty && !kIsWeb) {
      final f = File(candidatePath);
      if (f.existsSync() &&
          f.lengthSync() > StorageCacheService.minValidOfflineAudioBytes) {
        verifiedPath = candidatePath;
      }
    }

    verifiedPath ??= storageCacheService.getOfflineOnlyAudioPath(
      known.sourceId,
    );
    if (verifiedPath == null) return null;

    final localArt =
        known.localArtworkPath ??
        (known.sourceId != null
            ? storageCacheService.getLocalArtworkPath(known.sourceId!)
            : null);

    return known.copyWith(
      isDownloadedOffline: true,
      offlineFilePath: verifiedPath,
      filePath: verifiedPath,
      uri: Uri.file(verifiedPath).toString(),
      localArtworkPath: localArt,
    );
  }

  /// Smart 1x mid-track stream recovery invoked by [NeodymAudioHandler] if an
  /// active online stream drops unexpectedly before track completion.
  Future<bool> _recoverActiveOnlineStream(
    NeodymTrack track,
    Duration resumePosition,
  ) async {
    if (_isRecovering || _disposed || !track.isOnline) return false;
    final sourceId = track.sourceId;
    if (sourceId == null || sourceId.isEmpty) return false;

    _isRecovering = true;
    isResolvingStreamNotifier.value = true;
    resolvingTrackIdNotifier.value = track.id;

    try {
      onlineMusicService.audioResolver.invalidateTrackCache(track);
      final resolved = await onlineRepository
          .resolveTrackStream(track, forceRefresh: true)
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
      if (resolved == null || _disposed) return false;

      audioHandler.registerResolvedStream(track.id, resolved);
      final localArt =
          track.localArtworkPath ??
          storageCacheService.getLocalArtworkPath(sourceId);
      final refreshed = track.copyWith(
        uri: resolved.uri.toString(),
        format: resolved.codec,
        localArtworkPath: localArt,
        techInfo: AudioTechInfo(
          codec: resolved.codec,
          bitrateKbps: resolved.bitrateKbps,
        ),
      );
      await audioHandler.reloadCurrentTrackAtPosition(
        refreshed,
        resumePosition,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      _isRecovering = false;
      isResolvingStreamNotifier.value = false;
      resolvingTrackIdNotifier.value = null;
    }
  }

  /// On-demand single-track resolver invoked by [NeodymAudioHandler] when the
  /// user advances (Next / Prev / Queue tap) to an unresolved online song in
  /// a full playlist queue. Never triggers [OfflineDownloadService].
  Future<NeodymTrack?> _resolveOnlineTrackForQueue(NeodymTrack track) async {
    if (_disposed) return null;
    final verifiedLocal = _asVerifiedLocalOfflineTrack(track);
    if (verifiedLocal != null) return verifiedLocal;

    _isLoadingStream = true;
    _loadingTrackId = track.id;
    isResolvingStreamNotifier.value = true;
    resolvingTrackIdNotifier.value = track.id;

    try {
      final resolvedPack = await _resolvePlayableTrackWithMeta(track);
      if (resolvedPack != null) {
        _lastPlaybackUsedPreviewFallback = resolvedPack.isPreviewFallback;
        return resolvedPack.track;
      }
      final emergency = OnlineAudioResolver.buildImmediatePreviewFallback(
        track,
      );
      if (emergency != null) {
        audioHandler.registerResolvedStream(track.id, emergency);
        _lastPlaybackUsedPreviewFallback = true;
        return track.copyWith(
          uri: emergency.uri.toString(),
          format: emergency.codec,
          techInfo: AudioTechInfo(
            codec: emergency.codec,
            bitrateKbps: emergency.bitrateKbps,
          ),
        );
      }
      return null;
    } finally {
      if (_loadingTrackId == track.id) {
        _isLoadingStream = false;
        _loadingTrackId = null;
        isResolvingStreamNotifier.value = false;
        resolvingTrackIdNotifier.value = null;
      }
    }
  }

  // ---- Playback (Local, Cached, Offline-Saved, & Online Ad-Free Stream) ----

  Future<bool> playTracks(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
    String? sourceName,
  }) async {
    if (tracks.isEmpty) return false;

    final clampedRequestedIdx = initialIndex.clamp(0, tracks.length - 1);
    final requestedTrack = tracks[clampedRequestedIdx];

    // Prepare the full playlist list: map verified local/offline tracks directly
    // to their local files and keep every online track in the queue (NO downloads).
    final prepared = <NeodymTrack>[];
    for (final t in tracks) {
      if (!t.isOnline) {
        if (t.uri.isNotEmpty || t.filePath.isNotEmpty) {
          prepared.add(t);
        }
      } else {
        _knownOnlineTracks.putIfAbsent(t.id, () => t);
        prepared.add(_asVerifiedLocalOfflineTrack(t) ?? t);
      }
    }
    if (prepared.isEmpty) return false;

    final baseQueue = playerPrefs.preventDuplicateInQueue
        ? {for (final t in prepared) t.id: t}.values.toList()
        : prepared;

    final useShuffle =
        shuffle || (initialIndex == 0 && playerPrefs.shufflePlaylistFirst);
    late final List<NeodymTrack> orderedQueue;
    late final int startIdx;

    if (useShuffle) {
      orderedQueue = List<NeodymTrack>.from(baseQueue)..shuffle(Random());
      startIdx = 0;
    } else {
      orderedQueue = List<NeodymTrack>.from(baseQueue);
      final found = orderedQueue.indexWhere((t) => t.id == requestedTrack.id);
      startIdx = found >= 0 ? found : 0;
    }

    final activeCandidate = orderedQueue[startIdx];
    _activeSourceName = sourceName ?? activeCandidate.album;
    _lastPlaybackUsedPreviewFallback = false;

    final needsOnlineResolve =
        activeCandidate.isOnline &&
        _asVerifiedLocalOfflineTrack(activeCandidate) == null;

    if (needsOnlineResolve) {
      // Concurrency lock: ignore duplicate taps / rebuilds for the exact same
      // track already being resolved, while still letting the user switch songs.
      if (_isLoadingStream && _loadingTrackId == activeCandidate.id) {
        return true;
      }

      final gen = ++_onlineQueueGen;
      _isLoadingStream = true;
      _loadingTrackId = activeCandidate.id;
      isResolvingStreamNotifier.value = true;
      resolvingTrackIdNotifier.value = activeCandidate.id;

      try {
        final resolvedPack = await _resolvePlayableTrackWithMeta(
          activeCandidate,
        );
        if (resolvedPack == null || gen != _onlineQueueGen || _disposed) {
          return false;
        }

        orderedQueue[startIdx] = resolvedPack.track;
        audioHandler.setShuffleVisualState(useShuffle);

        try {
          await audioHandler.setQueueAndPlay(
            orderedQueue,
            initialIndex: startIdx,
          );
          _lastPlaybackUsedPreviewFallback = resolvedPack.isPreviewFallback;
        } catch (_) {
          // If ExoPlayer fails or times out (>8s) on the full stream and this
          // track carries an inline Deezer/Apple preview MP3/M4A, rescue
          // playback immediately while preserving the full playlist queue.
          if (gen != _onlineQueueGen || _disposed) return false;
          if (!resolvedPack.isPreviewFallback) {
            final emergency = OnlineAudioResolver.buildImmediatePreviewFallback(
              activeCandidate,
            );
            if (emergency != null) {
              audioHandler.registerResolvedStream(
                activeCandidate.id,
                emergency,
              );
              orderedQueue[startIdx] = activeCandidate.copyWith(
                uri: emergency.uri.toString(),
                format: emergency.codec,
                techInfo: AudioTechInfo(
                  codec: emergency.codec,
                  bitrateKbps: emergency.bitrateKbps,
                ),
              );
              try {
                await audioHandler.setQueueAndPlay(
                  orderedQueue,
                  initialIndex: startIdx,
                );
                _lastPlaybackUsedPreviewFallback = true;
              } catch (_) {
                return false;
              }
            } else {
              return false;
            }
          } else {
            return false;
          }
        }

        unawaited(_savePersistentQueueState(orderedQueue, startIdx));
        if ((playerPrefs.autoSleepTimerEnabled ||
                (playerPrefs.sleepTimerRepeat && _sleepTimerCompletedOnce)) &&
            sleepTimerRemaining.value == null) {
          _sleepTimerCompletedOnce = false;
          setSleepTimer(Duration(minutes: playerPrefs.autoSleepMinutes));
        }
        return true;
      } finally {
        if (gen == _onlineQueueGen) {
          _isLoadingStream = false;
          _loadingTrackId = null;
          isResolvingStreamNotifier.value = false;
          resolvingTrackIdNotifier.value = null;
        }
      }
    }

    _onlineQueueGen++;
    _isLoadingStream = false;
    _loadingTrackId = null;
    isResolvingStreamNotifier.value = false;
    resolvingTrackIdNotifier.value = null;

    audioHandler.setShuffleVisualState(useShuffle);
    await audioHandler.setQueueAndPlay(orderedQueue, initialIndex: startIdx);
    unawaited(_savePersistentQueueState(orderedQueue, startIdx));

    if ((playerPrefs.autoSleepTimerEnabled ||
            (playerPrefs.sleepTimerRepeat && _sleepTimerCompletedOnce)) &&
        sleepTimerRemaining.value == null) {
      _sleepTimerCompletedOnce = false;
      setSleepTimer(Duration(minutes: playerPrefs.autoSleepMinutes));
    }
    return true;
  }

  Future<({NeodymTrack track, bool isPreviewFallback})?>
  _resolvePlayableTrackWithMeta(NeodymTrack track) async {
    final sourceId = track.sourceId;
    if (sourceId == null || sourceId.isEmpty) return null;

    _knownOnlineTracks[track.id] = track;
    await database.upsertOnlineTrack(track);

    final cachedPath = storageCacheService.getLocalAudioPath(sourceId);
    final localArtPath =
        track.localArtworkPath ??
        storageCacheService.getLocalArtworkPath(sourceId);
    if (cachedPath != null) {
      return (
        track: track.copyWith(
          uri: Uri.file(cachedPath).toString(),
          filePath: cachedPath,
          localArtworkPath: localArtPath,
        ),
        isPreviewFallback: false,
      );
    }

    final resolved = await onlineRepository
        .resolveTrackStream(track)
        .timeout(const Duration(seconds: 8), onTimeout: () => null);
    if (resolved == null) return null;

    audioHandler.registerResolvedStream(track.id, resolved);

    final enriched = track.copyWith(
      uri: resolved.uri.toString(),
      format: resolved.codec,
      localArtworkPath: localArtPath,
      techInfo: AudioTechInfo(
        codec: resolved.codec,
        bitrateKbps: resolved.bitrateKbps,
      ),
    );

    return (track: enriched, isPreviewFallback: resolved.isPreviewFallback);
  }

  Future<NeodymTrack?> _resolvePlayableTrack(NeodymTrack track) async {
    final res = await _resolvePlayableTrackWithMeta(track);
    return res?.track;
  }

  Future<void> playNext(NeodymTrack track) async {
    if (track.isOnline) {
      final playable = await _resolvePlayableTrack(track);
      if (playable != null) {
        await audioHandler.playNext(playable);
      }
      return;
    }
    await audioHandler.playNext(track);
  }

  // ---- Offline Downloads ----

  Future<bool> downloadTrackOffline(NeodymTrack track) async {
    if (!track.isOnline || track.sourceId == null) return false;
    final bundle = await storageCacheService.downloadTrackBundleOffline(
      track: track,
      onlineService: onlineMusicService,
    );
    if (bundle == null) return false;

    final updated = track.copyWith(
      isDownloadedOffline: true,
      offlineFilePath: bundle.audioPath,
      localArtworkPath: bundle.artworkPath ?? track.localArtworkPath,
      filePath: bundle.audioPath,
      uri: Uri.file(bundle.audioPath).toString(),
    );
    _knownOnlineTracks[updated.id] = updated;
    await database.upsertOnlineTrack(updated);
    await database.updateOfflineDownloadStatus(
      updated.id,
      downloaded: true,
      offlinePath: bundle.audioPath,
      localArtworkPath: bundle.artworkPath,
    );
    notifyListeners();
    return true;
  }

  Future<void> removeOfflineDownload(NeodymTrack track) async {
    final sourceId = track.sourceId;
    if (sourceId != null) {
      await storageCacheService.deleteOfflineFile(sourceId);
    }
    final existing = _knownOnlineTracks[track.id];
    if (existing != null) {
      _knownOnlineTracks[track.id] = existing.copyWith(
        isDownloadedOffline: false,
        offlineFilePath: '',
        filePath: '',
        uri: '',
      );
    }
    await database.updateOfflineDownloadStatus(
      track.id,
      downloaded: false,
    );
    notifyListeners();
  }

  // ---- Artist Subscriptions, Artist Radio, & Online Catalog Playback ----

  bool isArtistSubscribed({String? browseId, required String name}) {
    final trimmedId = browseId?.trim() ?? '';
    final lowerName = name.trim().toLowerCase();
    for (final a in _subscribedArtists) {
      if (trimmedId.isNotEmpty && a.browseId == trimmedId) return true;
      if (lowerName.isNotEmpty && a.name.trim().toLowerCase() == lowerName) {
        return true;
      }
    }
    return false;
  }

  /// Toggles local artist subscription persisted in SQLite (`subscribed_artists`).
  /// Returns `true` if the artist is now subscribed, `false` if unsubscribed.
  Future<bool> toggleSubscribeArtist({
    String? browseId,
    required String name,
    String? avatarUrl,
    String? subscriberCountText,
  }) async {
    final cleanedName = name.trim();
    if (cleanedName.isEmpty) return false;
    final resolvedId =
        (browseId != null && browseId.trim().isNotEmpty)
        ? browseId.trim()
        : SubscribedArtistRecord.fallbackIdForName(cleanedName);
    final lowerName = cleanedName.toLowerCase();

    final alreadySubscribed = isArtistSubscribed(
      browseId: resolvedId,
      name: cleanedName,
    );

    if (alreadySubscribed) {
      _subscribedArtists.removeWhere(
        (a) =>
            a.browseId == resolvedId ||
            a.name.trim().toLowerCase() == lowerName,
      );
      notifyListeners();
      await database.removeSubscribedArtist(resolvedId, name: cleanedName);
      return false;
    }

    final record = SubscribedArtistRecord(
      browseId: resolvedId,
      name: cleanedName,
      avatarUrl: avatarUrl,
      subscriberCountText: subscriberCountText,
      subscribedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _subscribedArtists.removeWhere(
      (a) =>
          a.browseId == resolvedId ||
          a.name.trim().toLowerCase() == lowerName,
    );
    _subscribedArtists.insert(0, record);
    notifyListeners();
    await database.upsertSubscribedArtist(record);
    return true;
  }

  /// Starts an ad-free Artist Radio queue from YouTube Music's `RDEM...`
  /// artist radio endpoint with smart search + local fallback.
  Future<int> startArtistRadio({
    required String artistName,
    String? radioPlaylistId,
    List<NeodymTrack> fallbackTracks = const [],
  }) async {
    final tracks = <NeodymTrack>[];
    final seenIds = <int>{};

    void addAll(Iterable<NeodymTrack> list) {
      for (final t in list) {
        if (seenIds.add(t.id)) {
          tracks.add(t);
          if (t.isOnline) _knownOnlineTracks.putIfAbsent(t.id, () => t);
          if (tracks.length >= 25) break;
        }
      }
    }

    if (isOnline && radioPlaylistId != null && radioPlaylistId.isNotEmpty) {
      final fetched = await onlineMusicService
          .fetchPlaylistWatchTracks(
            radioPlaylistId,
            overrideAlbum: 'Radio • $artistName',
            limit: 25,
          )
          .catchError((_) => const <NeodymTrack>[]);
      addAll(fetched);
    }

    if (isOnline && tracks.length < 10) {
      final searchMix = await onlineMusicService
          .searchOnline('$artistName radio mix similar artists audio', limit: 20)
          .catchError((_) => const <NeodymTrack>[]);
      addAll(searchMix);
    }

    if (tracks.length < 6) {
      addAll(fallbackTracks);
      addAll(
        _localSongs.where(
          (t) => t.artist.toLowerCase().contains(artistName.toLowerCase()),
        ),
      );
    }

    if (tracks.isEmpty) return 0;
    final ok = await playTracks(
      tracks,
      initialIndex: 0,
      shuffle: true,
      sourceName: 'Radio • $artistName',
    );
    return ok ? tracks.length : 0;
  }

  /// Plays an [OnlineCatalogItem] directly (one-tap `▶` button on Album,
  /// Single/EP, Playlist, or Video cards).
  Future<bool> playOnlineCatalogItem(
    OnlineCatalogItem item, {
    bool shuffle = false,
  }) async {
    if (item.isPlayableVideoOrSong) {
      final track = item.toTrack();
      if (track != null) {
        return playSearchTrackWithAutoMix(track);
      }
    }

    List<NeodymTrack> tracks = const [];
    if (item.playlistId != null && item.playlistId!.isNotEmpty) {
      tracks = await onlineMusicService
          .fetchPlaylistWatchTracks(
            item.playlistId!,
            overrideAlbum: item.title,
            overrideArtworkUrl: item.artworkUrl,
            limit: 40,
          )
          .catchError((_) => const <NeodymTrack>[]);
    }

    if (tracks.isEmpty) {
      final detail = await onlineMusicService
          .fetchOnlineCollection(
            browseId: item.id,
            playlistId: item.playlistId,
            fallbackTitle: item.title,
            fallbackArtist: item.artistName,
            fallbackArtworkUrl: item.artworkUrl,
            kind: item.kind,
          )
          .catchError(
            (_) => OnlineCollectionDetail(
              browseId: item.id,
              kind: item.kind,
              title: item.title,
              artistName: item.artistName ?? 'YouTube Music',
            ),
          );
      tracks = detail.tracks;
    }

    if (tracks.isEmpty) return false;
    for (final t in tracks) {
      if (t.isOnline) _knownOnlineTracks.putIfAbsent(t.id, () => t);
    }
    return playTracks(
      tracks,
      initialIndex: 0,
      shuffle: shuffle,
      sourceName: item.title,
    );
  }

  // ---- Favorites, Speed Dial Pins & Unlimited Drag-and-Drop Playlists ----

  Future<void> toggleFavorite(NeodymTrack track) async {
    if (track.isOnline) {
      _knownOnlineTracks[track.id] = track;
      await database.upsertOnlineTrack(track);
    }
    final currentlyLiked = _likedTrackIds.contains(track.id);
    if (currentlyLiked) {
      _likedTrackIds.remove(track.id);
    } else {
      _likedTrackIds.insert(0, track.id);
    }
    if (audioHandler.currentTrack?.id == track.id) {
      audioHandler.setCurrentTrackLiked(!currentlyLiked);
    }
    notifyListeners();
    await database.setLiked(track.id, liked: !currentlyLiked);

    if (!currentlyLiked &&
        playerPrefs.autoDownloadWhenLiked &&
        track.isOnline &&
        !isTrackDownloaded(track)) {
      unawaited(downloadTrackOffline(track));
    }
  }

  Future<bool> togglePinToSpeedDial(NeodymTrack track) async {
    if (track.isOnline) {
      _knownOnlineTracks[track.id] = track;
      await database.upsertOnlineTrack(track);
    }
    final alreadyPinned = _pinnedSpeedDialIds.contains(track.id);
    if (alreadyPinned) {
      _pinnedSpeedDialIds.remove(track.id);
    } else {
      _pinnedSpeedDialIds.insert(0, track.id);
    }
    notifyListeners();
    await database.setPinnedSpeedDial(track.id, pinned: !alreadyPinned);
    return !alreadyPinned;
  }

  Future<NeodymPlaylist> createPlaylist(
    String name, {
    List<NeodymTrack>? initial,
  }) async {
    final trimmed = name.trim();
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    final resolvedName = trimmed.isEmpty ? 'Neodym Mix' : trimmed;
    final items = initial ?? const <NeodymTrack>[];
    for (final t in items) {
      if (t.isOnline) {
        _knownOnlineTracks[t.id] = t;
        await database.upsertOnlineTrack(t);
      }
    }
    final trackIds = items.map((t) => t.id).toList();

    await database.createPlaylist(
      id: id,
      name: resolvedName,
      initialTrackIds: trackIds,
    );
    _storedPlaylists = await database.getCustomPlaylists();
    notifyListeners();

    return findPlaylistById(id) ??
        NeodymPlaylist(
          id: id,
          name: resolvedName,
          tracks: items,
        );
  }

  Future<bool> addTrackToPlaylist(String playlistId, NeodymTrack track) async {
    if (track.isOnline) {
      _knownOnlineTracks[track.id] = track;
      await database.upsertOnlineTrack(track);
    }

    if (playlistId == 'smart_liked') {
      if (_likedTrackIds.contains(track.id)) return false;
      _likedTrackIds.insert(0, track.id);
      notifyListeners();
      await database.setLiked(track.id, liked: true);
      return true;
    }

    final idx = _storedPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return false;

    final record = _storedPlaylists[idx];
    if (record.trackIds.contains(track.id)) return false;

    final updated = playerPrefs.addToPlaylistAtTop
        ? [track.id, ...record.trackIds]
        : [...record.trackIds, track.id];
    await database.savePlaylistTracks(playlistId, updated);
    _storedPlaylists = await database.getCustomPlaylists();
    notifyListeners();
    return true;
  }

  Future<void> removeTrackFromPlaylist(
    String playlistId,
    NeodymTrack track,
  ) async {
    if (playlistId == 'smart_liked') {
      if (_likedTrackIds.remove(track.id)) {
        notifyListeners();
        await database.setLiked(track.id, liked: false);
      }
      return;
    }

    final idx = _storedPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;

    final updated = _storedPlaylists[idx].trackIds
        .where((id) => id != track.id)
        .toList();
    await database.savePlaylistTracks(playlistId, updated);
    _storedPlaylists = await database.getCustomPlaylists();
    notifyListeners();
  }

  Future<void> reorderPlaylistTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final idx = _storedPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;

    final record = _storedPlaylists[idx];
    final ids = List<int>.from(record.trackIds);
    if (oldIndex < 0 || oldIndex >= ids.length) return;

    final moved = ids.removeAt(oldIndex);
    final targetIndex = newIndex.clamp(0, ids.length);
    ids.insert(targetIndex, moved);

    _storedPlaylists[idx] = StoredPlaylistRecord(
      id: record.id,
      name: record.name,
      createdAtMs: record.createdAtMs,
      trackIds: ids,
    );
    notifyListeners();

    await database.savePlaylistTracks(playlistId, ids);
  }

  Future<void> deleteCustomPlaylist(String playlistId) async {
    await database.deletePlaylist(playlistId);
    _storedPlaylists = await database.getCustomPlaylists();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _onlineQueueGen++;
    _searchDebounceTimer?.cancel();
    _historyThresholdTimer?.cancel();
    _sleepTimerTicker?.cancel();
    isResolvingStreamNotifier.dispose();
    resolvingTrackIdNotifier.dispose();
    sleepTimerRemaining.dispose();
    _trackSubscription?.cancel();
    audioHandler.onNotificationLikeToggle = null;
    audioHandler.onQueueCompleted = null;
    audioHandler.onRecoverOnlineStream = null;
    audioHandler.onResolveOnlineTrack = null;
    themeController.removeListener(_syncDspWithEngine);
    playerPrefs.removeListener(_syncPlayerPreferencesWithEngine);
    playerPrefs.contentRegionNotifier.removeListener(_onContentRegionChanged);
    playerPrefs.onTriggerAlarm = null;
    connectivityService.removeListener(_onConnectivityChanged);
    storageCacheService.removeListener(notifyListeners);
    if (_ownsConnectivityService) {
      connectivityService.dispose();
    }
    if (_ownsLyricsService) {
      lyricsService.dispose();
    }
    if (_ownsListenTogetherService) {
      listenTogetherService.dispose();
    }
    if (_ownsPlayerPrefs) {
      playerPrefs.dispose();
    }
    super.dispose();
  }
}
