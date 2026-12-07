import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:path/path.dart' as p;

/// Result returned when an online track (audio + optional HD album cover) has
/// been verified and saved atomically to internal offline storage.
class OfflineDownloadResult {
  const OfflineDownloadResult({
    required this.audioPath,
    this.artworkPath,
    required this.bytes,
    required this.codec,
  });

  final String audioPath;
  final String? artworkPath;
  final int bytes;
  final String codec;
}

/// Dedicated, resilient offline music downloader for all 5 platforms
/// (YT Music, Spotify, Apple Music, Deezer, SoundCloud).
///
/// Guarantees:
/// - Requests ONLY full-length non-throttled audio (`forOfflineDownload: true`)
///   and strictly rejects 30-second preview clips.
/// - Fast-paths by copying an already completed `LockCachingAudioSource` stream
///   cache file when intact (`> 100 KB` & valid binary audio header).
/// - Streams directly to a `.part` staging file with up to [maxRetries]
///   auto-retries + HTTP `Range` byte resume & fresh-URL refresh on failure.
/// - Validates final size `> 100 KB` and non-HTML/non-JSON audio headers before
///   atomic rename into `neodym_offline/` plus downloading `<safeId>_cover.jpg`
///   for full Airplane Mode cover artwork.
class OfflineDownloadService {
  static const int minValidAudioBytes = 100 * 1024; // 100 KB
  static const int maxRetries = 3;

  final ValueNotifier<Map<String, double>> progressNotifier =
      ValueNotifier<Map<String, double>>(const {});

  final Map<String, Future<OfflineDownloadResult?>> _inflight = {};

  double? progressFor(String? sourceId) =>
      sourceId == null ? null : progressNotifier.value[sourceId];

  bool isDownloading(String? sourceId) =>
      sourceId != null && progressNotifier.value.containsKey(sourceId);

  /// Downloads [track] (plus cover artwork) into [targetDir]. Concurrent calls
  /// for the same `sourceId` are deduplicated onto the same Future.
  Future<OfflineDownloadResult?> downloadTrack({
    required NeodymTrack track,
    required OnlineMusicService onlineService,
    required Directory targetDir,
    File? completedStreamCacheFile,
    VoidCallback? onProgressChanged,
  }) {
    final sourceId = track.sourceId;
    if (sourceId == null || sourceId.isEmpty) {
      return Future<OfflineDownloadResult?>.value(null);
    }

    final existing = _inflight[sourceId];
    if (existing != null) return existing;

    final future = _runDownload(
      track: track,
      sourceId: sourceId,
      onlineService: onlineService,
      targetDir: targetDir,
      completedStreamCacheFile: completedStreamCacheFile,
      onProgressChanged: onProgressChanged,
    );
    _inflight[sourceId] = future;
    future.whenComplete(() => _inflight.remove(sourceId));
    return future;
  }

