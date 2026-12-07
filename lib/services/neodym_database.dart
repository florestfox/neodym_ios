import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/online_catalog_models.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Play history record persisted in SQLite.
class PlayHistoryEntry {
  const PlayHistoryEntry({
    required this.trackId,
    required this.playCount,
    required this.lastPlayedAtMs,
  });

  final int trackId;
  final int playCount;
  final int lastPlayedAtMs;
}

/// Custom playlist record persisted in SQLite with ordered track IDs.
class StoredPlaylistRecord {
  const StoredPlaylistRecord({
    required this.id,
    required this.name,
    required this.createdAtMs,
    required this.trackIds,
  });

  final String id;
  final String name;
  final int createdAtMs;
  final List<int> trackIds;
}

/// Cached lyrics entry persisted in SQLite for offline synced/plain lyrics.
class CachedLyricsRecord {
  const CachedLyricsRecord({
    required this.cacheKey,
    this.syncedLyrics,
    this.plainLyrics,
    required this.source,
    required this.updatedAtMs,
  });

  final String cacheKey;
  final String? syncedLyrics;
  final String? plainLyrics;
  final String source;
  final int updatedAtMs;
}

/// Local SQLite database storing:
/// - Liked Songs
/// - Continue Listening / Recently Played & Most Played counts
/// - Unlimited custom playlists with drag-and-drop track order
/// - Online & Offline-downloaded track metadata
/// - Cached Hi-Res local technical metadata (avoids re-reading files on launch)
/// - Speed Dial pinned tracks for instant Home access
/// - Cached Synced & Plain Lyrics (`.lrc` / LRCLIB) for instant offline access
class NeodymDatabase {
  NeodymDatabase({bool inMemoryFallback = false})
    : _inMemoryOnly = inMemoryFallback;

  static const _dbName = 'neodym_library_v2.db';
  static const _dbVersion = 7;

  final bool _inMemoryOnly;
  Database? _db;

  // In-memory fallback structures used automatically in headless widget tests.
  final Map<int, int> _memLikes = {};
  final Map<int, PlayHistoryEntry> _memHistory = {};
  final Map<String, StoredPlaylistRecord> _memPlaylists = {};
  final Map<int, NeodymTrack> _memOnlineTracks = {};
  final Map<String, AudioTechInfo> _memLocalTechCache = {};
  final Map<int, int> _memPinnedSpeedDial = {};
  final Map<String, CachedLyricsRecord> _memLyricsCache = {};
  final Map<String, SubscribedArtistRecord> _memSubscribedArtists = {};
  final Map<String, int> _memSearchHistory = {};

  bool get _useMemory => _inMemoryOnly || _db == null;

