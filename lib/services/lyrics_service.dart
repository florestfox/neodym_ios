import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/library_service.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:path/path.dart' as p;

/// Origin of a loaded lyrics payload.
enum LyricsSource { localLrc, embedded, cached, lrclib, none }

/// Single time-synced lyric line parsed from LRC (`[mm:ss.xx]`).
class LyricsLine {
  const LyricsLine({
    required this.timestamp,
    required this.text,
  });

  final Duration timestamp;
  final String text;
}

/// Parsed lyrics supporting both time-synced LRC lines and static plain lines.
class ParsedLyrics {
  const ParsedLyrics({
    required this.syncedLines,
    required this.plainLines,
    required this.rawText,
    required this.source,
  });

  static const ParsedLyrics empty = ParsedLyrics(
    syncedLines: [],
    plainLines: [],
    rawText: '',
    source: LyricsSource.none,
  );

  final List<LyricsLine> syncedLines;
  final List<String> plainLines;
  final String rawText;
  final LyricsSource source;

  bool get isSynced => syncedLines.isNotEmpty;
  bool get isEmpty => syncedLines.isEmpty && plainLines.isEmpty;

  /// All displayable text lines (synced or plain) for line-selection / sharing.
  List<String> get allDisplayLines {
    if (isSynced) {
      return syncedLines.map((l) => l.text).toList(growable: false);
    }
    return plainLines;
  }

