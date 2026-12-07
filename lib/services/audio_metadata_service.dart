import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:neodym/models/neodym_track.dart';

/// Extracts real-time technical audio metadata (bit-depth, sample rate in Hz,
/// bitrate in kbps, and codec including ALAC inside M4A) using
/// `audio_metadata_reader` combined with lightweight lossless header parsing.
class AudioMetadataService {
  final Map<String, AudioTechInfo> _cache = {};

  AudioTechInfo? getCached(String filePath) => _cache[filePath];

  Future<AudioTechInfo> inspectTrack(NeodymTrack track) async {
    final path = track.filePath;
    if (path.isEmpty) {
      return AudioTechInfo(codec: track.format);
    }

    final existing = _cache[path];
    if (existing != null) return existing;

    final info = await inspectFile(path, fallbackFormat: track.format);
    _cache[path] = info;
    return info;
  }

  Future<AudioTechInfo> inspectFile(
    String filePath, {
    required String fallbackFormat,
  }) async {
    final file = File(filePath);
    if (!file.existsSync()) {
      return AudioTechInfo(codec: fallbackFormat.toUpperCase());
    }

    int? sampleRate;
    int? bitrateKbps;
    int? bitDepth;
    var codec = fallbackFormat.toUpperCase();

    // 1. Read standard tags/audio stream properties via audio_metadata_reader.
    try {
      final metadata = readMetadata(file, getImage: false);
      if (metadata.sampleRate != null && metadata.sampleRate! > 0) {
        sampleRate = metadata.sampleRate;
      }
      if (metadata.bitrate != null && metadata.bitrate! > 0) {
        bitrateKbps = metadata.bitrate! > 10000
            ? (metadata.bitrate! / 1000).round()
            : metadata.bitrate!;
      }
    } catch (_) {
      // Fall through to container header inspection.
    }

    // 2. Inspect binary headers for exact bit-depth & ALAC codec detection.
    try {
      final headerBytes = await _readHeaderBytes(file, maxBytes: 4096);
      if (headerBytes.length >= 42 &&
          headerBytes[0] == 0x66 && // f
          headerBytes[1] == 0x4C && // L
          headerBytes[2] == 0x61 && // a
          headerBytes[3] == 0x43) {
        // FLAC STREAMINFO block starts at offset 8 (4-byte block header at 4..7)
        codec = 'FLAC';
        final srAndBits =
            (headerBytes[18] << 24) |
            (headerBytes[19] << 16) |
            (headerBytes[20] << 8) |
            headerBytes[21];
        final flacSampleRate = (srAndBits >> 12) & 0xFFFFF;
        final flacBitsPerSample = ((srAndBits >> 4) & 0x1F) + 1;
        if (flacSampleRate > 0) sampleRate = flacSampleRate;
        if (flacBitsPerSample >= 8 && flacBitsPerSample <= 32) {
          bitDepth = flacBitsPerSample;
        }
      } else if (headerBytes.length >= 36 &&
          headerBytes[0] == 0x52 && // R
          headerBytes[1] == 0x49 && // I
          headerBytes[2] == 0x46 && // F
          headerBytes[3] == 0x46) {
        // WAV RIFF header: locate 'fmt ' chunk
        codec = 'WAV';
        final fmtOffset = _findAsciiToken(headerBytes, 'fmt ');
        if (fmtOffset != null && fmtOffset + 24 <= headerBytes.length) {
          final data = ByteData.sublistView(headerBytes);
          final wavSampleRate = data.getUint32(fmtOffset + 12, Endian.little);
          final wavBits = data.getUint16(fmtOffset + 22, Endian.little);
          if (wavSampleRate > 0) sampleRate = wavSampleRate;
          if (wavBits >= 8 && wavBits <= 64) bitDepth = wavBits;
        }
      } else if (codec == 'M4A' || codec == 'ALAC') {
        final alacOffset = _findAsciiToken(headerBytes, 'alac');
        if (alacOffset != null) {
          codec = 'ALAC';
          // Standard ALAC magic cookie stores bitDepth at +45 or +5 relative to cookie
          if (alacOffset + 46 < headerBytes.length) {
            final candidate = headerBytes[alacOffset + 45];
            if (candidate == 16 || candidate == 24 || candidate == 32) {
              bitDepth = candidate;
            }
          }
          bitDepth ??= 16;
        }
      }
    } catch (_) {
      // Keep whatever metadata was already parsed.
    }

    // Sensible defaults for lossless formats if container header was unreadable.
    if (kLosslessCodecs.contains(codec) && bitDepth == null) {
      bitDepth = (sampleRate ?? 0) > 48000 ? 24 : 16;
    }

    return AudioTechInfo(
      codec: codec,
      bitDepth: bitDepth,
      sampleRateHz: sampleRate,
      bitrateKbps: bitrateKbps,
    );
  }

  Future<Uint8List> _readHeaderBytes(File file, {int maxBytes = 4096}) async {
    final raf = await file.open();
    try {
      final length = await raf.length();
      final toRead = length < maxBytes ? length : maxBytes;
      return await raf.read(toRead);
    } finally {
      await raf.close();
    }
  }

  int? _findAsciiToken(Uint8List bytes, String token) {
    final pattern = token.codeUnits;
    if (bytes.length < pattern.length) return null;
    for (var i = 0; i <= bytes.length - pattern.length; i++) {
      var matched = true;
      for (var j = 0; j < pattern.length; j++) {
        if (bytes[i + j] != pattern[j]) {
          matched = false;
          break;
        }
      }
      if (matched) return i;
    }
    return null;
  }

  /// Synchronous embedded lyrics reader suitable for invocation inside Isolate.run.
  static String? readLyricsSync(String filePath) {
    try {
      final file = File(filePath);
      if (!file.existsSync()) return null;
      final metadata = readMetadata(file, getImage: false);
      final raw = metadata.lyrics?.trim();
      return (raw == null || raw.isEmpty) ? null : raw;
    } catch (_) {
      return null;
    }
  }
}