  Future<OfflineDownloadResult?> _runDownload({
    required NeodymTrack track,
    required String sourceId,
    required OnlineMusicService onlineService,
    required Directory targetDir,
    File? completedStreamCacheFile,
    VoidCallback? onProgressChanged,
  }) async {
    _setProgress(sourceId, 0.02, onProgressChanged);
    final safeId = sanitizeSourceId(sourceId);

    try {
      if (!targetDir.existsSync()) {
        await targetDir.create(recursive: true);
      }

      // 1. Fast-path: reuse intact completed LockCachingAudioSource stream cache
      if (completedStreamCacheFile != null &&
          completedStreamCacheFile.existsSync() &&
          completedStreamCacheFile.lengthSync() > minValidAudioBytes &&
          await hasValidAudioHeader(completedStreamCacheFile)) {
        final ext = await _detectExtensionFromHeader(completedStreamCacheFile);
        final targetPath = p.join(targetDir.path, '$safeId.$ext');
        final tempFile = File('$targetPath.part');
        try {
          if (tempFile.existsSync()) await tempFile.delete();
          await completedStreamCacheFile.copy(tempFile.path);
          final copiedBytes = tempFile.lengthSync();
          if (copiedBytes > minValidAudioBytes &&
              await hasValidAudioHeader(tempFile)) {
            final targetFile = File(targetPath);
            if (targetFile.existsSync()) await targetFile.delete();
            await tempFile.rename(targetPath);
            _setProgress(sourceId, 0.92, onProgressChanged);
            final artPath = await _downloadCoverArt(
              track: track,
              sourceId: sourceId,
              safeId: safeId,
              targetDir: targetDir,
              onlineService: onlineService,
            );
            _setProgress(sourceId, 1.0, onProgressChanged);
            return OfflineDownloadResult(
              audioPath: targetPath,
              artworkPath: artPath,
              bytes: copiedBytes,
              codec: ext == 'mp3' ? 'MP3' : (ext == 'webm' ? 'OPUS' : 'AAC'),
            );
          }
          if (tempFile.existsSync()) await tempFile.delete();
        } catch (_) {
          if (tempFile.existsSync()) {
            try {
              await tempFile.delete();
            } catch (_) {}
          }
        }
      }

      // 2. Resolve full-length non-throttled audio stream (strictly NO previews)
      var resolved = await onlineService.resolveTrackStream(
        track,
        forOfflineDownload: true,
      );
      if (resolved == null || resolved.isPreviewFallback) {
        return null;
      }

      final ext = _extensionForCodec(resolved.codec);
      final targetPath = p.join(targetDir.path, '$safeId.$ext');
      final tempFile = File('$targetPath.part');
      if (tempFile.existsSync()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }

      // 3. Stream to `.part` with up to 3 attempts & HTTP Range byte resume
      for (var attempt = 1; attempt <= maxRetries; attempt++) {
        if (attempt > 1) {
          await Future<void>.delayed(Duration(milliseconds: 600 * (attempt - 1)));
          final refreshed = await onlineService.resolveTrackStream(
            track,
            forceRefresh: true,
            forOfflineDownload: true,
          );
          if (refreshed != null && !refreshed.isPreviewFallback) {
            resolved = refreshed;
          }
        }

        final activeResolved = resolved;
        if (activeResolved == null || activeResolved.isPreviewFallback) {
          continue;
        }

        var received = tempFile.existsSync() ? tempFile.lengthSync() : 0;
        final estimatedTotal = activeResolved.totalBytes > 0
            ? activeResolved.totalBytes
            : 3600000;

        IOSink? sink;
        try {
          sink = tempFile.openWrite(
            mode: received > 0 ? FileMode.append : FileMode.write,
          );
          await for (final chunk in onlineService.openResolvedByteStream(
            activeResolved,
            rangeStart: received,
          )) {
            if (chunk.isEmpty) continue;
            sink.add(chunk);
            received += chunk.length;
            final progress = (received / estimatedTotal).clamp(0.04, 0.94);
            final currentProgress = progressNotifier.value[sourceId] ?? 0.0;
            if ((progress - currentProgress).abs() >= 0.02) {
              _setProgress(sourceId, progress, onProgressChanged);
            }
          }
          await sink.flush();
          await sink.close();
          sink = null;
        } catch (_) {
          try {
            await sink?.close();
          } catch (_) {}
          // If the partial file is tiny or starts with an HTML error page,
          // wipe it so the next retry starts cleanly from byte 0.
          if (tempFile.existsSync()) {
            final partialSize = tempFile.lengthSync();
            if (partialSize < 16 * 1024 ||
                !(await hasValidAudioHeader(tempFile))) {
              try {
                await tempFile.delete();
              } catch (_) {}
            }
          }
          if (attempt == maxRetries) {
            if (tempFile.existsSync()) {
              try {
                await tempFile.delete();
              } catch (_) {}
            }
            return null;
          }
          continue;
        }

        final finalBytes = tempFile.existsSync() ? tempFile.lengthSync() : 0;
        final expectedMinBytes = activeResolved.totalBytes > minValidAudioBytes
            ? (activeResolved.totalBytes * 0.95).floor()
            : minValidAudioBytes;

        if (finalBytes < expectedMinBytes && attempt < maxRetries) {
          // Incomplete stream cut short by CDN — retry with HTTP Range resume.
          if (finalBytes < 16 * 1024 || !(await hasValidAudioHeader(tempFile))) {
            try {
              await tempFile.delete();
            } catch (_) {}
          }
          continue;
        }

        if (finalBytes <= minValidAudioBytes ||
            !(await hasValidAudioHeader(tempFile))) {
          try {
            if (tempFile.existsSync()) await tempFile.delete();
          } catch (_) {}
          if (attempt == maxRetries) {
            return null;
          }
          continue;
        }

        // Atomic move into final offline storage
        final targetFile = File(targetPath);
        if (targetFile.existsSync()) {
          await targetFile.delete();
        }
        await tempFile.rename(targetPath);

        _setProgress(sourceId, 0.96, onProgressChanged);
        final savedArtworkPath = await _downloadCoverArt(
          track: track,
          sourceId: sourceId,
          safeId: safeId,
          targetDir: targetDir,
          onlineService: onlineService,
        );
        _setProgress(sourceId, 1.0, onProgressChanged);

        return OfflineDownloadResult(
          audioPath: targetPath,
          artworkPath: savedArtworkPath,
          bytes: finalBytes,
          codec: activeResolved.codec,
        );
      }

      if (tempFile.existsSync()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      _clearProgress(sourceId, onProgressChanged);
    }
  }

  Future<String?> _downloadCoverArt({
    required NeodymTrack track,
    required String sourceId,
    required String safeId,
    required Directory targetDir,
    required OnlineMusicService onlineService,
  }) async {
    final candidates = <String>[
      if (track.artworkUrl != null &&
          track.artworkUrl!.trim().startsWith('http'))
        track.artworkUrl!.trim(),
      if (OnlineAudioResolver.isYouTubeVideoId(sourceId))
        'https://i.ytimg.com/vi/$sourceId/hqdefault.jpg',
    ];

    for (final artUrl in candidates) {
      try {
        final res = await onlineService.httpClient
            .get(Uri.parse(artUrl), headers: kStandardBrowserAudioHeaders)
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200 && res.bodyBytes.length > 512) {
          final coverFile = File(p.join(targetDir.path, '${safeId}_cover.jpg'));
          await coverFile.writeAsBytes(res.bodyBytes, flush: true);
          return coverFile.path;
        }
      } catch (_) {
        // Try next artwork fallback candidate.
      }
    }
    return null;
  }

