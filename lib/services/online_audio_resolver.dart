import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Standard browser HTTP headers sent with every online audio request so CDN
/// servers never block ExoPlayer / AVPlayer / LockCachingAudioSource or drop
/// connections mid-track.
const Map<String, String> kStandardBrowserAudioHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36',
  'Accept': '*/*',
  'Accept-Encoding': 'identity',
  'Accept-Language': 'en-US,en;q=0.9',
};

/// Resolved direct, 100% ad-free audio stream ready for ExoPlayer / AVPlayer.
class ResolvedAudioStream {
  const ResolvedAudioStream({
    required this.uri,
    required this.bitrateKbps,
    required this.codec,
    required this.totalBytes,
    this.contentType = 'audio/mp4',
    this.streamInfo,
    this.headers = kStandardBrowserAudioHeaders,
    this.requiresChunkedRange = false,
    this.isPreviewFallback = false,
  });

  final Uri uri;
  final int bitrateKbps;
  final String codec;
  final int totalBytes;
  final String contentType;
  final AudioOnlyStreamInfo? streamInfo;
  final Map<String, String> headers;

  /// When `true` and [totalBytes] > 0, `NeodymAudioHandler` feeds ExoPlayer
  /// through [NeodymChunkedRangeAudioSource] using bounded 512 KB
  /// `Range: bytes=start-end` requests.
  final bool requiresChunkedRange;

  /// `true` when full-length stream resolution failed/timed out and playback
  /// fell back to a direct Deezer / Apple Music preview stream.
  final bool isPreviewFallback;
}

class _CachedStreamEntry {
  const _CachedStreamEntry({
    required this.stream,
    required this.expiresAtMs,
  });

  final ResolvedAudioStream stream;
  final int expiresAtMs;

  bool get isValid => DateTime.now().millisecondsSinceEpoch < expiresAtMs;
}

/// Isolate-safe request payload (primitives only, zero closures or sockets).
class _IsolateResolveRequest {
  const _IsolateResolveRequest({
    required this.title,
    required this.artist,
    required this.rawSourceId,
    required this.sourceProvider,
    required this.previewUrl,
    required this.durationSeconds,
    required this.qualityKey,
    required this.forOfflineDownload,
    this.cachedVideoId,
  });

  final String title;
  final String artist;
  final String rawSourceId;
  final String sourceProvider;
  final String? previewUrl;
  final int durationSeconds;
  final String qualityKey;
  final bool forOfflineDownload;
  final String? cachedVideoId;
}

/// Isolate-safe resolved payload returned across isolate boundary.
class _IsolateResolveResult {
  const _IsolateResolveResult({
    required this.url,
    required this.bitrateKbps,
    required this.codec,
    required this.contentType,
    required this.totalBytes,
    required this.requiresChunkedRange,
    required this.isPreviewFallback,
    this.matchedVideoId,
  });

  final String url;
  final int bitrateKbps;
  final String codec;
  final String contentType;
  final int totalBytes;
  final bool requiresChunkedRange;
  final bool isPreviewFallback;
  final String? matchedVideoId;
}

/// High-performance, Isolate-backed unified online audio URL resolver shared
/// across all 5 platforms (YT Music, Spotify, Apple Music, Deezer, SoundCloud).
///
/// Design goals:
/// 1. **Zero Main UI Thread blocking**: All YouTube search matching,
///    `youtube_explode_dart` manifest extraction, stream probing, Piped /
///    Invidious fallback, and preview lookup execute inside `Isolate.run()`.
/// 2. **Bypass 1-Minute GoogleVideo Cutoff & LockCaching Compatibility**:
///    Uses non-throttled mobile clients (`ios`, `androidSdkless`, `android`)
///    and probes candidate `audioOnly` streams for both HTTP `200` full GET
///    (required by `LockCachingAudioSource`) and `Range` support past 1.25 MB,
///    falling back cleanly to verified progressive MP4 AAC (`tag=18`) and
///    parallel Piped/Invidious public APIs if `youtube_explode_dart` fails or
///    exceeds 6 seconds.
/// 3. **Preview Guard**: 30–60s Deezer/iTunes preview URLs are NEVER used as
///    primary streams and NEVER returned when `forOfflineDownload: true`.
class UnifiedAudioResolver {
  UnifiedAudioResolver({
    this.timeout = const Duration(seconds: 9),
  });

  final Duration timeout;

  static const int _kStreamCacheTtlMs = 20 * 60 * 1000; // 20 minutes
  static const List<String> _kPipedInstances = [
    'https://pipedapi.kavin.rocks',
    'https://api.piped.private.coffee',
    'https://pipedapi.adminforge.de',
  ];
  static const List<String> _kInvidiousInstances = [
    'https://inv.nadeko.net',
    'https://yewtu.be',
  ];

