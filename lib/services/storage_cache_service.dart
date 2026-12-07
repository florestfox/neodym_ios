import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/network_image_cache_service.dart';
import 'package:neodym/services/offline_download_service.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages Audio Cache (500 MB – 5 GB), Image Cache limits, cache cleanup,
/// and permanent Offline Downloads for online-streamed tracks.
class StorageCacheService extends ChangeNotifier {
  StorageCacheService({
    this.disableDiskIo = false,
    Directory? customOfflineDir,
  }) : _offlineDir = customOfflineDir;

  static const _kAudioCacheEnabled = 'neodym_audio_cache_enabled';
  static const _kMaxAudioCacheMb = 'neodym_max_audio_cache_mb';
  static const _kMaxImageCacheMb = 'neodym_max_image_cache_mb';

  static const double minAudioCacheMb = 500.0;
  static const double maxAudioCacheMbLimit = 5120.0; // 5 GB
  static const double minImageCacheMb = 50.0;
  static const double maxImageCacheMbLimit = 1024.0; // 1 GB
  static const int minValidOfflineAudioBytes = 100 * 1024; // 100 KB

  final bool disableDiskIo;
  SharedPreferences? _prefs;

  Directory? _audioCacheDir;
  Directory? _streamCacheDir;
  Directory? _imageCacheDir;
  Directory? _offlineDir;
  Directory? _legacyOfflineDir;

  bool _audioCacheEnabled = true;
  double _maxAudioCacheMb = 1024.0; // 1 GB default
  double _maxImageCacheMb = 200.0; // 200 MB default

  int _audioCacheBytes = 0;
  int _imageCacheBytes = 0;
  int _offlineBytes = 0;
  int _offlineFileCount = 0;

  final OfflineDownloadService _downloadService = OfflineDownloadService();
  final Set<String> _activeBackgroundCaches = {};

  Directory? get streamCacheDir => _streamCacheDir;
  Directory? get imageCacheDir => _imageCacheDir;
  Directory? get offlineDir => _offlineDir;

  bool get audioCacheEnabled => _audioCacheEnabled;
  double get maxAudioCacheMb => _maxAudioCacheMb;
  double get maxImageCacheMb => _maxImageCacheMb;

  int get audioCacheBytes => _audioCacheBytes;
  int get imageCacheBytes => _imageCacheBytes;
  int get offlineBytes => _offlineBytes;
  int get offlineFileCount => _offlineFileCount;
  int get totalCacheBytes => _audioCacheBytes + _imageCacheBytes;

  ValueListenable<Map<String, double>> get downloadProgressListenable =>
      _downloadService.progressNotifier;

  double? downloadProgressFor(String? sourceId) =>
      _downloadService.progressFor(sourceId);