  /// Checks that [file] begins with non-HTML / non-JSON valid audio bytes so
  /// CDN 403/404 text responses are never saved as corrupted offline songs.
  static Future<bool> hasValidAudioHeader(File file) async {
    try {
      if (!file.existsSync()) return false;
      final raf = await file.open();
      try {
        final header = await raf.read(64);
        if (header.length < 12) return false;

        // Check known valid binary audio/container signatures first:
        // MP4 / M4A: bytes 4..7 == 'ftyp'
        if (header[4] == 0x66 &&
            header[5] == 0x74 &&
            header[6] == 0x79 &&
            header[7] == 0x70) {
          return true;
        }
        // MP3 ID3 tag ('ID3') or MPEG/ADTS sync word (0xFF 0xE0..0xFF)
        if ((header[0] == 0x49 && header[1] == 0x44 && header[2] == 0x33) ||
            (header[0] == 0xFF && (header[1] & 0xE0) == 0xE0)) {
          return true;
        }
        // WebM / Matroska EBML header (0x1A 0x45 0xDF 0xA3)
        if (header[0] == 0x1A &&
            header[1] == 0x45 &&
            header[2] == 0xDF &&
            header[3] == 0xA3) {
          return true;
        }
        // Ogg ('OggS'), FLAC ('fLaC'), WAV ('RIFF')
        if ((header[0] == 0x4F &&
                header[1] == 0x67 &&
                header[2] == 0x67 &&
                header[3] == 0x53) ||
            (header[0] == 0x66 &&
                header[1] == 0x4C &&
                header[2] == 0x61 &&
                header[3] == 0x43) ||
            (header[0] == 0x52 &&
                header[1] == 0x49 &&
                header[2] == 0x46 &&
                header[3] == 0x46)) {
          return true;
        }

        // Reject HTML, XML, or JSON error documents masquerading as audio.
        final ascii = latin1.decode(header, allowInvalid: true).trimLeft().toLowerCase();
        if (ascii.startsWith('<!doctype') ||
            ascii.startsWith('<html') ||
            ascii.startsWith('<head') ||
            ascii.startsWith('<?xml') ||
            ascii.startsWith('{"error') ||
            ascii.startsWith('{"message') ||
            ascii.startsWith('error:') ||
            ascii.startsWith('forbidden') ||
            ascii.startsWith('not found')) {
          return false;
        }
        return true;
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  static Future<String> _detectExtensionFromHeader(File file) async {
    try {
      final raf = await file.open();
      try {
        final header = await raf.read(12);
        if (header.length >= 4) {
          if ((header[0] == 0x49 && header[1] == 0x44 && header[2] == 0x33) ||
              (header[0] == 0xFF && (header[1] & 0xE0) == 0xE0)) {
            return 'mp3';
          }
          if (header[0] == 0x1A &&
              header[1] == 0x45 &&
              header[2] == 0xDF &&
              header[3] == 0xA3) {
            return 'webm';
          }
        }
      } finally {
        await raf.close();
      }
    } catch (_) {}
    return 'm4a';
  }

  static String _extensionForCodec(String codec) {
    return switch (codec.toUpperCase()) {
      'MP3' => 'mp3',
      'OPUS' => 'webm',
      _ => 'm4a',
    };
  }

  static String sanitizeSourceId(String id) =>
      id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  void _setProgress(
    String sourceId,
    double value,
    VoidCallback? onProgressChanged,
  ) {
    final next = Map<String, double>.from(progressNotifier.value);
    next[sourceId] = value.clamp(0.0, 1.0);
    progressNotifier.value = Map<String, double>.unmodifiable(next);
    onProgressChanged?.call();
  }

  void _clearProgress(String sourceId, VoidCallback? onProgressChanged) {
    if (!progressNotifier.value.containsKey(sourceId)) return;
    final next = Map<String, double>.from(progressNotifier.value);
    next.remove(sourceId);
    progressNotifier.value = Map<String, double>.unmodifiable(next);
    onProgressChanged?.call();
  }

  void dispose() {
    progressNotifier.dispose();
  }
}