  final Map<String, _CachedStreamEntry> _cache = {};
  final Map<String, Future<ResolvedAudioStream?>> _inFlight = {};
  final Map<int, String> _matchedVideoIds = {};

  /// Returns `true` if [id] is a standard 11-character YouTube video ID.
  static bool isYouTubeVideoId(String? id) {
    if (id == null || id.length != 11) return false;
    if (id.startsWith('dz_') ||
        id.startsWith('am_') ||
        id.startsWith('sp_') ||
        id.startsWith('sc_')) {
      return false;
    }
    return RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id);
  }

  /// Builds a direct preview [ResolvedAudioStream] immediately if [track]
  /// already carries a valid Deezer/Apple Music preview URL.
  static ResolvedAudioStream? buildImmediatePreviewFallback(NeodymTrack track) {
    final direct = track.previewUrl?.trim();
    if (direct == null ||
        direct.isEmpty ||
        direct.contains('api-v2.soundcloud.com')) {
      return null;
    }
    final parsed = Uri.tryParse(direct);
    if (parsed == null || !parsed.hasScheme) return null;
    final isM4a = direct.toLowerCase().contains('.m4a');
    return ResolvedAudioStream(
      uri: parsed,
      bitrateKbps: isM4a ? 256 : 128,
      codec: isM4a ? 'AAC' : 'MP3',
      contentType: isM4a ? 'audio/mp4' : 'audio/mpeg',
      totalBytes: 0,
      headers: kStandardBrowserAudioHeaders,
      requiresChunkedRange: false,
      isPreviewFallback: true,
    );
  }

  /// Invalidates cached stream URLs for [track] so mid-track recovery always
  /// requests a fresh signed stream URL.
  void invalidateTrackCache(NeodymTrack track) {
    final rawSourceId = track.sourceId?.trim() ?? '';
    final idPrefix = '${rawSourceId.isNotEmpty ? rawSourceId : track.id}|';
    _cache.removeWhere((key, _) => key.startsWith(idPrefix));
    final matchedId = _matchedVideoIds[track.id];
    if (matchedId != null && matchedId.isNotEmpty) {
      _cache.removeWhere((key, _) => key.startsWith('$matchedId|'));
    }
  }

  /// Resolves an ExoPlayer/AVPlayer/LockCaching-ready audio stream for [track]
  /// completely off the Main UI Thread via [Isolate.run].
  ///
  /// When [forOfflineDownload] is `true`, 30–60s preview streams are strictly
  /// rejected so offline downloads always save full-length tracks.
  Future<ResolvedAudioStream?> resolveTrack(
    NeodymTrack track, {
    AudioQualityLevel quality = AudioQualityLevel.auto,
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) async {
    final rawSourceId = track.sourceId?.trim() ?? '';
    final baseKey =
        '${rawSourceId.isNotEmpty ? rawSourceId : track.id}|${quality.key}';
    final flightKey = '$baseKey|dl:$forOfflineDownload';

    if (!forceRefresh) {
      final cached = _cache[baseKey];
      if (cached != null &&
          cached.isValid &&
          (!forOfflineDownload || !cached.stream.isPreviewFallback)) {
        return cached.stream;
      }
      final inflight = _inFlight[flightKey];
      if (inflight != null) {
        return inflight;
      }
    }

    final req = _IsolateResolveRequest(
      title: track.title,
      artist: track.artist,
      rawSourceId: rawSourceId,
      sourceProvider: track.sourceProvider,
      previewUrl: forOfflineDownload ? null : track.previewUrl,
      durationSeconds: track.duration.inSeconds,
      qualityKey: quality.key,
      forOfflineDownload: forOfflineDownload,
      cachedVideoId: _matchedVideoIds[track.id],
    );

    final task = _runInIsolateWithTimeout(
      req,
      track,
      baseKey,
      forOfflineDownload: forOfflineDownload,
    );
    _inFlight[flightKey] = task;
    try {
      return await task;
    } finally {
      _inFlight.remove(flightKey);
    }
  }

  /// Resolves a specific 11-character YouTube [videoId] in a background isolate.
  Future<ResolvedAudioStream?> resolveVideoId(
    String videoId, {
    AudioQualityLevel quality = AudioQualityLevel.auto,
    bool forceRefresh = false,
    bool forOfflineDownload = false,
  }) async {
    final cleaned = videoId.trim();
    if (cleaned.isEmpty) return null;
    final stub = NeodymTrack.online(
      sourceId: cleaned,
      title: cleaned,
      artist: '',
      duration: Duration.zero,
    );
    return resolveTrack(
      stub,
      quality: quality,
      forceRefresh: forceRefresh,
      forOfflineDownload: forOfflineDownload,
    );
  }

  Future<ResolvedAudioStream?> _runInIsolateWithTimeout(
    _IsolateResolveRequest req,
    NeodymTrack track,
    String baseCacheKey, {
    required bool forOfflineDownload,
  }) async {
    try {
      final result = kIsWeb
          ? await _resolveAudioInBackgroundIsolate(req).timeout(timeout)
          : await Isolate.run(
              () => _resolveAudioInBackgroundIsolate(req),
            ).timeout(timeout);

      if (result != null) {
        if (forOfflineDownload && result.isPreviewFallback) {
          return null;
        }
        final uri = Uri.tryParse(result.url);
        if (uri != null && uri.hasScheme) {
          if (result.matchedVideoId != null &&
              result.matchedVideoId!.isNotEmpty) {
            _matchedVideoIds[track.id] = result.matchedVideoId!;
          }
          final stream = ResolvedAudioStream(
            uri: uri,
            bitrateKbps: result.bitrateKbps,
            codec: result.codec,
            contentType: result.contentType,
            totalBytes: result.totalBytes,
            headers: kStandardBrowserAudioHeaders,
            requiresChunkedRange: result.requiresChunkedRange,
            isPreviewFallback: result.isPreviewFallback,
          );
          // Never cache 30s preview fallbacks so future playback retries full streams.
          if (!result.isPreviewFallback) {
            _cache[baseCacheKey] = _CachedStreamEntry(
              stream: stream,
              expiresAtMs:
                  DateTime.now().millisecondsSinceEpoch + _kStreamCacheTtlMs,
            );
          }
          return stream;
        }
      }
    } on TimeoutException {
      if (!forOfflineDownload) {
        return buildImmediatePreviewFallback(track);
      }
      return null;
    } catch (_) {
      if (!forOfflineDownload) {
        return buildImmediatePreviewFallback(track);
      }
      return null;
    }

    if (!forOfflineDownload) {
      return buildImmediatePreviewFallback(track);
    }
    return null;
  }

  void clearCache() {
    _cache.clear();
  }
}