  Future<void> init() async {
    if (_inMemoryOnly) return;
    try {
      final dbDir = await getDatabasesPath();
      final dbPath = p.join(dbDir, _dbName);
      _db = await openDatabase(
        dbPath,
        version: _dbVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE liked_songs (
              track_id INTEGER PRIMARY KEY,
              liked_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE play_history (
              track_id INTEGER PRIMARY KEY,
              play_count INTEGER NOT NULL DEFAULT 1,
              last_played_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE playlists (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              created_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE playlist_tracks (
              playlist_id TEXT NOT NULL,
              track_id INTEGER NOT NULL,
              position INTEGER NOT NULL,
              PRIMARY KEY (playlist_id, track_id)
            )
          ''');
          await _createOnlineTracksTable(db);
          await _createV3Tables(db);
          await _createV4Tables(db);
          await _createV6Tables(db);
          await _createV7Tables(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createOnlineTracksTable(db);
          }
          if (oldVersion < 3) {
            await _createV3Tables(db);
          }
          if (oldVersion < 4) {
            await _createV4Tables(db);
          }
          if (oldVersion < 5) {
            await _upgradeToV5(db);
          }
          if (oldVersion < 6) {
            await _upgradeToV6(db);
          }
          if (oldVersion < 7) {
            await _createV7Tables(db);
          }
        },
      );
    } catch (_) {
      _db = null;
    }
  }

  Future<void> _upgradeToV5(Database db) async {
    for (final col in ['preview_url TEXT', 'local_artwork_path TEXT']) {
      try {
        await db.execute('ALTER TABLE online_tracks ADD COLUMN $col');
      } catch (_) {}
    }
  }

  Future<void> _upgradeToV6(Database db) async {
    await _createV6Tables(db);
    try {
      await db.execute(
        'ALTER TABLE online_tracks ADD COLUMN is_explicit INTEGER NOT NULL DEFAULT 0',
      );
    } catch (_) {}
  }

  Future<void> _createV6Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscribed_artists (
        browse_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        avatar_url TEXT,
        subscriber_count TEXT,
        subscribed_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createV7Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS search_history (
        query TEXT PRIMARY KEY,
        searched_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createOnlineTracksTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS online_tracks (
        track_id INTEGER PRIMARY KEY,
        source_id TEXT NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL,
        duration_ms INTEGER NOT NULL,
        artwork_url TEXT,
        preview_url TEXT,
        local_artwork_path TEXT,
        is_explicit INTEGER NOT NULL DEFAULT 0,
        source_provider TEXT NOT NULL,
        format TEXT NOT NULL,
        is_downloaded INTEGER NOT NULL DEFAULT 0,
        offline_path TEXT
      )
    ''');
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_track_metadata (
        file_path TEXT PRIMARY KEY,
        codec TEXT NOT NULL,
        bit_depth INTEGER,
        sample_rate_hz INTEGER,
        bitrate_kbps INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS speed_dial_pins (
        track_id INTEGER PRIMARY KEY,
        pinned_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createV4Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS lyrics_cache (
        cache_key TEXT PRIMARY KEY,
        synced_lyrics TEXT,
        plain_lyrics TEXT,
        source TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  // ---- Cached Synced & Plain Lyrics ----

  Future<CachedLyricsRecord?> getCachedLyrics(String cacheKey) async {
    if (_useMemory) {
      return _memLyricsCache[cacheKey];
    }
    final rows = await _db!.query(
      'lyrics_cache',
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return CachedLyricsRecord(
      cacheKey: row['cache_key'] as String,
      syncedLyrics: row['synced_lyrics'] as String?,
      plainLyrics: row['plain_lyrics'] as String?,
      source: row['source'] as String? ?? 'lrclib',
      updatedAtMs: row['updated_at'] as int? ?? 0,
    );
  }

  Future<void> saveCachedLyrics(CachedLyricsRecord record) async {
    if (_useMemory) {
      _memLyricsCache[record.cacheKey] = record;
      return;
    }
    await _db!.insert(
      'lyrics_cache',
      {
        'cache_key': record.cacheKey,
        'synced_lyrics': record.syncedLyrics,
        'plain_lyrics': record.plainLyrics,
        'source': record.source,
        'updated_at': record.updatedAtMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearLyricsCache() async {
    _memLyricsCache.clear();
    if (!_useMemory) {
      await _db!.delete('lyrics_cache');
    }
  }

  // ---- Cached Local Hi-Res Technical Metadata ----

  Future<Map<String, AudioTechInfo>> getAllLocalMetadataCache() async {
    if (_useMemory) {
      return Map<String, AudioTechInfo>.from(_memLocalTechCache);
    }

    final rows = await _db!.query('local_track_metadata');
    return {
      for (final r in rows)
        r['file_path'] as String: AudioTechInfo(
          codec: r['codec'] as String,
          bitDepth: r['bit_depth'] as int?,
          sampleRateHz: r['sample_rate_hz'] as int?,
          bitrateKbps: r['bitrate_kbps'] as int?,
        ),
    };
  }

  Future<void> saveLocalMetadataBatch(
    Map<String, AudioTechInfo> entries,
  ) async {
    if (entries.isEmpty) return;
    if (_useMemory) {
      _memLocalTechCache.addAll(entries);
      return;
    }

    final batch = _db!.batch();
    for (final entry in entries.entries) {
      batch.insert(
        'local_track_metadata',
        {
          'file_path': entry.key,
          'codec': entry.value.codec,
          'bit_depth': entry.value.bitDepth,
          'sample_rate_hz': entry.value.sampleRateHz,
          'bitrate_kbps': entry.value.bitrateKbps,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // ---- Speed Dial Pinned Tracks ----

  Future<List<int>> getPinnedSpeedDialIds() async {
    if (_useMemory) {
      final entries = _memPinnedSpeedDial.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return entries.map((e) => e.key).toList();
    }
    final rows = await _db!.query('speed_dial_pins', orderBy: 'pinned_at DESC');
    return rows.map((r) => r['track_id'] as int).toList();
  }

  Future<void> setPinnedSpeedDial(int trackId, {required bool pinned}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_useMemory) {
      if (pinned) {
        _memPinnedSpeedDial[trackId] = now;
      } else {
        _memPinnedSpeedDial.remove(trackId);
      }
      return;
    }
    if (pinned) {
      await _db!.insert(
        'speed_dial_pins',
        {'track_id': trackId, 'pinned_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await _db!.delete(
        'speed_dial_pins',
        where: 'track_id = ?',
        whereArgs: [trackId],
      );
    }
  }

  // ---- Online & Offline Saved Tracks Metadata ----

  Future<void> upsertOnlineTrack(NeodymTrack track) async {
    if (!track.isOnline || track.sourceId == null) return;
    if (_useMemory) {
      _memOnlineTracks[track.id] = track;
      return;
    }

    await _db!.insert(
      'online_tracks',
      {
        'track_id': track.id,
        'source_id': track.sourceId!,
        'title': track.title,
        'artist': track.artist,
        'album': track.album,
        'duration_ms': track.duration.inMilliseconds,
        'artwork_url': track.artworkUrl,
        'preview_url': track.previewUrl,
        'local_artwork_path': track.localArtworkPath,
        'is_explicit': track.isExplicit ? 1 : 0,
        'source_provider': track.sourceProvider,
        'format': track.effectiveCodec,
        'is_downloaded': track.isDownloadedOffline ? 1 : 0,
        'offline_path': track.offlineFilePath,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<NeodymTrack>> getAllOnlineTracks() async {
    if (_useMemory) {
      return _memOnlineTracks.values.toList();
    }

    final rows = await _db!.query('online_tracks');
    return rows.map((r) {
      final sourceId = r['source_id'] as String;
      final isDownloaded = (r['is_downloaded'] as int? ?? 0) == 1;
      final offlinePath = r['offline_path'] as String?;
      return NeodymTrack.online(
        sourceId: sourceId,
        title: r['title'] as String,
        artist: r['artist'] as String,
        album: r['album'] as String,
        duration: Duration(milliseconds: r['duration_ms'] as int? ?? 0),
        artworkUrl: r['artwork_url'] as String?,
        previewUrl: r['preview_url'] as String?,
        localArtworkPath: r['local_artwork_path'] as String?,
        isExplicit: (r['is_explicit'] as int? ?? 0) == 1,
        sourceProvider: r['source_provider'] as String? ?? 'youtube',
        format: r['format'] as String? ?? 'AAC',
        isDownloadedOffline: isDownloaded,
        offlineFilePath: offlinePath,
      );
    }).toList();
  }

  Future<void> updateOfflineDownloadStatus(
    int trackId, {
    required bool downloaded,
    String? offlinePath,
    String? localArtworkPath,
  }) async {
    if (_useMemory) {
      final existing = _memOnlineTracks[trackId];
      if (existing != null) {
        _memOnlineTracks[trackId] = existing.copyWith(
          isDownloadedOffline: downloaded,
          offlineFilePath: downloaded ? offlinePath : '',
          localArtworkPath: downloaded ? (localArtworkPath ?? existing.localArtworkPath) : '',
          filePath: downloaded ? (offlinePath ?? '') : '',
          uri: downloaded && offlinePath != null && offlinePath.isNotEmpty
              ? Uri.file(offlinePath).toString()
              : '',
        );
      }
      return;
    }

    await _db!.update(
      'online_tracks',
      {
        'is_downloaded': downloaded ? 1 : 0,
        'offline_path': downloaded ? offlinePath : null,
        if (!downloaded || localArtworkPath != null)
          'local_artwork_path': downloaded ? localArtworkPath : null,
      },
      where: 'track_id = ?',
      whereArgs: [trackId],
    );
  }

  // ---- Liked Songs ----

  Future<List<int>> getLikedSongIds() async {
    if (_useMemory) {
      final entries = _memLikes.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return entries.map((e) => e.key).toList();
    }
    final rows = await _db!.query('liked_songs', orderBy: 'liked_at DESC');
    return rows.map((r) => r['track_id'] as int).toList();
  }

  Future<void> setLiked(int trackId, {required bool liked}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_useMemory) {
      if (liked) {
        _memLikes[trackId] = now;
      } else {
        _memLikes.remove(trackId);
      }
      return;
    }
    if (liked) {
      await _db!.insert(
        'liked_songs',
        {'track_id': trackId, 'liked_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await _db!.delete(
        'liked_songs',
        where: 'track_id = ?',
        whereArgs: [trackId],
      );
    }
  }

  // ---- Play History & Most Played ----

  Future<void> recordPlay(int trackId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_useMemory) {
      final prev = _memHistory[trackId];
      _memHistory[trackId] = PlayHistoryEntry(
        trackId: trackId,
        playCount: (prev?.playCount ?? 0) + 1,
        lastPlayedAtMs: now,
      );
      return;
    }

    final existing = await _db!.query(
      'play_history',
      where: 'track_id = ?',
      whereArgs: [trackId],
      limit: 1,
    );

    if (existing.isEmpty) {
      await _db!.insert('play_history', {
        'track_id': trackId,
        'play_count': 1,
        'last_played_at': now,
      });
    } else {
      final count = (existing.first['play_count'] as int? ?? 0) + 1;
      await _db!.update(
        'play_history',
        {'play_count': count, 'last_played_at': now},
        where: 'track_id = ?',
        whereArgs: [trackId],
      );
    }
  }

  Future<List<PlayHistoryEntry>> getAllPlayHistory() async {
    if (_useMemory) {
      final list = _memHistory.values.toList()
        ..sort((a, b) => b.lastPlayedAtMs.compareTo(a.lastPlayedAtMs));
      return list;
    }

    final rows = await _db!.query(
      'play_history',
      orderBy: 'last_played_at DESC',
    );
    return rows
        .map(
          (r) => PlayHistoryEntry(
            trackId: r['track_id'] as int,
            playCount: r['play_count'] as int,
            lastPlayedAtMs: r['last_played_at'] as int,
          ),
        )
        .toList();
  }

  Future<void> recordPlayWithTimestamp(
    int trackId, {
    required int playedAtMs,
    int playCount = 1,
  }) async {
    final safeCount = playCount.clamp(1, 99999);
    if (_useMemory) {
      _memHistory[trackId] = PlayHistoryEntry(
        trackId: trackId,
        playCount: safeCount,
        lastPlayedAtMs: playedAtMs,
      );
      return;
    }
    await _db!.insert(
      'play_history',
      {
        'track_id': trackId,
        'play_count': safeCount,
        'last_played_at': playedAtMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removePlayHistoryEntry(int trackId) async {
    if (_useMemory) {
      _memHistory.remove(trackId);
      return;
    }
    await _db!.delete(
      'play_history',
      where: 'track_id = ?',
      whereArgs: [trackId],
    );
  }

  Future<void> clearPlayHistory() async {
    _memHistory.clear();
    if (!_useMemory) {
      await _db!.delete('play_history');
    }
  }

  // ---- Search History ----

  Future<List<String>> getSearchHistory({int limit = 25}) async {
    if (_useMemory) {
      final entries = _memSearchHistory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return entries.take(limit).map((e) => e.key).toList();
    }
    final rows = await _db!.query(
      'search_history',
      orderBy: 'searched_at DESC',
      limit: limit,
    );
    return rows
        .map((r) => (r['query'] as String?)?.trim() ?? '')
        .where((q) => q.isNotEmpty)
        .toList();
  }

  Future<void> recordSearchQuery(String query) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_useMemory) {
      _memSearchHistory.removeWhere(
        (k, _) => k.toLowerCase() == cleaned.toLowerCase(),
      );
      _memSearchHistory[cleaned] = now;
      return;
    }
    await _db!.transaction((txn) async {
      await txn.delete(
        'search_history',
        where: 'LOWER(query) = ?',
        whereArgs: [cleaned.toLowerCase()],
      );
      await txn.insert(
        'search_history',
        {'query': cleaned, 'searched_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> removeSearchQuery(String query) async {
    final cleaned = query.trim();
    if (cleaned.isEmpty) return;
    if (_useMemory) {
      _memSearchHistory.removeWhere(
        (k, _) => k.toLowerCase() == cleaned.toLowerCase(),
      );
      return;
    }
    await _db!.delete(
      'search_history',
      where: 'LOWER(query) = ?',
      whereArgs: [cleaned.toLowerCase()],
    );
  }

  Future<void> clearSearchHistory() async {
    _memSearchHistory.clear();
    if (!_useMemory) {
      await _db!.delete('search_history');
    }
  }

  // ---- Custom Playlists with Drag-and-Drop Order ----

  Future<List<StoredPlaylistRecord>> getCustomPlaylists() async {
    if (_useMemory) {
      final list = _memPlaylists.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      return list;
    }

    final playlistRows = await _db!.query(
      'playlists',
      orderBy: 'created_at DESC',
    );
    final result = <StoredPlaylistRecord>[];
    for (final row in playlistRows) {
      final id = row['id'] as String;
      final trackRows = await _db!.query(
        'playlist_tracks',
        where: 'playlist_id = ?',
        whereArgs: [id],
        orderBy: 'position ASC',
      );
      result.add(
        StoredPlaylistRecord(
          id: id,
          name: row['name'] as String,
          createdAtMs: row['created_at'] as int,
          trackIds: trackRows.map((t) => t['track_id'] as int).toList(),
        ),
      );
    }
    return result;
  }

  Future<void> createPlaylist({
    required String id,
    required String name,
    List<int> initialTrackIds = const [],
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_useMemory) {
      _memPlaylists[id] = StoredPlaylistRecord(
        id: id,
        name: name,
        createdAtMs: now,
        trackIds: List<int>.from(initialTrackIds),
      );
      return;
    }

    await _db!.transaction((txn) async {
      await txn.insert(
        'playlists',
        {'id': id, 'name': name, 'created_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (var i = 0; i < initialTrackIds.length; i++) {
        await txn.insert(
          'playlist_tracks',
          {
            'playlist_id': id,
            'track_id': initialTrackIds[i],
            'position': i,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> savePlaylistTracks(String playlistId, List<int> trackIds) async {
    if (_useMemory) {
      final existing = _memPlaylists[playlistId];
      if (existing != null) {
        _memPlaylists[playlistId] = StoredPlaylistRecord(
          id: existing.id,
          name: existing.name,
          createdAtMs: existing.createdAtMs,
          trackIds: List<int>.from(trackIds),
        );
      }
      return;
    }

    await _db!.transaction((txn) async {
      await txn.delete(
        'playlist_tracks',
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );
      for (var i = 0; i < trackIds.length; i++) {
        await txn.insert(
          'playlist_tracks',
          {
            'playlist_id': playlistId,
            'track_id': trackIds[i],
            'position': i,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> deletePlaylist(String playlistId) async {
    if (_useMemory) {
      _memPlaylists.remove(playlistId);
      return;
    }

    await _db!.transaction((txn) async {
      await txn.delete(
        'playlist_tracks',
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );
      await txn.delete(
        'playlists',
        where: 'id = ?',
        whereArgs: [playlistId],
      );
    });
  }

  // ---- Subscribed / Followed Artists ----

  Future<List<SubscribedArtistRecord>> getSubscribedArtists() async {
    if (_useMemory) {
      final list = _memSubscribedArtists.values.toList()
        ..sort((a, b) => b.subscribedAtMs.compareTo(a.subscribedAtMs));
      return list;
    }

    final rows = await _db!.query(
      'subscribed_artists',
      orderBy: 'subscribed_at DESC',
    );
    return rows
        .map(
          (r) => SubscribedArtistRecord(
            browseId: (r['browse_id'] as String?) ?? '',
            name: (r['name'] as String?) ?? 'Unknown Artist',
            avatarUrl: r['avatar_url'] as String?,
            subscriberCountText: r['subscriber_count'] as String?,
            subscribedAtMs: (r['subscribed_at'] as int?) ?? 0,
          ),
        )
        .where((a) => a.browseId.isNotEmpty)
        .toList();
  }

  Future<void> upsertSubscribedArtist(SubscribedArtistRecord artist) async {
    if (_useMemory) {
      // Remove any older fallback key for the same artist name
      final lower = artist.name.trim().toLowerCase();
      _memSubscribedArtists.removeWhere(
        (key, value) =>
            key != artist.browseId && value.name.trim().toLowerCase() == lower,
      );
      _memSubscribedArtists[artist.browseId] = artist;
      return;
    }

    await _db!.transaction((txn) async {
      await txn.delete(
        'subscribed_artists',
        where: 'LOWER(name) = ? AND browse_id != ?',
        whereArgs: [artist.name.trim().toLowerCase(), artist.browseId],
      );
      await txn.insert(
        'subscribed_artists',
        {
          'browse_id': artist.browseId,
          'name': artist.name,
          'avatar_url': artist.avatarUrl,
          'subscriber_count': artist.subscriberCountText,
          'subscribed_at': artist.subscribedAtMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> removeSubscribedArtist(String browseId, {String? name}) async {
    final lowerName = name?.trim().toLowerCase();
    if (_useMemory) {
      _memSubscribedArtists.remove(browseId);
      if (lowerName != null && lowerName.isNotEmpty) {
        _memSubscribedArtists.removeWhere(
          (_, value) => value.name.trim().toLowerCase() == lowerName,
        );
      }
      return;
    }

    await _db!.delete(
      'subscribed_artists',
      where: lowerName != null && lowerName.isNotEmpty
          ? 'browse_id = ? OR LOWER(name) = ?'
          : 'browse_id = ?',
      whereArgs: lowerName != null && lowerName.isNotEmpty
          ? [browseId, lowerName]
          : [browseId],
    );
  }

  // ---- Full Database Export & Restore (Backup & Restore) ----

  Future<Map<String, dynamic>> exportAllData() async {
    final likedIds = await getLikedSongIds();
    final pinnedIds = await getPinnedSpeedDialIds();
    final history = await getAllPlayHistory();
    final playlists = await getCustomPlaylists();
    final onlineTracks = await getAllOnlineTracks();
    final subscribedArtists = await getSubscribedArtists();
    final searchHistory = await getSearchHistory(limit: 50);

    return {
      'likedSongIds': likedIds,
      'speedDialIds': pinnedIds,
      'subscribedArtists': subscribedArtists.map((a) => a.toJson()).toList(),
      'searchHistory': searchHistory,
      'playHistory': history
          .map(
            (h) => {
              'trackId': h.trackId,
              'playCount': h.playCount,
              'lastPlayedAtMs': h.lastPlayedAtMs,
            },
          )
          .toList(),
      'playlists': playlists
          .map(
            (pl) => {
              'id': pl.id,
              'name': pl.name,
              'createdAtMs': pl.createdAtMs,
              'trackIds': pl.trackIds,
            },
          )
          .toList(),
      'onlineTracks': onlineTracks
          .map(
            (t) => {
              'trackId': t.id,
              'sourceId': t.sourceId ?? '',
              'title': t.title,
              'artist': t.artist,
              'album': t.album,
              'durationMs': t.duration.inMilliseconds,
              'artworkUrl': t.artworkUrl,
              'sourceProvider': t.sourceProvider,
              'format': t.effectiveCodec,
            },
          )
          .toList(),
    };
  }

  Future<void> restoreAllData(Map<String, dynamic> data) async {
    final rawOnline = data['onlineTracks'];
    if (rawOnline is List) {
      for (final item in rawOnline.whereType<Map<String, dynamic>>()) {
        final sourceId = (item['sourceId'] as String?) ?? '';
        if (sourceId.isEmpty) continue;
        await upsertOnlineTrack(
          NeodymTrack.online(
            sourceId: sourceId,
            title: (item['title'] as String?) ?? 'Track',
            artist: (item['artist'] as String?) ?? 'Unknown Artist',
            album: (item['album'] as String?) ?? 'YouTube Music',
            duration: Duration(milliseconds: item['durationMs'] as int? ?? 0),
            artworkUrl: item['artworkUrl'] as String?,
            sourceProvider: (item['sourceProvider'] as String?) ?? 'youtube',
            format: (item['format'] as String?) ?? 'AAC',
          ),
        );
      }
    }

    final rawLikes = data['likedSongIds'];
    if (rawLikes is List) {
      for (final id in rawLikes.whereType<int>()) {
        await setLiked(id, liked: true);
      }
    }

    final rawPinned = data['speedDialIds'];
    if (rawPinned is List) {
      for (final id in rawPinned.whereType<int>()) {
        await setPinnedSpeedDial(id, pinned: true);
      }
    }

    final rawHistory = data['playHistory'];
    if (rawHistory is List) {
      for (final item in rawHistory.whereType<Map<String, dynamic>>()) {
        final trackId = item['trackId'] as int?;
        if (trackId == null) continue;
        final count = (item['playCount'] as int? ?? 1).clamp(1, 99999);
        final lastMs =
            item['lastPlayedAtMs'] as int? ??
            DateTime.now().millisecondsSinceEpoch;
        if (_useMemory) {
          _memHistory[trackId] = PlayHistoryEntry(
            trackId: trackId,
            playCount: count,
            lastPlayedAtMs: lastMs,
          );
        } else {
          await _db!.insert(
            'play_history',
            {
              'track_id': trackId,
              'play_count': count,
              'last_played_at': lastMs,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    }

    final rawPlaylists = data['playlists'];
    if (rawPlaylists is List) {
      for (final item in rawPlaylists.whereType<Map<String, dynamic>>()) {
        final id = (item['id'] as String?) ?? '';
        final name = (item['name'] as String?) ?? 'Restored Playlist';
        if (id.isEmpty) continue;
        final trackIds = (item['trackIds'] is List)
            ? (item['trackIds'] as List).whereType<int>().toList()
            : <int>[];
        await createPlaylist(id: id, name: name, initialTrackIds: trackIds);
      }
    }

    final rawSubscribed = data['subscribedArtists'];
    if (rawSubscribed is List) {
      for (final item in rawSubscribed.whereType<Map<String, dynamic>>()) {
        final artist = SubscribedArtistRecord.fromJson(item);
        if (artist.name.trim().isNotEmpty) {
          await upsertSubscribedArtist(artist);
        }
      }
    }

    final rawSearchHistory = data['searchHistory'];
    if (rawSearchHistory is List) {
      for (final q in rawSearchHistory.whereType<String>().toList().reversed) {
        await recordSearchQuery(q);
      }
    }
  }
}
