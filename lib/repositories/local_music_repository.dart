import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/library_service.dart';
import 'package:neodym/services/neodym_database.dart';

/// Dedicated repository strictly for **physical local device audio files**
/// (Songs, Albums, Folders, Device Playlists) and **physically downloaded
/// offline tracks**. Never mixes un-downloaded online streaming tracks.
class LocalMusicRepository {
  LocalMusicRepository({
    required this.libraryService,
  });

  final LibraryService libraryService;

  List<NeodymTrack> _songs = const [];
  List<NeodymAlbum> _albums = const [];
  List<NeodymFolder> _folders = const [];
  List<NeodymPlaylist> _systemPlaylists = const [];

  List<NeodymTrack> get songs => List.unmodifiable(_songs);
  List<NeodymAlbum> get albums => List.unmodifiable(_albums);
  List<NeodymFolder> get folders => List.unmodifiable(_folders);
  List<NeodymPlaylist> get systemPlaylists =>
      List.unmodifiable(_systemPlaylists);

  int get hiResCount => _songs.where((t) => t.isHiResOrLossless).length;

  Future<AudioPermissionState> checkPermissionStatus() =>
      libraryService.checkPermissionStatus();

  Future<AudioPermissionState> requestPermission() =>
      libraryService.requestPermission();

  Future<void> openSystemSettings() => libraryService.openSystemSettings();

  /// Scans physical device storage via [LibraryService] + SQLite Hi-Res cache.
  Future<void> scanDeviceLibrary({required NeodymDatabase database}) async {
    final result = await libraryService.scanLibrary(database: database);
    // Enforce strict local-only invariant (`!track.isOnline`)
    _songs = result.songs.where((t) => !t.isOnline).toList(growable: false);
    _albums = result.albums;
    _folders = result.folders;
    _systemPlaylists = result.playlists;
  }

  /// Filters strictly physical device songs (never returns online stream tracks).
  List<NeodymTrack> filterDeviceSongs({
    String query = '',
    String? format,
    bool hiResOnly = false,
  }) {
    final q = query.trim().toLowerCase();
    return _songs.where((track) {
      if (track.isOnline) return false;
      if (hiResOnly && !track.isHiResOrLossless) return false;
      if (format != null && track.effectiveCodec != format) return false;
      if (q.isEmpty) return true;
      return track.title.toLowerCase().contains(q) ||
          track.artist.toLowerCase().contains(q) ||
          track.album.toLowerCase().contains(q) ||
          track.effectiveCodec.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  /// Filters strictly physical device albums.
  List<NeodymAlbum> filterDeviceAlbums({
    String query = '',
    bool hiResOnly = false,
  }) {
    final q = query.trim().toLowerCase();
    return _albums.where((album) {
      if (hiResOnly && !album.hasHiRes) return false;
      if (q.isEmpty) return true;
      return album.name.toLowerCase().contains(q) ||
          album.artist.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  /// Filters strictly physical device folders.
  List<NeodymFolder> filterDeviceFolders({
    String query = '',
    bool hiResOnly = false,
  }) {
    final q = query.trim().toLowerCase();
    return _folders.where((folder) {
      if (hiResOnly && folder.hiResCount == 0) return false;
      if (q.isEmpty) return true;
      return folder.name.toLowerCase().contains(q) ||
          folder.path.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  /// Returns tracks that are physically saved for offline playback on device storage.
  List<NeodymTrack> downloadedOfflineTracks(Iterable<NeodymTrack> knownTracks) {
    return knownTracks
        .where(
          (t) =>
              t.isDownloadedOffline &&
              (t.offlineFilePath != null && t.offlineFilePath!.isNotEmpty),
        )
        .toList(growable: false);
  }

  Future<String?> readEmbeddedLyrics(String filePath) =>
      libraryService.readEmbeddedLyrics(filePath);
}