/// Backward-compatible alias for [UnifiedAudioResolver].
typedef OnlineAudioResolver = UnifiedAudioResolver;

// =============================================================================
// TOP-LEVEL BACKGROUND ISOLATE EXECUTION (ZERO MAIN THREAD WORK)
// =============================================================================

Future<_IsolateResolveResult?> _resolveAudioInBackgroundIsolate(
  _IsolateResolveRequest req,
) async {
  final yt = YoutubeExplode();
  final httpClient = http.Client();

  try {
    // 1. Obtain 11-char YouTube video ID (direct or fast Innertube match)
    var videoId = UnifiedAudioResolver.isYouTubeVideoId(req.rawSourceId)
        ? req.rawSourceId
        : req.cachedVideoId;

    if (videoId == null || videoId.isEmpty) {
      videoId = await _matchTrackToYouTubeIdIsolate(
        httpClient,
        title: req.title,
        artist: req.artist,
        targetDurationSeconds: req.durationSeconds,
      );
    }

    // 2. Tier 1: youtube_explode_dart non-throttled mobile clients (6s strict budget)
    if (videoId != null && videoId.isNotEmpty) {
      final ytStream = await _extractViaYoutubeExplodeIsolate(
        yt,
        httpClient,
        videoId: videoId,
        qualityKey: req.qualityKey,
      );
      if (ytStream != null) {
        return ytStream;
      }

      // 3. Tier 2: Parallel Public Piped & Invidious API fallback (3s budget)
      final fallbackStream = await _extractViaPipedOrInvidiousParallelIsolate(
        httpClient,
        videoId: videoId,
        qualityKey: req.qualityKey,
      );
      if (fallbackStream != null) {
        return fallbackStream;
      }
    }

    // 4. Tier 3: Last-resort emergency preview fallback (NEVER for offline downloads)
    if (req.forOfflineDownload) {
      return null;
    }
    return await _extractPreviewFallbackIsolate(
      httpClient,
      title: req.title,
      artist: req.artist,
      directPreviewUrl: req.previewUrl,
    );
  } catch (_) {
    if (req.forOfflineDownload) return null;
    return _directPreviewResult(req.previewUrl);
  } finally {
    try {
      yt.close();
    } catch (_) {}
    try {
      httpClient.close();
    } catch (_) {}
  }
}