  /// Binary-searches the active synced line index for [position] in `O(log n)`.
  /// Returns `-1` if [syncedLines] is empty or [position] precedes line 0.
  int activeIndexAt(Duration position) {
    if (syncedLines.isEmpty) return -1;
    if (position < syncedLines.first.timestamp) return -1;

    var low = 0;
    var high = syncedLines.length - 1;
    var best = 0;

    while (low <= high) {
      final mid = (low + high) >> 1;
      final lineTime = syncedLines[mid].timestamp;
      if (lineTime <= position) {
        best = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return best;
  }
}

/// Automatic Lyrics fetcher, LRC parser, and SQLite offline cacher:
/// 1. Checks local `.lrc` sidecar file in the same directory as the audio file
/// 2. Checks local SQLite `lyrics_cache` for previously saved lyrics
/// 3. Checks embedded ID3/Vorbis lyrics for local files
/// 4. Queries public key-free LRCLIB API (`/api/get` with fallback to `/api/search`)
///    and caches the result locally for future offline playback.
class LyricsService {
  LyricsService({
    required this.database,
    this.libraryService,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const String _lrclibBase = 'https://lrclib.net';
  static const Map<String, String> _headers = {
    'User-Agent': 'Neodym Hi-Res Music Player v1.0.0 (https://neodym.app)',
    'Accept': 'application/json',
  };

  static final RegExp _lrcTimeTag = RegExp(
    r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );
  static final RegExp _lrcOffsetTag = RegExp(
    r'^\s*\[offset:\s*([+-]?\d+)\s*\]\s*$',
    caseSensitive: false,
  );
  static final RegExp _lrcMetaTag = RegExp(
    r'^\s*\[(ar|ti|al|au|by|length|re|ve|id|tool):.*\]\s*$',
    caseSensitive: false,
  );
  static final RegExp _inlineWordTimeTag = RegExp(
    r'<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>',
  );
  static final RegExp _noisyTitleParens = RegExp(
    r'\s*[\(\[](?:official\s*(?:music\s*)?(?:video|audio|lyric\s*video|visualizer)|lyrics?|audio|hd|4k|remastered[^\)\]]*)[\)\]]',
    caseSensitive: false,
  );

  final NeodymDatabase database;
  final LibraryService? libraryService;
  final http.Client _http;

  final Map<String, ParsedLyrics> _hotCache = {};

  /// Builds a deterministic cache key shared across offline & online plays.
  static String buildCacheKey(NeodymTrack track) {
    final normTitle = _normalizeKeyPart(track.title);
    final normArtist = _normalizeKeyPart(track.artist);
    final secs = track.duration.inSeconds;
    if (normTitle.isNotEmpty && normArtist.isNotEmpty) {
      return 'meta:$normArtist|$normTitle|$secs';
    }
    if (track.sourceId != null && track.sourceId!.isNotEmpty) {
      return 'online:${track.sourceId}';
    }
    return 'track:${track.id}';
  }

  static String _normalizeKeyPart(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Parses LRC (`[mm:ss.xx]`) or plain static lyrics into [ParsedLyrics].
  static ParsedLyrics parseLyrics({
    String? syncedRaw,
    String? plainRaw,
    LyricsSource source = LyricsSource.lrclib,
  }) {
    final candidateSynced = syncedRaw?.trim() ?? '';
    if (candidateSynced.isNotEmpty) {
      final parsedFromSynced = parseLrcText(candidateSynced, source: source);
      if (parsedFromSynced.isSynced) {
        return parsedFromSynced;
      }
    }

    final fallbackRaw = (plainRaw?.trim().isNotEmpty == true)
        ? plainRaw!.trim()
        : candidateSynced;
    if (fallbackRaw.isEmpty) {
      return ParsedLyrics.empty;
    }

    // Even `plainRaw` from embedded tags or `.lrc` files might contain LRC tags!
    final maybeLrc = parseLrcText(fallbackRaw, source: source);
    if (maybeLrc.isSynced) {
      return maybeLrc;
    }

    final plainLines = fallbackRaw
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !_lrcMetaTag.hasMatch(line))
        .toList(growable: false);

    if (plainLines.isEmpty) {
      return ParsedLyrics.empty;
    }

    return ParsedLyrics(
      syncedLines: const [],
      plainLines: plainLines,
      rawText: fallbackRaw,
      source: source,
    );
  }

  /// Parses raw LRC text (`[mm:ss.xx]Lyric text`) into sorted [LyricsLine]s.
  static ParsedLyrics parseLrcText(
    String rawText, {
    LyricsSource source = LyricsSource.localLrc,
  }) {
    final lines = rawText.split(RegExp(r'\r?\n'));
    var offsetMs = 0;
    final synced = <LyricsLine>[];

    for (final rawLine in lines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      final offsetMatch = _lrcOffsetTag.firstMatch(trimmed);
      if (offsetMatch != null) {
        offsetMs = int.tryParse(offsetMatch.group(1) ?? '0') ?? 0;
        continue;
      }

      if (_lrcMetaTag.hasMatch(trimmed)) {
        continue;
      }

      final matches = _lrcTimeTag.allMatches(trimmed).toList();
      if (matches.isEmpty) continue;

      final lyricBody = trimmed
          .replaceAll(_lrcTimeTag, '')
          .replaceAll(_inlineWordTimeTag, '')
          .trim();

      // Skip empty instrumental spacer lines unless represented meaningfully,
      // or render subtle musical note for instrumental breaks so timing stays tight.
      final displayLine = lyricBody.isEmpty ? '♪' : lyricBody;

      for (final match in matches) {
        final mins = int.tryParse(match.group(1) ?? '0') ?? 0;
        final secs = int.tryParse(match.group(2) ?? '0') ?? 0;
        final fracStr = match.group(3);
        var millis = 0;
        if (fracStr != null && fracStr.isNotEmpty) {
          if (fracStr.length == 1) {
            millis = (int.tryParse(fracStr) ?? 0) * 100;
          } else if (fracStr.length == 2) {
            millis = (int.tryParse(fracStr) ?? 0) * 10;
          } else {
            millis = int.tryParse(fracStr.substring(0, 3)) ?? 0;
          }
        }

        final totalMs = ((mins * 60 + secs) * 1000 + millis - offsetMs).clamp(
          0,
          86400000,
        );
        synced.add(
          LyricsLine(
            timestamp: Duration(milliseconds: totalMs),
            text: displayLine,
          ),
        );
      }
    }

    if (synced.isEmpty) {
      final plainLines = lines
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty && !_lrcMetaTag.hasMatch(l))
          .toList(growable: false);
      return ParsedLyrics(
        syncedLines: const [],
        plainLines: plainLines,
        rawText: rawText,
        source: source,
      );
    }

    synced.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    // Collapse consecutive duplicate `♪` instrumental markers.
    final deduped = <LyricsLine>[];
    for (final item in synced) {
      if (item.text == '♪' &&
          deduped.isNotEmpty &&
          deduped.last.text == '♪') {
        continue;
      }
      deduped.add(item);
    }

    return ParsedLyrics(
      syncedLines: List.unmodifiable(deduped),
      plainLines: const [],
      rawText: rawText,
      source: source,
    );
  }

  /// Resolves synced or static lyrics for [track] using local `.lrc` sidecars,
  /// SQLite cache, embedded tags, and public LRCLIB REST API.
  Future<ParsedLyrics> getLyricsForTrack(
    NeodymTrack track, {
    bool forceRefresh = false,
  }) async {
    final cacheKey = buildCacheKey(track);

    if (!forceRefresh) {
      final hot = _hotCache[cacheKey];
      if (hot != null && !hot.isEmpty) {
        return hot;
      }
    }

    // 1. Check local `.lrc` sidecar file in the same folder as the audio file.
    if (!kIsWeb && track.filePath.isNotEmpty) {
      final localLrc = await _readLocalSidecarLrc(track.filePath);
      if (localLrc != null && localLrc.trim().isNotEmpty) {
        final parsed = parseLyrics(
          syncedRaw: localLrc,
          source: LyricsSource.localLrc,
        );
        if (!parsed.isEmpty) {
          _hotCache[cacheKey] = parsed;
          await _persistToCache(
            cacheKey: cacheKey,
            syncedLyrics: parsed.isSynced ? localLrc : null,
            plainLyrics: parsed.isSynced ? null : localLrc,
            source: 'local_lrc',
          );
          return parsed;
        }
      }
    }

    // 2. Check SQLite offline cache (`lyrics_cache`).
    if (!forceRefresh) {
      final cached = await database.getCachedLyrics(cacheKey);
      if (cached != null) {
        final parsed = parseLyrics(
          syncedRaw: cached.syncedLyrics,
          plainRaw: cached.plainLyrics,
          source: LyricsSource.cached,
        );
        if (!parsed.isEmpty) {
          _hotCache[cacheKey] = parsed;
          return parsed;
        }
      }
    }

    // 3. Check embedded lyrics in local audio file (`audio_metadata_reader`).
    ParsedLyrics? embeddedPlainFallback;
    if (!track.isOnline &&
        track.filePath.isNotEmpty &&
        libraryService != null) {
      final embeddedText = await libraryService!.readEmbeddedLyrics(
        track.filePath,
      );
      if (embeddedText != null && embeddedText.trim().isNotEmpty) {
        final parsedEmbedded = parseLyrics(
          syncedRaw: embeddedText,
          source: LyricsSource.embedded,
        );
        if (parsedEmbedded.isSynced) {
          _hotCache[cacheKey] = parsedEmbedded;
          await _persistToCache(
            cacheKey: cacheKey,
            syncedLyrics: embeddedText,
            plainLyrics: null,
            source: 'embedded',
          );
          return parsedEmbedded;
        } else if (!parsedEmbedded.isEmpty) {
          embeddedPlainFallback = parsedEmbedded;
        }
      }
    }

    // 4. Fetch online from LRCLIB (`/api/get` -> fallback `/api/search`).
    final remote = await _fetchFromLrclib(track);
    if (remote != null && !remote.isEmpty) {
      _hotCache[cacheKey] = remote;
      return remote;
    }

    if (embeddedPlainFallback != null) {
      _hotCache[cacheKey] = embeddedPlainFallback;
      await _persistToCache(
        cacheKey: cacheKey,
        syncedLyrics: null,
        plainLyrics: embeddedPlainFallback.rawText,
        source: 'embedded',
      );
      return embeddedPlainFallback;
    }

    return ParsedLyrics.empty;
  }

  Future<String?> _readLocalSidecarLrc(String audioFilePath) async {
    try {
      final audioFile = File(audioFilePath);
      final dir = audioFile.parent;
      if (!dir.existsSync()) return null;

      final baseWithoutExt = p.basenameWithoutExtension(audioFilePath);
      final directLrc = File(p.join(dir.path, '$baseWithoutExt.lrc'));
      if (directLrc.existsSync()) {
        return await _readTextFileSafely(directLrc);
      }

      final upperLrc = File(p.join(dir.path, '$baseWithoutExt.LRC'));
      if (upperLrc.existsSync()) {
        return await _readTextFileSafely(upperLrc);
      }

      final targetLower = '$baseWithoutExt.lrc'.toLowerCase();
      for (final entity in dir.listSync(followLinks: false)) {
        if (entity is File &&
            p.basename(entity.path).toLowerCase() == targetLower) {
          return await _readTextFileSafely(entity);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _readTextFileSafely(File file) async {
    try {
      final bytes = await file.readAsBytes();
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  Future<ParsedLyrics?> _fetchFromLrclib(NeodymTrack track) async {
    final cacheKey = buildCacheKey(track);
    final rawTitle = track.title.trim();
    final rawArtist = _cleanArtist(track.artist);
    if (rawTitle.isEmpty) return null;

    final durationSecs = track.duration.inSeconds;

    // 4a. Exact match via `/api/get`
    final exactPayload = await _queryLrclibGet(
      trackName: rawTitle,
      artistName: rawArtist,
      albumName: _isGenericAlbum(track.album) ? null : track.album.trim(),
      durationSeconds: durationSecs > 0 ? durationSecs : null,
    );
    if (exactPayload != null) {
      final parsed = await _parseAndStoreLrclibPayload(cacheKey, exactPayload);
      if (parsed != null && !parsed.isEmpty) return parsed;
    }

    // Retry `/api/get` with cleaned title if YouTube suffix was present
    final cleanedTitle = _cleanTitle(rawTitle);
    if (cleanedTitle.isNotEmpty && cleanedTitle != rawTitle) {
      final cleanedExact = await _queryLrclibGet(
        trackName: cleanedTitle,
        artistName: rawArtist,
        durationSeconds: durationSecs > 0 ? durationSecs : null,
      );
      if (cleanedExact != null) {
        final parsed = await _parseAndStoreLrclibPayload(
          cacheKey,
          cleanedExact,
        );
        if (parsed != null && !parsed.isEmpty) return parsed;
      }
    }

    // 4b. Fallback `/api/search` (including cleaned candidates for noisy MP3 filenames)
    final searchHit = await _queryLrclibSearch(
      rawTitle: rawTitle,
      trackName: cleanedTitle.isNotEmpty ? cleanedTitle : rawTitle,
      artistName: rawArtist,
      targetDurationSeconds: durationSecs > 0 ? durationSecs : null,
    );
    if (searchHit != null) {
      final parsed = await _parseAndStoreLrclibPayload(cacheKey, searchHit);
      if (parsed != null && !parsed.isEmpty) return parsed;
    }

    return null;
  }

  Future<Map<String, dynamic>?> _queryLrclibGet({
    required String trackName,
    required String artistName,
    String? albumName,
    int? durationSeconds,
  }) async {
    try {
      final params = <String, String>{
        'track_name': trackName,
        if (artistName.isNotEmpty) 'artist_name': artistName,
        if (albumName != null && albumName.isNotEmpty) 'album_name': albumName,
        if (durationSeconds != null && durationSeconds > 0)
          'duration': durationSeconds.toString(),
      };
      final uri = Uri.parse('$_lrclibBase/api/get').replace(
        queryParameters: params,
      );
      final response = await _http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 7));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> _queryLrclibSearch({
    required String rawTitle,
    required String trackName,
    required String artistName,
    int? targetDurationSeconds,
  }) async {
    try {
      final params = <String, String>{
        'track_name': trackName,
        if (artistName.isNotEmpty) 'artist_name': artistName,
      };
      var results = await _executeSearchParams(params);

      if (results.isEmpty) {
        final q = [artistName, trackName]
            .where((s) => s.trim().isNotEmpty)
            .join(' ');
        if (q.isNotEmpty) {
          results = await _executeSearchParams({'q': q});
        }
      }

      // Progressive fallback queries for noisy YouTube/local MP3 filenames
      // (e.g. "1 ATAU 2 - Difarina Indra Adella ft Fendik Adella - OM ADELLA")
      if (results.isEmpty) {
        for (final candidate in cleanSearchCandidates(rawTitle, artistName)) {
          results = await _executeSearchParams({'q': candidate});
          if (results.isNotEmpty) break;
        }
      }

      if (results.isEmpty) return null;

      Map<String, dynamic>? bestSynced;
      var bestSyncedDiff = 999999;
      Map<String, dynamic>? bestPlain;

      for (final item in results) {
        final synced = (item['syncedLyrics'] as String?)?.trim() ?? '';
        final plain = (item['plainLyrics'] as String?)?.trim() ?? '';
        if (synced.isEmpty && plain.isEmpty) continue;

        final itemDurNum = item['duration'];
        final itemSecs = itemDurNum is num ? itemDurNum.round() : null;
        final diff = (targetDurationSeconds != null && itemSecs != null)
            ? (itemSecs - targetDurationSeconds).abs()
            : 0;

        if (synced.isNotEmpty) {
          if (bestSynced == null || diff < bestSyncedDiff) {
            bestSynced = item;
            bestSyncedDiff = diff;
          }
        } else {
          bestPlain ??= item;
        }
      }

      return bestSynced ?? bestPlain;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _executeSearchParams(
    Map<String, String> params,
  ) async {
    try {
      final uri = Uri.parse('$_lrclibBase/api/search').replace(
        queryParameters: params,
      );
      final response = await _http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is List) {
          return decoded.whereType<Map<String, dynamic>>().toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  Future<ParsedLyrics?> _parseAndStoreLrclibPayload(
    String cacheKey,
    Map<String, dynamic> payload,
  ) async {
    final synced = (payload['syncedLyrics'] as String?)?.trim();
    final plain = (payload['plainLyrics'] as String?)?.trim();
    if ((synced == null || synced.isEmpty) &&
        (plain == null || plain.isEmpty)) {
      return null;
    }

    final parsed = parseLyrics(
      syncedRaw: synced,
      plainRaw: plain,
      source: LyricsSource.lrclib,
    );
    if (parsed.isEmpty) return null;

    await _persistToCache(
      cacheKey: cacheKey,
      syncedLyrics: synced,
      plainLyrics: plain,
      source: 'lrclib',
    );
    return parsed;
  }

  Future<void> _persistToCache({
    required String cacheKey,
    String? syncedLyrics,
    String? plainLyrics,
    required String source,
  }) async {
    await database.saveCachedLyrics(
      CachedLyricsRecord(
        cacheKey: cacheKey,
        syncedLyrics: syncedLyrics,
        plainLyrics: plainLyrics,
        source: source,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  static final RegExp _fileExtensionRegex = RegExp(
    r'\.(?:mp3|flac|m4a|wav|ogg|aac|opus|alac)$',
    caseSensitive: false,
  );
  static final RegExp _featClauseRegex = RegExp(
    r'\s+(?:ft\.?|feat\.?|featuring)\s+.*$',
    caseSensitive: false,
  );
  static final RegExp _orchestraOrNoiseSegment = RegExp(
    r'^(?:om\s+\w+|new\s+pallapa|official.*|live.*|koplo.*|musik.*|music.*|lyrics?.*|audio.*|video.*)$',
    caseSensitive: false,
  );

  /// Extracts progressive cleaned search queries for LRCLIB fallback, handling
  /// real-world downloaded MP3 filenames like `"1 ATAU 2 - Difarina Indra Adella ft Fendik Adella - OM ADELLA.mp3"`.
  static List<String> cleanSearchCandidates(String rawTitle, String rawArtist) {
    final base = rawTitle
        .replaceAll(_fileExtensionRegex, '')
        .replaceAll(_noisyTitleParens, '')
        .replaceAll(RegExp(r'\s*[\(\[][^\)\]]*(?:live|koplo|cover|official|video|audio|lyric|hd|4k|om\s+)[^\)\]]*[\)\]]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final segments = base
        .split(RegExp(r'\s*[-|–—]\s*'))
        .map((s) => s.replaceAll(_featClauseRegex, '').trim())
        .where((s) => s.isNotEmpty && !_orchestraOrNoiseSegment.hasMatch(s))
        .toList();

    final seen = <String>{};
    final out = <String>[];
    void addCandidate(String s) {
      final norm = s.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (norm.length >= 2 && seen.add(norm.toLowerCase())) {
        out.add(norm);
      }
    }

    if (segments.length >= 2) {
      addCandidate('${segments[0]} ${segments[1]}');
      addCandidate(segments[0]);
      if (rawArtist.isNotEmpty) {
        addCandidate('${segments[0]} $rawArtist');
      }
    } else if (segments.isNotEmpty) {
      if (rawArtist.isNotEmpty) {
        addCandidate('${segments[0]} $rawArtist');
      }
      addCandidate(segments[0]);
    } else if (base.isNotEmpty) {
      addCandidate(base.replaceAll(_featClauseRegex, ''));
    }

    return out;
  }

  static String _cleanTitle(String title) {
    var cleaned = title
        .replaceAll(_fileExtensionRegex, '')
        .replaceAll(_noisyTitleParens, '');
    final dashIdx = cleaned.indexOf(' - ');
    if (dashIdx > 2 && cleaned.toLowerCase().contains('remaster')) {
      cleaned = cleaned.substring(0, dashIdx);
    }
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _cleanArtist(String artist) {
    final lower = artist.toLowerCase();
    if (lower == 'unknown artist' || lower == '<unknown>') return '';
    return artist
        .replaceAll(RegExp(r'\s*-\s*topic$', caseSensitive: false), '')
        .trim();
  }

  static bool _isGenericAlbum(String album) {
    final lower = album.trim().toLowerCase();
    return lower.isEmpty ||
        lower == 'unknown album' ||
        lower == '<unknown>' ||
        lower == 'youtube music' ||
        lower == 'spotify';
  }

  void dispose() {
    _http.close();
  }
}
