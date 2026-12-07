import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/audio_metadata_service.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

/// Snapshot returned after scanning device audio storage.
class LibraryScanResult {
  const LibraryScanResult({
    required this.songs,
    required this.albums,
    required this.folders,
    required this.playlists,
  });

  final List<NeodymTrack> songs;
  final List<NeodymAlbum> albums;
  final List<NeodymFolder> folders;
  final List<NeodymPlaylist> playlists;

  static const LibraryScanResult empty = LibraryScanResult(
    songs: [],
    albums: [],
    folders: [],
    playlists: [],
  );
}

enum AudioPermissionState {
  unknown,
  granted,
  denied,
  permanentlyDenied,
}

/// Manages runtime storage/audio permissions, local music indexing via
/// `permission_handler` + `on_audio_query`, folder grouping, and one-time
/// background Isolate Hi-Res metadata extraction cached permanently in SQLite.
class LibraryService {
  LibraryService({
    OnAudioQuery? audioQuery,
    AudioMetadataService? metadataService,
  }) : _audioQuery = audioQuery ?? OnAudioQuery(),
       _metadataService = metadataService ?? AudioMetadataService();

  final OnAudioQuery _audioQuery;
  final AudioMetadataService _metadataService;

  OnAudioQuery get audioQuery => _audioQuery;
  AudioMetadataService get metadataService => _metadataService;

  Future<AudioPermissionState> checkPermissionStatus() async {
    if (kIsWeb) return AudioPermissionState.denied;

    try {
      if (Platform.isAndroid) {
        final audioStatus = await Permission.audio.status;
        if (audioStatus.isGranted) return AudioPermissionState.granted;

        final storageStatus = await Permission.storage.status;
        if (storageStatus.isGranted) return AudioPermissionState.granted;

        final pluginGranted = await _audioQuery.permissionsStatus();
        if (pluginGranted) return AudioPermissionState.granted;

        if (audioStatus.isPermanentlyDenied &&
            storageStatus.isPermanentlyDenied) {
          return AudioPermissionState.permanentlyDenied;
        }
        return AudioPermissionState.denied;
      }

      if (Platform.isIOS) {
        final status = await Permission.mediaLibrary.status;
        if (status.isGranted) return AudioPermissionState.granted;
        if (status.isPermanentlyDenied) {
          return AudioPermissionState.permanentlyDenied;
        }
        return AudioPermissionState.denied;
      }

      return AudioPermissionState.denied;
    } catch (_) {
      return AudioPermissionState.denied;
    }
  }

  Future<AudioPermissionState> requestPermission() async {
    if (kIsWeb) return AudioPermissionState.denied;

    try {
      if (Platform.isAndroid) {
        final audioStatus = await Permission.audio.request();
        if (audioStatus.isGranted) {
          await _requestNotificationSoftly();
          return AudioPermissionState.granted;
        }

        final storageStatus = await Permission.storage.request();
        if (storageStatus.isGranted) {
          return AudioPermissionState.granted;
        }

        final pluginGranted = await _audioQuery.permissionsRequest();
        if (pluginGranted) {
          await _requestNotificationSoftly();
          return AudioPermissionState.granted;
        }

        if (audioStatus.isPermanentlyDenied ||
            storageStatus.isPermanentlyDenied) {
          return AudioPermissionState.permanentlyDenied;
        }
        return AudioPermissionState.denied;
      }

      if (Platform.isIOS) {
        final status = await Permission.mediaLibrary.request();
        if (status.isGranted) {
          return AudioPermissionState.granted;
        }
        final pluginGranted = await _audioQuery.permissionsRequest();
        if (pluginGranted) {
          return AudioPermissionState.granted;
        }
        if (status.isPermanentlyDenied) {
          return AudioPermissionState.permanentlyDenied;
        }
        return AudioPermissionState.denied;
      }

      return AudioPermissionState.denied;
    } catch (_) {
      return AudioPermissionState.denied;
    }
  }

  Future<void> _requestNotificationSoftly() async {
    try {
      final status = await Permission.notification.status;
      if (!status.isGranted && !status.isPermanentlyDenied) {
        await Permission.notification.request();
      }
    } catch (_) {
      // Optional notification permission; playback still works if declined.
    }
  }

  Future<bool> openSystemSettings() => openAppSettings();

  /// Scans local audio files filtered to MP3, FLAC, WAV, M4A, and ALAC.
  /// Reads previously extracted Hi-Res metadata from SQLite first and runs
  /// `audio_metadata_reader` inside a background Isolate ONLY for uncached files!
  Future<LibraryScanResult> scanLibrary({NeodymDatabase? database}) async {
    final rawSongs = await _audioQuery.querySongs(
      sortType: SongSortType.TITLE,
      orderType: OrderType.ASC_OR_SMALLER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );

    final baseSongs = rawSongs
        .where(NeodymTrack.isSupportedSong)
        .map(NeodymTrack.fromSongModel)
        .toList();

    final songs = await _enrichTracksViaCacheAndIsolate(baseSongs, database);

    final albums = groupAlbums(songs);
    final folders = groupFolders(songs);
    final playlists = await _querySystemPlaylists(songs);

    return LibraryScanResult(
      songs: songs,
      albums: albums,
      folders: folders,
      playlists: playlists,
    );
  }