Future<_IsolateResolveResult?> _extractViaYoutubeExplodeIsolate(
  YoutubeExplode yt,
  http.Client httpClient, {
  required String videoId,
  required String qualityKey,
}) async {
  // Never use default web client. Try non-throttled mobile clients within a
  // strict 6-second total budget, verifying BOTH HTTP 200 full GET (required
  // by LockCachingAudioSource) and Range support past 1.25 MB (bypassing
  // YouTube's 1 MB / ~1-minute PO-token 403 cutoff wall).
  final budget = Stopwatch()..start();
  const maxBudgetMs = 6000;
  final clients = <YoutubeApiClient>[
    YoutubeApiClient.ios,
    YoutubeApiClient.androidSdkless,
    YoutubeApiClient.android,
  ];

  _IsolateResolveResult? verifiedMuxedFallback;

  for (final client in clients) {
    final remainingMs = maxBudgetMs - budget.elapsedMilliseconds;
    if (remainingMs < 700) break;

    try {
      final perClientMs = remainingMs.clamp(700, 3200);
      final manifest = await yt.videos.streamsClient
          .getManifest(
            videoId,
            ytClients: [client],
            requireWatchPage: false,
          )
          .timeout(Duration(milliseconds: perClientMs));

      // 1. Prefer verified full-track audioOnly (mp4/m4a or webm/opus)
      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isNotEmpty) {
        audioStreams.sort(
          (a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond),
        );
        final mp4Streams = audioStreams
            .where((s) => s.container.name.toLowerCase() == 'mp4')
            .toList();
        final webmStreams = audioStreams
            .where((s) => s.container.name.toLowerCase() == 'webm')
            .toList();

        final AudioOnlyStreamInfo chosen = switch (qualityKey) {
          'low' => audioStreams.first,
          'normal' =>
            mp4Streams.isNotEmpty
                ? mp4Streams[(mp4Streams.length / 2).floor().clamp(
                    0,
                    mp4Streams.length - 1,
                  )]
                : audioStreams[(audioStreams.length / 2).floor().clamp(
                    0,
                    audioStreams.length - 1,
                  )],
          'highestOpus' =>
            webmStreams.isNotEmpty
                ? webmStreams.last
                : (mp4Streams.isNotEmpty ? mp4Streams.last : audioStreams.last),
          'high' => mp4Streams.isNotEmpty ? mp4Streams.last : audioStreams.last,
          _ =>
            mp4Streams.isNotEmpty
                ? mp4Streams[(mp4Streams.length / 2).floor().clamp(
                    0,
                    mp4Streams.length - 1,
                  )]
                : audioStreams[(audioStreams.length / 2).floor().clamp(
                    0,
                    audioStreams.length - 1,
                  )],
        };

        final totalBytes = chosen.size.totalBytes;
        final isMp4 = chosen.container.name.toLowerCase() == 'mp4';
        if (totalBytes > 0 &&
            await _probeLockCachingCompatibleStream(
              httpClient,
              chosen.url,
              totalBytes,
            )) {
          return _IsolateResolveResult(
            url: chosen.url.toString(),
            bitrateKbps: chosen.bitrate.kiloBitsPerSecond.round().clamp(32, 512),
            codec: isMp4 ? 'AAC' : 'OPUS',
            contentType: isMp4 ? 'audio/mp4' : 'audio/webm',
            totalBytes: totalBytes,
            requiresChunkedRange: false,
            isPreviewFallback: false,
            matchedVideoId: videoId,
          );
        }
      }

      // 2. Capture verified progressive muxed MP4 (tag 18, AAC) from the same
      //    manifest — passes HTTP 200 full GET + 206 Range all the way to EOF!
      if (verifiedMuxedFallback == null) {
        final muxedMp4 = manifest.muxed
            .where((s) => s.container.name.toLowerCase() == 'mp4')
            .toList();
        if (muxedMp4.isNotEmpty) {
          muxedMp4.sort(
            (a, b) =>
                a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond),
          );
          final chosen = muxedMp4.first;
          final totalBytes = chosen.size.totalBytes;
          if (await _probeFullGetStatus200(httpClient, chosen.url)) {
            verifiedMuxedFallback = _IsolateResolveResult(
              url: chosen.url.toString(),
              bitrateKbps: 128,
              codec: 'AAC',
              contentType: 'video/mp4',
              totalBytes: totalBytes,
              requiresChunkedRange: false,
              isPreviewFallback: false,
              matchedVideoId: videoId,
            );
            // Once we have a verified 200 OK full-EOF muxed stream from
            // androidSdkless, return immediately without stalling on android.
            if (client == YoutubeApiClient.androidSdkless) {
              return verifiedMuxedFallback;
            }
          }
        }
      }
    } catch (_) {
      // Try next non-throttled client
    }
  }

  return verifiedMuxedFallback;
}

/// Verifies with a header-only aborted GET that [url] returns HTTP `200 OK`
/// when requested with standard headers (`User-Agent` + `Accept-Encoding: identity`),
/// which `LockCachingAudioSource._fetch()` strictly requires.
Future<bool> _probeFullGetStatus200(http.Client httpClient, Uri url) async {
  try {
    final req = http.Request('GET', url)
      ..headers.addAll(kStandardBrowserAudioHeaders);
    final res = await httpClient
        .send(req)
        .timeout(const Duration(milliseconds: 1800));
    final ok = res.statusCode == 200;
    // Cancel immediately without downloading the body
    final sub = res.stream.listen((_) {}, onError: (_) {});
    await sub.cancel();
    return ok;
  } catch (_) {
    return false;
  }
}

