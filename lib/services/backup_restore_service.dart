import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Result metadata returned after restoring a Neodym backup archive/JSON.
class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.playlistsCount,
    required this.likedSongsCount,
    required this.historyCount,
    required this.preferencesRestored,
  });

  final int playlistsCount;
  final int likedSongsCount;
  final int historyCount;
  final int preferencesRestored;
}

/// Full local Backup & Restore engine exporting and restoring:
/// - Custom Playlists & track ordering
/// - Liked Songs & Speed Dial pins
/// - Play History & play counts
/// - Online track catalog references
/// - All persisted `neodym_*` settings (Theme, UI Style, Dynamic Island,
///   Player & Audio, Music Alarms, Content/Regional, Language, Listen Together)
/// Supports both compressed `.zip` archives (`package:archive`) and raw `.json`.
class BackupRestoreService {
  const BackupRestoreService();

  static const String _archiveEntryName = 'neodym_backup_v1.json';

  /// Builds the full JSON payload map of Neodym's local database + settings.
  Future<Map<String, dynamic>> buildBackupSnapshot(
    NeodymController controller,
  ) async {
    final dbData = await controller.database.exportAllData();
    final prefsMap = <String, dynamic>{};

    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        if (!key.startsWith('neodym_')) continue;
        final val = prefs.get(key);
        if (val is bool ||
            val is int ||
            val is double ||
            val is String ||
            val is List<String>) {
          prefsMap[key] = val;
        }
      }
    } catch (_) {}

    return {
      'app': 'Neodym',
      'backupVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'database': dbData,
      'preferences': prefsMap,
    };
  }

  /// Encodes the backup snapshot into UTF-8 JSON bytes or a compressed `.zip`.
  Future<Uint8List> encodeBackupBytes(
    NeodymController controller, {
    required bool asZip,
  }) async {
    final snapshot = await buildBackupSnapshot(controller);
    final jsonBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(snapshot)),
    );
    if (!asZip) return jsonBytes;

    final archive = Archive()
      ..addFile(ArchiveFile(_archiveEntryName, jsonBytes.length, jsonBytes));
    final encodedZip = ZipEncoder().encode(archive);
    return Uint8List.fromList(encodedZip);
  }

  /// Exports backup to user-selected SAF location on Android (or app documents
  /// directory fallback) and returns the saved path/URI string, or `null` on failure.
  Future<String?> exportBackup(
    NeodymController controller, {
    required bool asZip,
  }) async {
    final bytes = await encodeBackupBytes(controller, asZip: asZip);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final ext = asZip ? 'zip' : 'json';
    final fileName = 'neodym_backup_$stamp.$ext';
    final mimeType = asZip ? 'application/zip' : 'application/json';

    // Try native Android SAF / iOS Files document picker first
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      final safUri = await AndroidAudioSystemBridge.exportBackupDocument(
        fileName: fileName,
        mimeType: mimeType,
        bytes: bytes,
      );
      if (safUri != null && safUri.isNotEmpty) {
        return safUri;
      }
    }

    // Fallback: write to local app documents backup folder
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final backupDir = Directory(p.join(docsDir.path, 'neodym_backups'));
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      final file = File(p.join(backupDir.path, fileName));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  /// Prompts native document picker (or falls back to latest local backup file)
  /// and restores all SQLite data & settings live without requiring restart.
  Future<BackupRestoreSummary?> pickAndRestoreBackup({
    required NeodymController controller,
    required LocaleController localeController,
  }) async {
    Uint8List? rawBytes;

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      rawBytes = await AndroidAudioSystemBridge.importBackupDocument();
    }

    if (rawBytes == null) {
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final backupDir = Directory(p.join(docsDir.path, 'neodym_backups'));
        if (await backupDir.exists()) {
          final files = backupDir
              .listSync()
              .whereType<File>()
              .where(
                (f) => f.path.endsWith('.zip') || f.path.endsWith('.json'),
              )
              .toList()
            ..sort(
              (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
            );
          if (files.isNotEmpty) {
            rawBytes = await files.first.readAsBytes();
          }
        }
      } catch (_) {}
    }

    if (rawBytes == null || rawBytes.isEmpty) return null;
    return restoreFromBytes(
      rawBytes: rawBytes,
      controller: controller,
      localeController: localeController,
    );
  }

  /// Decodes either a `.zip` archive or raw `.json` payload and restores every
  /// database table & `shared_preferences` entry live.
  Future<BackupRestoreSummary?> restoreFromBytes({
    required Uint8List rawBytes,
    required NeodymController controller,
    LocaleController? localeController,
  }) async {
    try {
      String jsonText;

      // Detect ZIP magic header (`PK\x03\x04`)
      final isZip =
          rawBytes.length >= 4 &&
          rawBytes[0] == 0x50 &&
          rawBytes[1] == 0x4B &&
          rawBytes[2] == 0x03 &&
          rawBytes[3] == 0x04;

      if (isZip) {
        final archive = ZipDecoder().decodeBytes(rawBytes);
        ArchiveFile? jsonEntry;
        for (final f in archive) {
          if (f.isFile && f.name.endsWith('.json')) {
            jsonEntry = f;
            break;
          }
        }
        if (jsonEntry == null) return null;
        jsonText = utf8.decode(jsonEntry.content as List<int>);
      } else {
        jsonText = utf8.decode(rawBytes);
      }

      final decoded = jsonDecode(jsonText);
      if (decoded is! Map<String, dynamic>) return null;

      final dbMap = decoded['database'] as Map<String, dynamic>?;
      if (dbMap != null) {
        await controller.database.restoreAllData(dbMap);
      }

      var restoredPrefsCount = 0;
      final prefsMap = decoded['preferences'] as Map<String, dynamic>?;
      if (prefsMap != null) {
        final prefs = await SharedPreferences.getInstance();
        for (final entry in prefsMap.entries) {
          if (!entry.key.startsWith('neodym_')) continue;
          final val = entry.value;
          if (val is bool) {
            await prefs.setBool(entry.key, val);
            restoredPrefsCount++;
          } else if (val is int) {
            await prefs.setInt(entry.key, val);
            restoredPrefsCount++;
          } else if (val is double) {
            await prefs.setDouble(entry.key, val);
            restoredPrefsCount++;
          } else if (val is String) {
            await prefs.setString(entry.key, val);
            restoredPrefsCount++;
          } else if (val is List) {
            await prefs.setStringList(
              entry.key,
              val.map((e) => e.toString()).toList(),
            );
            restoredPrefsCount++;
          }
        }
      }

      // Reload live app state seamlessly without restarting
      await controller.themeController.load();
      await controller.playerPrefs.initialize(
        startAlarmTicker: controller.autoFetchHomeMood,
      );
      await controller.listenTogetherService.initialize();
      await localeController?.load();
      await controller.reloadFromDatabase();

      final playlists = (dbMap?['playlists'] as List?)?.length ?? 0;
      final likes = (dbMap?['likedSongIds'] as List?)?.length ?? 0;
      final history = (dbMap?['playHistory'] as List?)?.length ?? 0;

      return BackupRestoreSummary(
        playlistsCount: playlists,
        likedSongsCount: likes,
        historyCount: history,
        preferencesRestored: restoredPrefsCount,
      );
    } catch (_) {
      return null;
    }
  }
}
