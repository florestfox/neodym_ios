import 'package:audio_service/audio_service.dart';
import 'package:on_audio_query/on_audio_query.dart';

/// Audio formats officially supported and indexed by Neodym (including ALAC).
const Set<String> kSupportedAudioFormats = {'mp3', 'flac', 'wav', 'm4a', 'alac'};

/// Lossless codec identifiers.
const Set<String> kLosslessCodecs = {'FLAC', 'WAV', 'ALAC'};

/// Mood categories displayed as interactive chips on the Home screen.
enum NeodymMood {
  all('all', ''),
  feelGood('feelGood', 'feel good upbeat pop indie hits audio'),
  relax('relax', 'chill lofi acoustic relax music audio'),
  sad('sad', 'sad emotional heartbreak ballad songs audio'),
  romance('romance', 'romantic love songs acoustic pop audio'),
  energize('energize', 'energize upbeat electronic pop hits audio'),
  commute('commute', 'night drive commute synth pop hits audio'),
  party('party', 'party dance club top hits music audio'),
  focus('focus', 'deep focus instrumental study music audio'),
  workout('workout', 'workout gym motivation hip hop edm audio'),
  sleep('sleep', 'calm sleep ambient piano rain music audio');

  const NeodymMood(this.key, this.searchQuery);

  final String key;
  final String searchQuery;
}

/// Real-time technical metadata extracted from local or streamed audio files.
class AudioTechInfo {
  const AudioTechInfo({
    required this.codec,
    this.bitDepth,
    this.sampleRateHz,
    this.bitrateKbps,
  });

  final String codec;
  final int? bitDepth;
  final int? sampleRateHz;
  final int? bitrateKbps;

  bool get isLossless => kLosslessCodecs.contains(codec.toUpperCase());

  /// Considered Hi-Res if lossless with >16-bit depth or >44.1kHz sample rate
  /// (or any audio file with >16-bit / >44.1kHz resolution).
  bool get isHiRes {
    final highBit = (bitDepth ?? 0) > 16;
    final highSample = (sampleRateHz ?? 0) > 44100;
    return highBit || (isLossless && highSample) || (sampleRateHz ?? 0) >= 88200;
  }

  /// Badge text: `HI-RES`, `LOSSLESS`, or `null` for standard lossy audio.
  String? get qualityBadgeLabel {
    if (isHiRes) return 'HI-RES';
    if (isLossless) return 'LOSSLESS';
    return null;
  }

  /// Human-readable sample rate label, e.g. `96kHz` or `44.1kHz`.
  String? get sampleRateLabel {
    final hz = sampleRateHz;
    if (hz == null || hz <= 0) return null;
    final khz = hz / 1000.0;
    final isWhole = (khz - khz.roundToDouble()).abs() < 0.01;
    return isWhole ? '${khz.round()}kHz' : '${khz.toStringAsFixed(1)}kHz';
  }

  /// Rich technical badge line, e.g. `24-bit / 96kHz • FLAC` or `320 kbps • MP3`.
  String get technicalSummary {
    final parts = <String>[];
    if (bitDepth != null && bitDepth! > 0) {
      parts.add('$bitDepth-bit');
    }
    final sr = sampleRateLabel;
    if (sr != null) {
      parts.add(sr);
    }

    final resolution = parts.join(' / ');
    if (resolution.isNotEmpty) {
      return '$resolution • ${codec.toUpperCase()}';
    }
    if (bitrateKbps != null && bitrateKbps! > 0) {
      return '$bitrateKbps kbps • ${codec.toUpperCase()}';
    }
    return codec.toUpperCase();
  }
}