/// Verifies BOTH:
/// 1. Full GET returns HTTP `200 OK` (compatible with `LockCachingAudioSource`), AND
/// 2. An 8 KB byte-range probe past 1.25 MB returns `206` or `200` (proving the
///    stream does NOT hit YouTube's 1.00 MB / ~1-minute PO-token 403 wall).
Future<bool> _probeLockCachingCompatibleStream(
  http.Client httpClient,
  Uri url,
  int totalBytes,
) async {
  // 1. Check Range past 1.25 MB first (fast 9-30ms rejection of 1 MB throttled URLs)
  if (totalBytes <= 0 || totalBytes > 1200 * 1024) {
    try {
      const start = 1280 * 1024;
      final end = totalBytes > 0
          ? (start + 8191).clamp(start, totalBytes - 1)
          : start + 8191;
      final req = http.Request('GET', url)
        ..headers.addAll(kStandardBrowserAudioHeaders)
        ..headers[HttpHeaders.rangeHeader] = 'bytes=$start-$end';
      final res = await httpClient
          .send(req)
          .timeout(const Duration(milliseconds: 1800));
      final sub = res.stream.listen((_) {}, onError: (_) {});
      await sub.cancel();
      if (res.statusCode != 206 && res.statusCode != 200) {
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  // 2. Confirm full GET returns HTTP 200 OK for LockCachingAudioSource
  return _probeFullGetStatus200(httpClient, url);
}

Future<_IsolateResolveResult?> _extractViaPipedOrInvidiousParallelIsolate(
  http.Client httpClient, {
  required String videoId,
  required String qualityKey,
}) async {
  if (!UnifiedAudioResolver.isYouTubeVideoId(videoId)) return null;

  final completer = Completer<_IsolateResolveResult?>();
  final futures = <Future<_IsolateResolveResult?>>[
    for (final base in UnifiedAudioResolver._kPipedInstances)
      _querySinglePiped(httpClient, base, videoId, qualityKey: qualityKey),
    for (final base in UnifiedAudioResolver._kInvidiousInstances)
      _querySingleInvidious(httpClient, base, videoId, qualityKey: qualityKey),
  ];

  var remaining = futures.length;
  for (final f in futures) {
    unawaited(
      f.then((res) {
        if (res != null && !completer.isCompleted) {
          completer.complete(res);
          return;
        }
        remaining--;
        if (remaining <= 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      }).catchError((_) {
        remaining--;
        if (remaining <= 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      }),
    );
  }

  try {
    return await completer.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => null,
    );
  } catch (_) {
    return null;
  }
}

Future<_IsolateResolveResult?> _querySinglePiped(
  http.Client httpClient,
  String base,
  String videoId, {
  required String qualityKey,
}) async {
  try {
    final res = await httpClient
        .get(
          Uri.parse('$base/streams/$videoId'),
          headers: const {
            'Accept': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36',
          },
        )
        .timeout(const Duration(milliseconds: 2600));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) return null;
    final audioStreams = decoded['audioStreams'];
    if (audioStreams is! List || audioStreams.isEmpty) return null;

    final valid = audioStreams
        .whereType<Map<String, dynamic>>()
        .where((item) => ((item['url'] as String?)?.trim().isNotEmpty ?? false))
        .toList();
    if (valid.isEmpty) return null;
    valid.sort(
      (a, b) => (((a['bitrate'] as num?)?.toInt() ?? 128000)).compareTo(
        ((b['bitrate'] as num?)?.toInt() ?? 128000),
      ),
    );

    Map<String, dynamic>? best;
    if (qualityKey == 'low') {
      best = valid.firstWhere(
        (item) => ((item['bitrate'] as num?)?.toInt() ?? 64000) >= 40000,
        orElse: () => valid.first,
      );
    } else if (qualityKey == 'normal' || qualityKey == 'auto') {
      best = valid[(valid.length / 2).floor().clamp(0, valid.length - 1)];
    } else {
      var bestScore = -1;
      for (final item in valid) {
        final br = (item['bitrate'] as num?)?.toInt() ?? 128000;
        final mime = (item['mimeType'] as String?)?.toLowerCase() ?? '';
        final preferOpus = qualityKey == 'highestOpus';
        final score = preferOpus
            ? (mime.contains('opus') || mime.contains('webm') ? br + 60000 : br)
            : (mime.contains('mp4') ? br + 60000 : br);
        if (score > bestScore) {
          bestScore = score;
          best = item;
        }
      }
    }
    if (best == null) return null;

    final url = (best['url'] as String).trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return null;

    final mime = (best['mimeType'] as String?)?.toLowerCase() ?? '';
    final isWebm = mime.contains('webm') || mime.contains('opus');
    final br = ((best['bitrate'] as num?)?.toInt() ?? 128000) ~/ 1000;
    final len = (best['contentLength'] as num?)?.toInt() ?? 0;

    if (uri.host.contains('googlevideo.com')) {
      final ok = await _probeLockCachingCompatibleStream(httpClient, uri, len);
      if (!ok) return null;
    }

    return _IsolateResolveResult(
      url: url,
      bitrateKbps: br > 0 ? br : 128,
      codec: isWebm ? 'OPUS' : 'AAC',
      contentType: isWebm ? 'audio/webm' : 'audio/mp4',
      totalBytes: len,
      requiresChunkedRange: false,
      isPreviewFallback: false,
      matchedVideoId: videoId,
    );
  } catch (_) {
    return null;
  }
}

Future<_IsolateResolveResult?> _querySingleInvidious(
  http.Client httpClient,
  String base,
  String videoId, {
  required String qualityKey,
}) async {
  try {
    final res = await httpClient
        .get(
          Uri.parse(
            '$base/api/v1/videos/$videoId?fields=formatStreams,adaptiveFormats',
          ),
          headers: const {
            'Accept': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36',
          },
        )
        .timeout(const Duration(milliseconds: 2600));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) return null;

    // 1. Prefer verified adaptiveFormats audioOnly (mp4/webm) honoring qualityKey
    final formats = decoded['adaptiveFormats'];
    if (formats is List && formats.isNotEmpty) {
      final audioFormats = formats.whereType<Map<String, dynamic>>().where((
        item,
      ) {
        final type = (item['type'] as String?)?.toLowerCase() ?? '';
        final url = (item['url'] as String?)?.trim() ?? '';
        return type.startsWith('audio/') && url.isNotEmpty;
      }).toList();
      audioFormats.sort(
        (a, b) =>
            (int.tryParse(a['bitrate']?.toString() ?? '') ?? 128000).compareTo(
              int.tryParse(b['bitrate']?.toString() ?? '') ?? 128000,
            ),
      );
      Map<String, dynamic>? best;
      if (audioFormats.isNotEmpty) {
        if (qualityKey == 'low') {
          best = audioFormats.firstWhere(
            (item) =>
                (int.tryParse(item['bitrate']?.toString() ?? '') ?? 64000) >=
                40000,
            orElse: () => audioFormats.first,
          );
        } else if (qualityKey == 'normal' || qualityKey == 'auto') {
          best = audioFormats[(audioFormats.length / 2).floor().clamp(
            0,
            audioFormats.length - 1,
          )];
        } else {
          var bestScore = -1;
          for (final item in audioFormats) {
            final type = (item['type'] as String?)?.toLowerCase() ?? '';
            final br =
                int.tryParse(item['bitrate']?.toString() ?? '') ?? 128000;
            final preferOpus = qualityKey == 'highestOpus';
            final score = preferOpus
                ? (type.contains('webm') || type.contains('opus')
                      ? br + 60000
                      : br)
                : (type.contains('mp4') ? br + 60000 : br);
            if (score > bestScore) {
              bestScore = score;
              best = item;
            }
          }
        }
      }
      if (best != null) {
        final url = (best['url'] as String).trim();
        final uri = Uri.tryParse(url);
        if (uri != null && uri.hasScheme) {
          final type = (best['type'] as String?)?.toLowerCase() ?? '';
          final isWebm = type.contains('webm') || type.contains('opus');
          final br =
              (int.tryParse(best['bitrate']?.toString() ?? '') ?? 128000) ~/
              1000;
          final len = int.tryParse(best['clen']?.toString() ?? '') ?? 0;

          final ok = !uri.host.contains('googlevideo.com') ||
              await _probeLockCachingCompatibleStream(httpClient, uri, len);
          if (ok) {
            return _IsolateResolveResult(
              url: url,
              bitrateKbps: br > 0 ? br : 128,
              codec: isWebm ? 'OPUS' : 'AAC',
              contentType: isWebm ? 'audio/webm' : 'audio/mp4',
              totalBytes: len,
              requiresChunkedRange: false,
              isPreviewFallback: false,
              matchedVideoId: videoId,
            );
          }
        }
      }
    }

    // 2. Fallback to progressive formatStreams (MP4 tag 18 — zero 1 MB cutoff!)
    final formatStreams = decoded['formatStreams'];
    if (formatStreams is List && formatStreams.isNotEmpty) {
      for (final item in formatStreams.whereType<Map<String, dynamic>>()) {
        final type = (item['type'] as String?)?.toLowerCase() ?? '';
        final url = (item['url'] as String?)?.trim() ?? '';
        final uri = Uri.tryParse(url);
        if (type.contains('mp4') &&
            uri != null &&
            uri.hasScheme &&
            await _probeFullGetStatus200(httpClient, uri)) {
          return _IsolateResolveResult(
            url: url,
            bitrateKbps: 128,
            codec: 'AAC',
            contentType: 'video/mp4',
            totalBytes: 0,
            requiresChunkedRange: false,
            isPreviewFallback: false,
            matchedVideoId: videoId,
          );
        }
      }
    }
    return null;
  } catch (_) {
    return null;
  }
}

Future<String?> _matchTrackToYouTubeIdIsolate(
  http.Client httpClient, {
  required String title,
  required String artist,
  required int targetDurationSeconds,
}) async {
  final query = '$title $artist official audio'.trim();
  if (query.isEmpty) return null;

  try {
    final res = await httpClient
        .post(
          Uri.parse(
            'https://music.youtube.com/youtubei/v1/search?prettyPrint=false',
          ),
          headers: const {
            'Content-Type': 'application/json',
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
                'hl': 'en',
                'gl': 'US',
              },
            },
            'query': query,
          }),
        )
        .timeout(const Duration(milliseconds: 2800));

    if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));

    final candidates = <({String id, int durationSec})>[];
    final seen = <String>{};

    void walk(dynamic node) {
      if (candidates.length >= 6) return;
      if (node is Map<String, dynamic>) {
        final item = node['musicResponsiveListItemRenderer'];
        if (item is Map<String, dynamic>) {
          final id = _extractVideoIdFromRenderer(item);
          if (id != null &&
              UnifiedAudioResolver.isYouTubeVideoId(id) &&
              seen.add(id)) {
            candidates.add((id: id, durationSec: _extractDurationSec(item)));
          }
        }
        for (final val in node.values) {
          walk(val);
          if (candidates.length >= 6) return;
        }
      } else if (node is List) {
        for (final entry in node) {
          walk(entry);
          if (candidates.length >= 6) return;
        }
      }
    }

    walk(decoded);
    if (candidates.isEmpty) return null;

    if (targetDurationSeconds > 25) {
      for (final c in candidates) {
        if (c.durationSec > 0 &&
            (c.durationSec - targetDurationSeconds).abs() <= 25) {
          return c.id;
        }
      }
    }
    return candidates.first.id;
  } catch (_) {
    return null;
  }
}

