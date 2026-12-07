import 'package:neodym/models/neodym_track.dart';

/// Type of item displayed in YouTube Music artist shelves, Home carousels,
/// and online search cards.
enum OnlineCatalogItemKind {
  song,
  video,
  album,
  single,
  playlist,
  artist,
}

/// Unified immutable item for YouTube Music Albums, Singles & EPs, Videos,
/// Live Performances, Playlists, and Artists.
class OnlineCatalogItem {
  const OnlineCatalogItem({
    required this.id,
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.artworkUrl,
    this.playlistId,
    this.videoId,
    this.artistName,
    this.artistBrowseId,
    this.year,
    this.isExplicit = false,
    this.isWidescreen = false,
  });

  final String id;
  final OnlineCatalogItemKind kind;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final String? playlistId;
  final String? videoId;
  final String? artistName;
  final String? artistBrowseId;
  final String? year;
  final bool isExplicit;
  final bool isWidescreen;

  bool get isPlayableVideoOrSong =>
      (kind == OnlineCatalogItemKind.song ||
          kind == OnlineCatalogItemKind.video) &&
      (videoId != null && videoId!.length == 11);

  bool get isCollection =>
      kind == OnlineCatalogItemKind.album ||
      kind == OnlineCatalogItemKind.single ||
      kind == OnlineCatalogItemKind.playlist;

  bool get isArtist => kind == OnlineCatalogItemKind.artist;

  /// Converts a playable song or video item directly into a [NeodymTrack].
  NeodymTrack? toTrack({String? fallbackArtist, String? fallbackAlbum}) {
    final vid = videoId ?? (id.length == 11 ? id : null);
    if (vid == null || vid.length != 11) return null;
    final resolvedArtist =
        (artistName != null && artistName!.trim().isNotEmpty)
        ? artistName!.trim()
        : (fallbackArtist != null && fallbackArtist.trim().isNotEmpty
              ? fallbackArtist.trim()
              : (subtitle.isNotEmpty
                    ? subtitle.split('•').first.trim()
                    : 'YouTube Music'));
    return NeodymTrack.online(
      sourceId: vid,
      title: title,
      artist: resolvedArtist.isEmpty ? 'YouTube Music' : resolvedArtist,
      album: fallbackAlbum ?? (kind == OnlineCatalogItemKind.video ? 'Videos' : 'YouTube Music'),
      duration: Duration.zero,
      artworkUrl: artworkUrl ?? 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
      isExplicit: isExplicit,
      sourceProvider: 'youtube',
      format: 'AAC',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'kind': kind.name,
    'title': title,
    'subtitle': subtitle,
    'artworkUrl': artworkUrl,
    'playlistId': playlistId,
    'videoId': videoId,
    'artistName': artistName,
    'artistBrowseId': artistBrowseId,
    'year': year,
    'isExplicit': isExplicit,
    'isWidescreen': isWidescreen,
  };

  factory OnlineCatalogItem.fromJson(Map<String, dynamic> map) {
    final kindName = (map['kind'] as String?) ?? '';
    final kind = OnlineCatalogItemKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => OnlineCatalogItemKind.album,
    );
    return OnlineCatalogItem(
      id: (map['id'] as String?) ?? '',
      kind: kind,
      title: (map['title'] as String?) ?? '',
      subtitle: (map['subtitle'] as String?) ?? '',
      artworkUrl: map['artworkUrl'] as String?,
      playlistId: map['playlistId'] as String?,
      videoId: map['videoId'] as String?,
      artistName: map['artistName'] as String?,
      artistBrowseId: map['artistBrowseId'] as String?,
      year: map['year'] as String?,
      isExplicit: (map['isExplicit'] as bool?) ?? false,
      isWidescreen: (map['isWidescreen'] as bool?) ?? false,
    );
  }
}

/// Visual layout and semantic kind for an Artist Profile carousel section.
enum OnlineArtistSectionKind {
  albums,
  singlesAndEps,
  videos,
  livePerformances,
  featuredOn,
  artistPlaylists,
  similarArtists,
  other,
}

/// Horizontal carousel section inside [OnlineArtistProfile] (e.g. Albums,
/// Singles & EPs, Videos, Live performances, Featured on, Playlists by Artist,
/// Fans might also like).
class OnlineArtistSection {
  const OnlineArtistSection({
    required this.title,
    required this.kind,
    required this.items,
    this.moreBrowseId,
    this.moreParams,
  });

  final String title;
  final OnlineArtistSectionKind kind;
  final List<OnlineCatalogItem> items;
  final String? moreBrowseId;
  final String? moreParams;