/// Unified immutable representation of either a local audio file or an online
/// streamed/offline-saved track from YouTube Music or Spotify public catalog.
class NeodymTrack {
  const NeodymTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.duration,
    required this.uri,
    required this.filePath,
    required this.format,
    this.dateAdded,
    this.techInfo,
    this.isOnline = false,
    this.sourceId,
    this.artworkUrl,
    this.previewUrl,
    this.localArtworkPath,
    this.isExplicit = false,
    this.sourceProvider = 'local',
    this.isDownloadedOffline = false,
    this.offlineFilePath,
  });

  final int id;
  final String title;
  final String artist;
  final String album;
  final int? albumId;
  final Duration duration;
  final String uri;
  final String filePath;

  /// Uppercase audio format label (e.g. MP3, FLAC, WAV, M4A, ALAC, OPUS, AAC).
  final String format;

  /// Unix timestamp (seconds) when the file was added to device storage.
  final int? dateAdded;

  /// Extracted technical audio details (bit-depth, sample rate, bitrate, codec).
  final AudioTechInfo? techInfo;

  /// True for tracks discovered via YouTube Music / Spotify / Apple Music / Deezer / SoundCloud.
  final bool isOnline;

  /// Stable upstream identifier (e.g. YouTube video ID or prefixed platform ID).
  final String? sourceId;

  /// Remote artwork URL for online tracks.
  final String? artworkUrl;

  /// Direct MP3/M4A preview stream URL (e.g. from Deezer or Apple Music) used as
  /// resilient zero-ads fallback when upstream extraction is rate-limited.
  final String? previewUrl;

  /// Locally cached HD album cover path for 100% offline artwork rendering.
  final String? localArtworkPath;

  /// Whether upstream catalog flagged the track as explicit.
  final bool isExplicit;

  /// Origin provider: `'local'`, `'youtube'`, `'spotify'`, `'apple_music'`, `'deezer'`, or `'soundcloud'`.
  final String sourceProvider;

  /// True if an online track has been saved locally for offline playback.
  final bool isDownloadedOffline;

  /// Local disk path of an offline-downloaded online track.
  final String? offlineFilePath;

  /// Deterministic negative integer ID for online tracks so they never collide
  /// with MediaStore positive integer IDs in SQLite tables.
  static int stableOnlineId(String sourceId) {
    var hash = 0x811C9DC5;
    for (final unit in sourceId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return -(hash == 0 ? 1 : hash);
  }

  factory NeodymTrack.online({
    required String sourceId,
    required String title,
    required String artist,
    String album = 'YouTube Music',
    required Duration duration,
    String? artworkUrl,
    String? previewUrl,
    String? localArtworkPath,
    bool isExplicit = false,
    String sourceProvider = 'youtube',
    String format = 'AAC',
    AudioTechInfo? techInfo,
    bool isDownloadedOffline = false,
    String? offlineFilePath,
  }) {
    return NeodymTrack(
      id: stableOnlineId(sourceId),
      title: title,
      artist: artist,
      album: album,
      albumId: null,
      duration: duration,
      uri: offlineFilePath != null && offlineFilePath.isNotEmpty
          ? Uri.file(offlineFilePath).toString()
          : '',
      filePath: offlineFilePath ?? '',
      format: format.toUpperCase(),
      techInfo:
          techInfo ??
          AudioTechInfo(
            codec: format.toUpperCase(),
            bitrateKbps: 256,
          ),
      isOnline: true,
      sourceId: sourceId,
      artworkUrl: artworkUrl,
      previewUrl: previewUrl,
      localArtworkPath: localArtworkPath,
      isExplicit: isExplicit,
      sourceProvider: sourceProvider,
      isDownloadedOffline: isDownloadedOffline,
      offlineFilePath: offlineFilePath,
    );
  }

  String get effectiveCodec => (techInfo?.codec ?? format).toUpperCase();

  bool get isLossless =>
      techInfo?.isLossless ?? kLosslessCodecs.contains(format.toUpperCase());

  bool get isHiRes => techInfo?.isHiRes ?? false;

  bool get isHiResOrLossless => isHiRes || isLossless;

  /// Human-readable 5-platform badge label.
  String get sourcePlatformLabel {
    return switch (sourceProvider.toLowerCase()) {
      'spotify' => 'SPOTIFY',
      'apple_music' || 'apple' || 'itunes' => 'APPLE MUSIC',
      'deezer' => 'DEEZER',
      'soundcloud' => 'SOUNDCLOUD',
      'youtube' || 'yt_music' => 'YT MUSIC',
      _ => isOnline ? 'ONLINE' : 'LOCAL',
    };
  }

  String? get qualityBadgeLabel {
    if (techInfo != null && techInfo!.qualityBadgeLabel != null) {
      return techInfo!.qualityBadgeLabel;
    }
    if (isLossless) return 'LOSSLESS';
    if (isDownloadedOffline) return 'OFFLINE';
    if (isOnline) {
      return sourcePlatformLabel;
    }
    return null;
  }

  String get technicalSummary =>
      techInfo?.technicalSummary ?? effectiveCodec;

  /// Parent directory path derived from [filePath].
  String get folderPath {
    final normalized = filePath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return '/Music';
    return normalized.substring(0, idx);
  }

  /// Friendly leaf folder name.
  String get folderName {
    final dir = folderPath;
    final idx = dir.lastIndexOf('/');
    if (idx == -1 || idx == dir.length - 1) return dir;
    return dir.substring(idx + 1);
  }

  /// Lightweight JSON map used for caching online Home discovery feeds.
  Map<String, dynamic> toCacheMap() {
    return <String, dynamic>{
      'sourceId': sourceId ?? '',
      'title': title,
      'artist': artist,
      'album': album,
      'durationMs': duration.inMilliseconds,
      'artworkUrl': artworkUrl,
      'previewUrl': previewUrl,
      'isExplicit': isExplicit,
      'sourceProvider': sourceProvider,
      'format': format,
    };
  }

  /// Restores an online [NeodymTrack] from a lightweight cached JSON map.
  factory NeodymTrack.fromCacheMap(Map<String, dynamic> map) {
    final sourceId = (map['sourceId'] as String?)?.trim() ?? '';
    return NeodymTrack.online(
      sourceId: sourceId,
      title: (map['title'] as String?)?.trim() ?? 'Unknown Track',
      artist: (map['artist'] as String?)?.trim() ?? 'YouTube Music',
      album: (map['album'] as String?)?.trim() ?? 'YouTube Music',
      duration: Duration(milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0),
      artworkUrl: map['artworkUrl'] as String?,
      previewUrl: map['previewUrl'] as String?,
      isExplicit: (map['isExplicit'] as bool?) ?? false,
      sourceProvider: (map['sourceProvider'] as String?) ?? 'youtube',
      format: (map['format'] as String?) ?? 'AAC',
    );
  }

  NeodymTrack copyWith({
    AudioTechInfo? techInfo,
    String? format,
    String? uri,
    String? filePath,
    bool? isDownloadedOffline,
    String? offlineFilePath,
    String? artworkUrl,
    String? previewUrl,
    String? localArtworkPath,
    bool? isExplicit,
    String? sourceProvider,
  }) {
    return NeodymTrack(
      id: id,
      title: title,
      artist: artist,
      album: album,
      albumId: albumId,
      duration: duration,
      uri: uri ?? this.uri,
      filePath: filePath ?? this.filePath,
      format: format ?? this.format,
      dateAdded: dateAdded,
      techInfo: techInfo ?? this.techInfo,
      isOnline: isOnline,
      sourceId: sourceId,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      previewUrl: previewUrl ?? this.previewUrl,
      localArtworkPath: localArtworkPath ?? this.localArtworkPath,
      isExplicit: isExplicit ?? this.isExplicit,
      sourceProvider: sourceProvider ?? this.sourceProvider,
      isDownloadedOffline: isDownloadedOffline ?? this.isDownloadedOffline,
      offlineFilePath: offlineFilePath ?? this.offlineFilePath,
    );
  }

  /// Extracts a normalized lowercase file extension from a [SongModel].
  static String extractExtension(SongModel song) {
    final direct = song.fileExtension.trim().toLowerCase();
    if (direct.isNotEmpty) {
      return direct.startsWith('.') ? direct.substring(1) : direct;
    }

    for (final candidate in [song.data, song.displayName]) {
      final dotIndex = candidate.lastIndexOf('.');
      if (dotIndex != -1 && dotIndex < candidate.length - 1) {
        return candidate.substring(dotIndex + 1).trim().toLowerCase();
      }
    }
    return '';
  }

  static bool isSupportedSong(SongModel song) {
    final ext = extractExtension(song);
    if (!kSupportedAudioFormats.contains(ext)) {
      return false;
    }
    return song.data.isNotEmpty || (song.uri != null && song.uri!.isNotEmpty);
  }

  factory NeodymTrack.fromSongModel(SongModel song) {
    final ext = extractExtension(song);
    final rawArtist = song.artist?.trim();
    final artist =
        (rawArtist == null || rawArtist.isEmpty || rawArtist == '<unknown>')
        ? 'Unknown Artist'
        : rawArtist;

    final rawAlbum = song.album?.trim();
    final album =
        (rawAlbum == null || rawAlbum.isEmpty || rawAlbum == '<unknown>')
        ? 'Unknown Album'
        : rawAlbum;

    final rawTitle = song.title.trim();
    final title = rawTitle.isEmpty ? song.displayNameWOExt : rawTitle;

    final resolvedUri = (song.uri != null && song.uri!.isNotEmpty)
        ? song.uri!
        : Uri.file(song.data).toString();

    return NeodymTrack(
      id: song.id,
      title: title,
      artist: artist,
      album: album,
      albumId: song.albumId,
      duration: Duration(milliseconds: song.duration ?? 0),
      uri: resolvedUri,
      filePath: song.data,
      format: ext.toUpperCase(),
      dateAdded: song.dateAdded,
    );
  }

  MediaItem toMediaItem() {
    return MediaItem(
      id: id.toString(),
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artUri: (localArtworkPath != null && localArtworkPath!.isNotEmpty)
          ? Uri.file(localArtworkPath!)
          : ((artworkUrl != null && artworkUrl!.isNotEmpty)
                ? Uri.tryParse(artworkUrl!)
                : null),
      extras: <String, dynamic>{
        'songId': id,
        'albumId': albumId,
        'uri': uri,
        'filePath': filePath,
        'format': effectiveCodec,
        'dateAdded': dateAdded,
        'bitDepth': techInfo?.bitDepth,
        'sampleRateHz': techInfo?.sampleRateHz,
        'bitrateKbps': techInfo?.bitrateKbps,
        'isOnline': isOnline,
        'sourceId': sourceId,
        'artworkUrl': artworkUrl,
        'previewUrl': previewUrl,
        'localArtworkPath': localArtworkPath,
        'isExplicit': isExplicit,
        'sourceProvider': sourceProvider,
        'isDownloadedOffline': isDownloadedOffline,
        'offlineFilePath': offlineFilePath,
      },
    );
  }

  static NeodymTrack? fromMediaItem(MediaItem? item) {
    if (item == null) return null;
    final extras = item.extras ?? const <String, dynamic>{};
    final songId = extras['songId'] is int
        ? extras['songId'] as int
        : int.tryParse(item.id) ?? 0;
    final format = (extras['format'] as String?) ?? 'AUDIO';
    final bitDepth = extras['bitDepth'] as int?;
    final sampleRateHz = extras['sampleRateHz'] as int?;
    final bitrateKbps = extras['bitrateKbps'] as int?;
    return NeodymTrack(
      id: songId,
      title: item.title,
      artist: item.artist ?? 'Unknown Artist',
      album: item.album ?? 'Unknown Album',
      albumId: extras['albumId'] as int?,
      duration: item.duration ?? Duration.zero,
      uri: (extras['uri'] as String?) ?? '',
      filePath: (extras['filePath'] as String?) ?? '',
      format: format,
      dateAdded: extras['dateAdded'] as int?,
      isOnline: (extras['isOnline'] as bool?) ?? false,
      sourceId: extras['sourceId'] as String?,
      artworkUrl: extras['artworkUrl'] as String?,
      previewUrl: extras['previewUrl'] as String?,
      localArtworkPath: extras['localArtworkPath'] as String?,
      isExplicit: (extras['isExplicit'] as bool?) ?? false,
      sourceProvider: (extras['sourceProvider'] as String?) ?? 'local',
      isDownloadedOffline: (extras['isDownloadedOffline'] as bool?) ?? false,
      offlineFilePath: extras['offlineFilePath'] as String?,
      techInfo: (bitDepth != null || sampleRateHz != null || bitrateKbps != null)
          ? AudioTechInfo(
              codec: format,
              bitDepth: bitDepth,
              sampleRateHz: sampleRateHz,
              bitrateKbps: bitrateKbps,
            )
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is NeodymTrack && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

/// Immutable album grouping derived from scanned local tracks.
class NeodymAlbum {
  const NeodymAlbum({
    required this.id,
    required this.name,
    required this.artist,
    required this.tracks,
  });

  final int id;
  final String name;
  final String artist;
  final List<NeodymTrack> tracks;

  int get artworkSongId => tracks.isNotEmpty ? tracks.first.id : id;

  bool get hasHiRes => tracks.any((t) => t.isHiResOrLossless);

  Duration get totalDuration => tracks.fold(
    Duration.zero,
    (sum, track) => sum + track.duration,
  );
}

/// Immutable directory grouping for browsing local audio by Folders.
class NeodymFolder {
  const NeodymFolder({
    required this.path,
    required this.name,
    required this.tracks,
  });

  final String path;
  final String name;
  final List<NeodymTrack> tracks;

  int get hiResCount => tracks.where((t) => t.isHiResOrLossless).length;

  int get coverSongId => tracks.isNotEmpty ? tracks.first.id : 0;

  Duration get totalDuration => tracks.fold(
    Duration.zero,
    (sum, track) => sum + track.duration,
  );
}

/// Represents either a device playlist, Smart List, or a user-created playlist.
class NeodymPlaylist {
  const NeodymPlaylist({
    required this.id,
    required this.name,
    required this.tracks,
    this.isSystem = false,
    this.isSmart = false,
    this.systemPlaylistId,
  });

  final String id;
  final String name;
  final List<NeodymTrack> tracks;
  final bool isSystem;
  final bool isSmart;
  final int? systemPlaylistId;

  bool get canReorder => !isSystem && !isSmart;

  int? get coverSongId => tracks.isNotEmpty ? tracks.first.id : null;

  String? get coverArtworkUrl =>
      tracks.isNotEmpty ? tracks.first.artworkUrl : null;

  Duration get totalDuration => tracks.fold(
    Duration.zero,
    (sum, track) => sum + track.duration,
  );

  NeodymPlaylist copyWith({
    String? name,
    List<NeodymTrack>? tracks,
  }) {
    return NeodymPlaylist(
      id: id,
      name: name ?? this.name,
      tracks: tracks ?? this.tracks,
      isSystem: isSystem,
      isSmart: isSmart,
      systemPlaylistId: systemPlaylistId,
    );
  }
}

/// Formats a [Duration] into `mm:ss` or `hh:mm:ss`.
String formatDuration(Duration duration) {
  final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;

  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$mm:$ss';
  }
  return '$mm:$ss';
}