String? _extractVideoIdFromRenderer(Map<String, dynamic> renderer) {
  final overlay = renderer['overlay'];
  if (overlay is Map<String, dynamic>) {
    final play = overlay['musicItemThumbnailOverlayRenderer']?['content']
        ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
        ?['watchEndpoint']?['videoId'];
    if (play is String && play.length == 11) return play;
  }
  final playlistItem = renderer['playlistItemData'];
  if (playlistItem is Map<String, dynamic>) {
    final id = playlistItem['videoId'];
    if (id is String && id.length == 11) return id;
  }
  final flex = renderer['flexColumns'];
  if (flex is List) {
    for (final col in flex.whereType<Map<String, dynamic>>()) {
      final runs = col['musicResponsiveListItemFlexColumnRenderer']?['text']
          ?['runs'];
      if (runs is List) {
        for (final r in runs.whereType<Map<String, dynamic>>()) {
          final id = r['navigationEndpoint']?['watchEndpoint']?['videoId'];
          if (id is String && id.length == 11) return id;
        }
      }
    }
  }
  return null;
}

int _extractDurationSec(Map<String, dynamic> renderer) {
  final flex = renderer['flexColumns'];
  if (flex is! List) return 0;
  final regex = RegExp(r'^(\d{1,2}:)?\d{1,2}:\d{2}$');
  for (final col in flex.whereType<Map<String, dynamic>>()) {
    final runs = col['musicResponsiveListItemFlexColumnRenderer']?['text']
        ?['runs'];
    if (runs is! List) continue;
    for (final r in runs.whereType<Map<String, dynamic>>()) {
      final text = (r['text'] as String?)?.trim() ?? '';
      if (regex.hasMatch(text)) {
        final parts = text.split(':').map(int.tryParse).toList();
        if (parts.any((e) => e == null)) continue;
        if (parts.length == 2) return parts[0]! * 60 + parts[1]!;
        if (parts.length == 3) {
          return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
        }
      }
    }
  }
  return 0;
}