  bool get isWidescreen =>
      kind == OnlineArtistSectionKind.videos ||
      kind == OnlineArtistSectionKind.livePerformances;

  bool get hasMore =>
      (moreBrowseId != null && moreBrowseId!.isNotEmpty) || items.length > 4;
}

/// Full YouTube Music Artist Profile payload (Header, About bio, Top Songs,
/// Discography, Videos, Live Performances, Featured On, Playlists, & Similar Artists).
class OnlineArtistProfile {
  const OnlineArtistProfile({
    required this.browseId,
    required this.name,
    this.avatarUrl,
    this.subscriberCountText,
    this.monthlyAudienceText,
    this.description,
    this.descriptionAttribution,
    this.radioPlaylistId,
    this.shufflePlaylistId,
    this.songsBrowseId,
    this.songsParams,
    this.topSongs = const [],
    this.sections = const [],
  });

  final String browseId;
  final String name;
  final String? avatarUrl;
  final String? subscriberCountText;
  final String? monthlyAudienceText;
  final String? description;
  final String? descriptionAttribution;
  final String? radioPlaylistId;
  final String? shufflePlaylistId;
  final String? songsBrowseId;
  final String? songsParams;
  final List<NeodymTrack> topSongs;
  final List<OnlineArtistSection> sections;

  /// Canonical YouTube Music channel URL copied by the top-right Copy Link action.
  String get shareUrl {
    if (browseId.startsWith('UC')) {
      return 'https://music.youtube.com/channel/$browseId';
    }
    return 'https://music.youtube.com/search?q=${Uri.encodeQueryComponent(name)}';
  }

  bool get hasAboutContent =>
      (subscriberCountText != null && subscriberCountText!.trim().isNotEmpty) ||
      (monthlyAudienceText != null && monthlyAudienceText!.trim().isNotEmpty) ||
      (description != null && description!.trim().isNotEmpty);
}

/// Full Online Album, Single & EP, or Playlist detail payload fetched from
/// YouTube Music Innertube.
class OnlineCollectionDetail {
  const OnlineCollectionDetail({
    required this.browseId,
    this.playlistId,
    required this.kind,
    required this.title,
    required this.artistName,
    this.artistBrowseId,
    this.year,
    this.subtitle,
    this.description,
    this.artworkUrl,
    this.isExplicit = false,
    this.tracks = const [],
  });

  final String browseId;
  final String? playlistId;
  final OnlineCatalogItemKind kind;
  final String title;
  final String artistName;
  final String? artistBrowseId;
  final String? year;
  final String? subtitle;
  final String? description;
  final String? artworkUrl;
  final bool isExplicit;
  final List<NeodymTrack> tracks;

  String get shareUrl {
    final pl = playlistId?.trim();
    if (pl != null && pl.isNotEmpty) {
      final clean = pl.startsWith('VL') ? pl.substring(2) : pl;
      return 'https://music.youtube.com/playlist?list=$clean';
    }
    if (browseId.startsWith('VL')) {
      return 'https://music.youtube.com/playlist?list=${browseId.substring(2)}';
    }
    if (browseId.isNotEmpty) {
      return 'https://music.youtube.com/browse/$browseId';
    }
    return 'https://music.youtube.com/search?q=${Uri.encodeQueryComponent('$title $artistName')}';
  }
}

/// Persisted Subscribed / Followed Artist record stored in SQLite.
class SubscribedArtistRecord {
  const SubscribedArtistRecord({
    required this.browseId,
    required this.name,
    this.avatarUrl,
    this.subscriberCountText,
    required this.subscribedAtMs,
  });

  final String browseId;
  final String name;
  final String? avatarUrl;
  final String? subscriberCountText;
  final int subscribedAtMs;

  static String fallbackIdForName(String name) =>
      'artist:${name.trim().toLowerCase()}';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'browseId': browseId,
    'name': name,
    'avatarUrl': avatarUrl,
    'subscriberCountText': subscriberCountText,
    'subscribedAtMs': subscribedAtMs,
  };

  factory SubscribedArtistRecord.fromJson(Map<String, dynamic> map) {
    final name = (map['name'] as String?)?.trim() ?? 'Unknown Artist';
    final rawId = (map['browseId'] as String?)?.trim() ?? '';
    return SubscribedArtistRecord(
      browseId: rawId.isNotEmpty ? rawId : fallbackIdForName(name),
      name: name,
      avatarUrl: map['avatarUrl'] as String?,
      subscriberCountText: map['subscriberCountText'] as String?,
      subscribedAtMs:
          (map['subscribedAtMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}