  Future<List<NeodymTrack>> _enrichTracksViaCacheAndIsolate(
    List<NeodymTrack> baseSongs,
    NeodymDatabase? database,
  ) async {
    final cached = database != null
        ? await database.getAllLocalMetadataCache()
        : <String, AudioTechInfo>{};

    final uncachedJobs = <(String, String)>[];
    for (final song in baseSongs) {
      if (song.filePath.isNotEmpty && !cached.containsKey(song.filePath)) {
        uncachedJobs.add((song.filePath, song.format));
      }
    }

    if (uncachedJobs.isNotEmpty) {
      Map<String, AudioTechInfo> freshlyParsed;
      if (!kIsWeb) {
        freshlyParsed = await Isolate.run(
          () => _inspectMetadataBatchInIsolate(uncachedJobs),
        );
      } else {
        freshlyParsed = {};
      }
      cached.addAll(freshlyParsed);
      if (database != null && freshlyParsed.isNotEmpty) {
        await database.saveLocalMetadataBatch(freshlyParsed);
      }
    }

    return baseSongs.map((track) {
      final tech = cached[track.filePath];
      if (tech == null) return track;
      return track.copyWith(techInfo: tech, format: tech.codec);
    }).toList();
  }

  /// Reads embedded lyrics from a local audio file on demand via background Isolate.
  Future<String?> readEmbeddedLyrics(String filePath) async {
    if (filePath.isEmpty || kIsWeb) return null;
    try {
      return await Isolate.run(() => AudioMetadataService.readLyricsSync(filePath));
    } catch (_) {
      return null;
    }
  }

  static List<NeodymAlbum> groupAlbums(List<NeodymTrack> songs) {
    final byKey = <String, List<NeodymTrack>>{};

    for (final track in songs) {
      final key = track.albumId != null
          ? 'id_${track.albumId}'
          : 'name_${track.album.toLowerCase()}';
      byKey.putIfAbsent(key, () => []).add(track);
    }

    final albums = byKey.values.map((albumTracks) {
      final first = albumTracks.first;
      return NeodymAlbum(
        id: first.albumId ?? first.id,
        name: first.album,
        artist: first.artist,
        tracks: albumTracks,
      );
    }).toList();

    albums.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return albums;
  }

  static List<NeodymFolder> groupFolders(List<NeodymTrack> songs) {
    final byPath = <String, List<NeodymTrack>>{};

    for (final track in songs) {
      byPath.putIfAbsent(track.folderPath, () => []).add(track);
    }

    final folders = byPath.entries.map((entry) {
      final first = entry.value.first;
      return NeodymFolder(
        path: entry.key,
        name: first.folderName,
        tracks: entry.value,
      );
    }).toList();

    folders.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return folders;
  }

  Future<List<NeodymPlaylist>> _querySystemPlaylists(
    List<NeodymTrack> indexedSongs,
  ) async {
    final songsById = {for (final s in indexedSongs) s.id: s};
    try {
      final rawPlaylists = await _audioQuery.queryPlaylists(
        sortType: PlaylistSortType.PLAYLIST,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      final result = <NeodymPlaylist>[];
      for (final playlist in rawPlaylists) {
        List<NeodymTrack> tracks = [];
        try {
          final playlistSongs = await _audioQuery.queryAudiosFrom(
            AudiosFromType.PLAYLIST,
            playlist.id,
            ignoreCase: true,
          );
          tracks = playlistSongs
              .where(NeodymTrack.isSupportedSong)
              .map(
                (song) => songsById[song.id] ?? NeodymTrack.fromSongModel(song),
              )
              .toList();
        } catch (_) {
          tracks = [];
        }

        result.add(
          NeodymPlaylist(
            id: 'system_${playlist.id}',
            name: playlist.playlist,
            tracks: tracks,
            isSystem: true,
            systemPlaylistId: playlist.id,
          ),
        );
      }
      return result;
    } catch (_) {
      return [];
    }
  }
}

/// Top-level worker executed inside [Isolate.run] to keep the main UI thread
/// locked at 60fps/120fps during initial library indexing.
Future<Map<String, AudioTechInfo>> _inspectMetadataBatchInIsolate(
  List<(String, String)> jobs,
) async {
  final service = AudioMetadataService();
  final output = <String, AudioTechInfo>{};
  for (final (path, format) in jobs) {
    output[path] = await service.inspectFile(path, fallbackFormat: format);
  }
  return output;
}