_IsolateResolveResult? _directPreviewResult(String? directPreviewUrl) {
  final trimmed = directPreviewUrl?.trim();
  if (trimmed == null ||
      trimmed.isEmpty ||
      trimmed.contains('api-v2.soundcloud.com')) {
    return null;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return null;
  final isM4a = trimmed.toLowerCase().contains('.m4a');
  return _IsolateResolveResult(
    url: trimmed,
    bitrateKbps: isM4a ? 256 : 128,
    codec: isM4a ? 'AAC' : 'MP3',
    contentType: isM4a ? 'audio/mp4' : 'audio/mpeg',
    totalBytes: 0,
    requiresChunkedRange: false,
    isPreviewFallback: true,
  );
}

Future<_IsolateResolveResult?> _extractPreviewFallbackIsolate(
  http.Client httpClient, {
  required String title,
  required String artist,
  String? directPreviewUrl,
}) async {
  final direct = _directPreviewResult(directPreviewUrl);
  if (direct != null) return direct;

  final query = '$title $artist'.trim();
  if (query.isEmpty) return null;

  // Live Deezer MP3 preview fallback
  try {
    final res = await httpClient
        .get(
          Uri.parse(
            'https://api.deezer.com/search?q=${Uri.encodeQueryComponent(query)}&limit=3',
          ),
          headers: kStandardBrowserAudioHeaders,
        )
        .timeout(const Duration(milliseconds: 2000));
    if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final data = decoded is Map<String, dynamic> ? decoded['data'] : null;
      if (data is List) {
        for (final item in data.whereType<Map<String, dynamic>>()) {
          final found = _directPreviewResult(item['preview'] as String?);
          if (found != null) return found;
        }
      }
    }
  } catch (_) {}

  // Live Apple Music / iTunes M4A preview fallback
  try {
    final res = await httpClient
        .get(
          Uri.parse(
            'https://itunes.apple.com/search?term=${Uri.encodeQueryComponent(query)}&media=music&entity=song&limit=3',
          ),
          headers: kStandardBrowserAudioHeaders,
        )
        .timeout(const Duration(milliseconds: 2000));
    if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final results = decoded is Map<String, dynamic>
          ? decoded['results']
          : null;
      if (results is List) {
        for (final item in results.whereType<Map<String, dynamic>>()) {
          final found = _directPreviewResult(item['previewUrl'] as String?);
          if (found != null) return found;
        }
      }
    }
  } catch (_) {}

  return null;
}