  bool isDownloading(String? sourceId) =>
      _downloadService.isDownloading(sourceId);

  Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _audioCacheEnabled = _prefs!.getBool(_kAudioCacheEnabled) ?? true;
      _maxAudioCacheMb =
          (_prefs!.getDouble(_kMaxAudioCacheMb) ?? 1024.0).clamp(
            minAudioCacheMb,
            maxAudioCacheMbLimit,
          );
      _maxImageCacheMb =
          (_prefs!.getDouble(_kMaxImageCacheMb) ?? 200.0).clamp(
            minImageCacheMb,
            maxImageCacheMbLimit,
          );
    } catch (_) {
      // Safe fallback in test harnesses.
    }

    _applyImageCacheBudget();

    if (!disableDiskIo && !kIsWeb) {
      try {
        final cacheRoot = await getTemporaryDirectory();
        final docsRoot = await getApplicationDocumentsDirectory();

        _audioCacheDir = Directory(p.join(cacheRoot.path, 'neodym_audio_cache'));
        _streamCacheDir = Directory(p.join(cacheRoot.path, 'stream_cache'));
        _imageCacheDir = Directory(p.join(cacheRoot.path, 'neodym_image_cache'));
        _offlineDir ??= Directory(p.join(docsRoot.path, 'neodym_offline'));
        _legacyOfflineDir = Directory(p.join(docsRoot.path, 'offline_music'));

        await _audioCacheDir!.create(recursive: true);
        await _streamCacheDir!.create(recursive: true);
        await _imageCacheDir!.create(recursive: true);
        await _offlineDir!.create(recursive: true);

        await _cleanStalePartFiles(_streamCacheDir);
        await _cleanStalePartFiles(_audioCacheDir);
      } catch (_) {
        _audioCacheDir = null;
        _streamCacheDir = null;
        _imageCacheDir = null;
        _offlineDir = null;
      }
    }

    NetworkImageCacheService.instance.configure(
      cacheDir: _imageCacheDir,
      maxCacheMbGetter: () => _maxImageCacheMb,
      disableDiskIo: disableDiskIo,
    );

    await refreshUsageStats();
  }

  Future<void> _cleanStalePartFiles(Directory? dir) async {
    if (dir == null || !dir.existsSync()) return;
    try {
      for (final entity in dir.listSync()) {
        if (entity is File && entity.path.endsWith('.part')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  void _applyImageCacheBudget() {
    try {
      // Keep decoded uncompressed RGBA RAM cache lean (max 48 MB / 160 bitmaps)
      // to prevent Android OOM & GC jank, while _maxImageCacheMb (50 MB–1 GB)
      // governs the persistent compressed disk thumbnail cache on storage.
      final ramMb = _maxImageCacheMb.clamp(24.0, 48.0);
      final bytes = (ramMb * 1024 * 1024).round();
      PaintingBinding.instance.imageCache.maximumSizeBytes = bytes;
      PaintingBinding.instance.imageCache.maximumSize = 160;
    } catch (_) {
      // Ignore if PaintingBinding is not initialized yet.
    }
  }

  Future<void> setAudioCacheEnabled(bool enabled) async {
    _audioCacheEnabled = enabled;
    notifyListeners();
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setBool(_kAudioCacheEnabled, enabled);
    } catch (_) {}
  }

  Future<void> setMaxAudioCacheMb(double mb) async {
    _maxAudioCacheMb = mb.clamp(minAudioCacheMb, maxAudioCacheMbLimit);
    notifyListeners();
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setDouble(_kMaxAudioCacheMb, _maxAudioCacheMb);
    } catch (_) {}
    await _enforceAudioCacheLimit();
  }

  Future<void> setMaxImageCacheMb(double mb) async {
    _maxImageCacheMb = mb.clamp(minImageCacheMb, maxImageCacheMbLimit);
    _applyImageCacheBudget();
    notifyListeners();
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setDouble(_kMaxImageCacheMb, _maxImageCacheMb);
    } catch (_) {}
  }

  /// Returns an existing permanent offline audio file path ONLY (`neodym_offline/`
  /// or legacy `offline_music/`) verified to be larger than 100 KB so corrupted
  /// partial downloads are never treated as valid offline songs.
  String? getOfflineOnlyAudioPath(String? sourceId) {
    if (sourceId == null || sourceId.isEmpty) return null;
    final safe = _sanitizeId(sourceId);
    for (final dir in [_offlineDir, _legacyOfflineDir]) {
      if (dir == null || !dir.existsSync()) continue;
      for (final ext in ['m4a', 'mp3', 'webm']) {
        final f = File(p.join(dir.path, '$safe.$ext'));
        if (f.existsSync() && f.lengthSync() > minValidOfflineAudioBytes) {
          return f.path;
        }
      }
    }
    return null;
  }

  /// Returns a completed `LockCachingAudioSource` stream cache file for
  /// [sourceId] when available, intact (> 100 KB), and no `.part` sibling exists.
  File? getCompletedStreamCacheFile(String? sourceId) {
    if (sourceId == null || sourceId.isEmpty) return null;
    final dir = _streamCacheDir;
    if (dir == null || !dir.existsSync()) return null;
    final safe = _sanitizeId(sourceId);
    final file = File(p.join(dir.path, '$safe.audio'));
    final partFile = File('${file.path}.part');
    if (file.existsSync() &&
        !partFile.existsSync() &&
        file.lengthSync() > minValidOfflineAudioBytes) {
      return file;
    }
    return null;
  }

  /// Returns an existing local file path if [sourceId] has been downloaded
  /// offline (`neodym_offline/` / `offline_music/`) OR cached in audio cache.
  String? getLocalAudioPath(String sourceId) {
    final offlinePath = getOfflineOnlyAudioPath(sourceId);
    if (offlinePath != null) return offlinePath;
    final safe = _sanitizeId(sourceId);
    if (_audioCacheEnabled &&
        _audioCacheDir != null &&
        _audioCacheDir!.existsSync()) {
      for (final ext in ['m4a', 'mp3', 'webm']) {
        final cachedFile = File(p.join(_audioCacheDir!.path, '$safe.$ext'));
        if (cachedFile.existsSync() &&
            cachedFile.lengthSync() > minValidOfflineAudioBytes) {
          return cachedFile.path;
        }
      }
    }
    final streamCached = getCompletedStreamCacheFile(sourceId);
    if (_audioCacheEnabled && streamCached != null) {
      return streamCached.path;
    }
    return null;
  }

  /// Returns an existing locally saved cover image path for [sourceId], if any.
  String? getLocalArtworkPath(String sourceId) {
    final safe = _sanitizeId(sourceId);
    for (final dir in [_offlineDir, _legacyOfflineDir]) {
      if (dir == null || !dir.existsSync()) continue;
      final img = File(p.join(dir.path, '${safe}_cover.jpg'));
      if (img.existsSync() && img.lengthSync() > 0) {
        return img.path;
      }
    }
    return null;
  }

  /// Permanently downloads an online track (from any of the 5 platforms) plus
  /// its HD album cover to `getApplicationDocumentsDirectory()/neodym_offline/`
  /// via [OfflineDownloadService] with real-time 0%–100% progress reporting,
  /// Range-resume retries, and strict >100 KB audio integrity validation.
  Future<({String audioPath, String? artworkPath})?> downloadTrackBundleOffline({
    required NeodymTrack track,
    required OnlineMusicService onlineService,
  }) async {
    final sourceId = track.sourceId;
    if (sourceId == null || sourceId.isEmpty) return null;

    try {
      if (_offlineDir == null && !disableDiskIo && !kIsWeb) {
        final docsRoot = await getApplicationDocumentsDirectory();
        _offlineDir = Directory(p.join(docsRoot.path, 'neodym_offline'));
        await _offlineDir!.create(recursive: true);
      }
      final targetDir = _offlineDir;
      if (targetDir == null) return null;

      final result = await _downloadService.downloadTrack(
        track: track,
        onlineService: onlineService,
        targetDir: targetDir,
        completedStreamCacheFile: getCompletedStreamCacheFile(sourceId),
      );
      if (result == null) return null;

      await refreshUsageStats();
      return (audioPath: result.audioPath, artworkPath: result.artworkPath);
    } catch (_) {
      return null;
    }
  }

  /// Permanently downloads an online track to `offline_music/` for offline play.
  Future<String?> downloadTrackOffline({
    required NeodymTrack track,
    required OnlineMusicService onlineService,
  }) async {
    final bundle = await downloadTrackBundleOffline(
      track: track,
      onlineService: onlineService,
    );
    return bundle?.audioPath;
  }

  /// Quietly caches a streamed track in `neodym_audio_cache/` when enabled.
  Future<void> cacheStreamInBackground({
    required String sourceId,
    required ResolvedAudioStream resolved,
    required OnlineMusicService onlineService,
  }) async {
    if (!_audioCacheEnabled || _audioCacheDir == null) return;
    if (_activeBackgroundCaches.contains(sourceId)) return;
    if (getLocalAudioPath(sourceId) != null) return;

    _activeBackgroundCaches.add(sourceId);
    final safe = _sanitizeId(sourceId);
    final ext = switch (resolved.codec.toUpperCase()) {
      'MP3' => 'mp3',
      'OPUS' => 'webm',
      _ => 'm4a',
    };
    final targetPath = p.join(_audioCacheDir!.path, '$safe.$ext');
    final tempFile = File('$targetPath.part');

    try {
      final sink = tempFile.openWrite();
      try {
        await for (final chunk in onlineService.openResolvedByteStream(
          resolved,
        )) {
          if (!_audioCacheEnabled) break;
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();

        if (_audioCacheEnabled &&
            tempFile.existsSync() &&
            tempFile.lengthSync() > 0) {
          await tempFile.rename(targetPath);
          await _enforceAudioCacheLimit();
          await refreshUsageStats();
        } else if (tempFile.existsSync()) {
          await tempFile.delete();
        }
      } catch (_) {
        await sink.close();
        if (tempFile.existsSync()) {
          await tempFile.delete();
        }
      }
    } finally {
      _activeBackgroundCaches.remove(sourceId);
    }
  }

  Future<void> deleteOfflineFile(String sourceId) async {
    final safe = _sanitizeId(sourceId);
    for (final dir in [_offlineDir, _legacyOfflineDir]) {
      if (dir == null || !dir.existsSync()) continue;
      for (final suffix in ['.m4a', '.mp3', '.webm', '_cover.jpg']) {
        final file = File(p.join(dir.path, '$safe$suffix'));
        if (file.existsSync()) {
          try {
            await file.delete();
          } catch (_) {}
        }
      }
    }
    await refreshUsageStats();
  }

  /// Clears audio cache, stream cache, disk image cache, and in-memory Flutter
  /// image cache. Offline downloaded songs are preserved safely.
  Future<void> clearAllCaches() async {
    await _clearDirectory(_audioCacheDir);
    await _clearDirectory(_streamCacheDir);
    await _clearDirectory(_imageCacheDir);
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}
    await refreshUsageStats();
  }

  Future<void> refreshUsageStats() async {
    final legacyAudioBytes = await _directorySizeBytes(_audioCacheDir);
    final streamCacheBytes = await _directorySizeBytes(_streamCacheDir);
    _audioCacheBytes = legacyAudioBytes + streamCacheBytes;

    final diskImgBytes = await _directorySizeBytes(_imageCacheDir);
    var memImgBytes = 0;
    try {
      memImgBytes = PaintingBinding.instance.imageCache.currentSizeBytes;
    } catch (_) {}
    _imageCacheBytes = diskImgBytes + memImgBytes;

    final primaryOfflineStats = await _directoryStats(_offlineDir);
    var totalOfflineBytes = primaryOfflineStats.$1;
    var totalOfflineCount = primaryOfflineStats.$2;
    if (_legacyOfflineDir != null &&
        _legacyOfflineDir!.path != _offlineDir?.path) {
      final legacyStats = await _directoryStats(_legacyOfflineDir);
      totalOfflineBytes += legacyStats.$1;
      totalOfflineCount += legacyStats.$2;
    }
    _offlineBytes = totalOfflineBytes;
    _offlineFileCount = totalOfflineCount;
    notifyListeners();
  }

  Future<void> _enforceAudioCacheLimit() async {
    final limitBytes = (_maxAudioCacheMb * 1024 * 1024).round();
    final files = <File>[];
    for (final dir in [_audioCacheDir, _streamCacheDir]) {
      if (dir == null || !dir.existsSync()) continue;
      files.addAll(
        dir
            .listSync()
            .whereType<File>()
            .where(
              (f) => !f.path.endsWith('.part') && !f.path.endsWith('.mime'),
            ),
      );
    }
    if (files.isEmpty) return;

    var total = 0;
    for (final f in files) {
      total += f.lengthSync();
    }
    if (total <= limitBytes) return;

    // Sort oldest modified first (LRU eviction)
    files.sort(
      (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()),
    );
    for (final file in files) {
      if (total <= limitBytes) break;
      final size = file.lengthSync();
      try {
        await file.delete();
        final mimeSibling = File('${file.path}.mime');
        if (mimeSibling.existsSync()) {
          await mimeSibling.delete();
        }
        total -= size;
      } catch (_) {}
    }
  }

  Future<void> _clearDirectory(Directory? dir) async {
    if (dir == null || !dir.existsSync()) return;
    try {
      for (final entity in dir.listSync()) {
        if (entity is File) {
          await entity.delete();
        }
      }
    } catch (_) {}
  }

  Future<int> _directorySizeBytes(Directory? dir) async {
    final stats = await _directoryStats(dir);
    return stats.$1;
  }

  Future<(int, int)> _directoryStats(Directory? dir) async {
    if (dir == null || !dir.existsSync()) return (0, 0);
    var total = 0;
    var count = 0;
    try {
      for (final entity in dir.listSync()) {
        if (entity is File &&
            !entity.path.endsWith('.part') &&
            !entity.path.endsWith('.mime')) {
          total += entity.lengthSync();
          if (!entity.path.endsWith('_cover.jpg')) {
            count++;
          }
        }
      }
    } catch (_) {}
    return (total, count);
  }

  String _sanitizeId(String id) =>
      id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(2)} GB';
    }
    if (mb >= 10) {
      return '${mb.toStringAsFixed(1)} MB';
    }
    return '${mb.toStringAsFixed(2)} MB';
  }

  static String formatMbLimit(double mb) {
    if (mb >= 1024) {
      final gb = mb / 1024.0;
      final isWhole = (gb - gb.roundToDouble()).abs() < 0.05;
      return isWhole ? '${gb.round()} GB' : '${gb.toStringAsFixed(1)} GB';
    }
    return '${mb.round()} MB';
  }

  @override
  void dispose() {
    _downloadService.dispose();
    super.dispose();
  }
}