/// Streams raw audio bytes for offline downloads with standard headers
/// (`User-Agent` + `Accept-Encoding: identity`) and optional HTTP `Range`
/// resume from [rangeStart] bytes on mid-download retry.
Stream<List<int>> streamResolvedAudioBytes({
  required ResolvedAudioStream resolved,
  http.Client? httpClient,
  int rangeStart = 0,
  int chunkSizeBytes = 512 * 1024,
}) async* {
  final ownedClient = httpClient == null;
  final client = httpClient ?? http.Client();
  try {
    final headers = <String, String>{
      ...kStandardBrowserAudioHeaders,
      ...resolved.headers,
    };

    if (resolved.requiresChunkedRange && resolved.totalBytes > 0) {
      var offset = rangeStart.clamp(0, resolved.totalBytes);
      while (offset < resolved.totalBytes) {
        final endInc = (offset + chunkSizeBytes - 1).clamp(
          offset,
          resolved.totalBytes - 1,
        );
        final req = http.Request('GET', resolved.uri)
          ..headers.addAll(headers)
          ..headers[HttpHeaders.rangeHeader] = 'bytes=$offset-$endInc';
        final res = await client.send(req).timeout(const Duration(seconds: 10));
        if (res.statusCode != 206 && res.statusCode != 200) {
          throw HttpException(
            'HTTP ${res.statusCode} downloading audio range $offset-$endInc',
          );
        }
        var chunkBytes = 0;
        await for (final bytes in res.stream.timeout(
          const Duration(seconds: 12),
        )) {
          chunkBytes += bytes.length;
          yield bytes;
        }
        if (chunkBytes <= 0) break;
        offset += chunkBytes;
      }
      return;
    }

    final req = http.Request('GET', resolved.uri)..headers.addAll(headers);
    if (rangeStart > 0) {
      req.headers[HttpHeaders.rangeHeader] = 'bytes=$rangeStart-';
    }
    final res = await client.send(req).timeout(const Duration(seconds: 14));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode} opening audio stream');
    }
    var skipRemaining = (rangeStart > 0 && res.statusCode == 200)
        ? rangeStart
        : 0;
    await for (final bytes in res.stream.timeout(const Duration(seconds: 14))) {
      if (skipRemaining > 0) {
        if (bytes.length <= skipRemaining) {
          skipRemaining -= bytes.length;
          continue;
        }
        final sliced = bytes.sublist(skipRemaining);
        skipRemaining = 0;
        yield sliced;
        continue;
      }
      yield bytes;
    }
  } finally {
    if (ownedClient) {
      client.close();
    }
  }
}
