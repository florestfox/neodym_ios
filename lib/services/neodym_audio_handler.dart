import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/online_audio_resolver.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

/// Combined playback timing snapshot for seekbars and time labels.
class PositionData {
  const PositionData({
    required this.position,
    required this.bufferedPosition,
    required this.duration,
  });

  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;

  static const PositionData zero = PositionData(
    position: Duration.zero,
    bufferedPosition: Duration.zero,
    duration: Duration.zero,
  );
}

/// Repeat modes exposed to the Neodym UI.
enum NeodymRepeatMode { off, all, one }

/// Active audio output route description (USB DAC, Hi-Res Bluetooth, Headphones, Speaker).
class AudioOutputRoute {
  const AudioOutputRoute({
    required this.label,
    required this.isExternalDacOrHiRes,
  });

  final String label;
  final bool isExternalDacOrHiRes;

  static const AudioOutputRoute defaultSpeaker = AudioOutputRoute(
    label: 'Internal Audio Engine',
    isExternalDacOrHiRes: false,
  );
}

class _StreamPlaybackSpec {
  const _StreamPlaybackSpec({
    required this.headers,
    this.totalBytes = 0,
    this.contentType = 'audio/mp4',
    this.requiresChunkedRange = false,
    this.isPreviewFallback = false,
  });

  final Map<String, String> headers;
  final int totalBytes;
  final String contentType;
  final bool requiresChunkedRange;
  final bool isPreviewFallback;
}

/// ExoPlayer / AVPlayer-safe [StreamAudioSource] that feeds `googlevideo.com`
/// DASH audioOnly streams in bounded 512 KB `Range: bytes=start-end` HTTP 206
/// chunks so Android ExoPlayer never hits `HTTP 403 Forbidden`, parses duration
/// immediately, and supports instant seeking with clean socket teardown.
// ignore: experimental_member_use
class NeodymChunkedRangeAudioSource extends StreamAudioSource {
  NeodymChunkedRangeAudioSource({
    required this.uri,
    required this.totalBytes,
    required this.contentType,
    required this.headers,
    super.tag,
  });

  final Uri uri;
  final int totalBytes;
  final String contentType;
  final Map<String, String> headers;

  static const int _chunkSize = 256 * 1024; // 256 KB per HTTP 206 chunk (quota-friendly)

  @override
  // ignore: experimental_member_use
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final safeTotal = math.max(1, totalBytes);
    final reqStart = (start ?? 0).clamp(0, safeTotal - 1);
    final reqEndEx = (end ?? safeTotal).clamp(reqStart + 1, safeTotal);
    final reqLength = reqEndEx - reqStart;

    final client = http.Client();
    final firstEndInc = math.min(reqStart + _chunkSize - 1, reqEndEx - 1);
    late final http.StreamedResponse firstResponse;

    try {
      final firstReq = http.Request('GET', uri)
        ..headers.addAll(headers)
        ..headers[HttpHeaders.rangeHeader] = 'bytes=$reqStart-$firstEndInc';
      firstResponse = await client
          .send(firstReq)
          .timeout(const Duration(seconds: 6));

      if (firstResponse.statusCode != 206 && firstResponse.statusCode != 200) {
        client.close();
        throw HttpException(
          'Upstream audio stream returned HTTP ${firstResponse.statusCode}',
          uri: uri,
        );
      }
    } catch (_) {
      client.close();
      rethrow;
    }

    // ignore: experimental_member_use
    return StreamAudioResponse(
      sourceLength: safeTotal,
      contentLength: reqLength,
      offset: reqStart,
      stream: _streamRemainingChunks(
        client: client,
        firstResponse: firstResponse,
        startOffset: reqStart,
        endExclusive: reqEndEx,
      ),
      contentType: contentType,
      rangeRequestsSupported: true,
    );
  }

  Stream<List<int>> _streamRemainingChunks({
    required http.Client client,
    required http.StreamedResponse firstResponse,
    required int startOffset,
    required int endExclusive,
  }) async* {
    var cursor = startOffset;
    try {
      // Yield already-opened first 512 KB chunk.
      // Do NOT attach a fixed stream timeout here: ExoPlayer naturally pauses
      // reading from the loopback socket via TCP backpressure once its ~50s
      // playback buffer fills, which would falsely trigger a timeout at ~1 min.
      await for (final chunk in firstResponse.stream) {
        if (chunk.isEmpty) continue;
        final remaining = endExclusive - cursor;
        if (remaining <= 0) return;
        if (chunk.length > remaining) {
          yield chunk.sublist(0, remaining);
          return;
        }
        cursor += chunk.length;
        yield chunk;
      }

      // Fetch subsequent bounded 512 KB HTTP 206 chunks on demand
      while (cursor < endExclusive) {
        final chunkEndInc = math.min(cursor + _chunkSize - 1, endExclusive - 1);
        final req = http.Request('GET', uri)
          ..headers.addAll(headers)
          ..headers[HttpHeaders.rangeHeader] = 'bytes=$cursor-$chunkEndInc';
        final res = await client.send(req).timeout(const Duration(seconds: 8));
        if (res.statusCode != 206 && res.statusCode != 200) {
          throw HttpException(
            'Upstream chunk HTTP ${res.statusCode} at byte $cursor',
            uri: uri,
          );
        }

        var receivedThisChunk = 0;
        await for (final chunk in res.stream) {
          if (chunk.isEmpty) continue;
          final remaining = endExclusive - cursor;
          if (remaining <= 0) return;
          if (chunk.length > remaining) {
            yield chunk.sublist(0, remaining);
            return;
          }
          receivedThisChunk += chunk.length;
          cursor += chunk.length;
          yield chunk;
        }

        if (receivedThisChunk <= 0) break;
      }
    } finally {
      client.close();
    }
  }
}

/// Native Android bridge for media volume & System Equalizer panel.
abstract final class AndroidAudioSystemBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.neodym.neodym/audio_system',
  );

  static Future<double?> getSystemVolume() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return null;
    try {
      return await _channel.invokeMethod<double>('getVolume');
    } catch (_) {
      return null;
    }
  }

  static Future<void> setSystemVolume(double volume) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setVolume', {
        'volume': volume.clamp(0.0, 1.0),
      });
    } catch (_) {}
  }

  static Future<bool> openSystemEqualizer({int? audioSessionId}) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('openSystemEqualizer', {
            'audioSessionId': audioSessionId ?? 0,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openBatterySettings() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('openBatterySettings')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Brings Neodym back to the foreground (used by the Dynamic Island overlay).
  static Future<bool> bringAppToFront() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('bringToFront')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> exportBackupDocument({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return null;
    try {
      return await _channel.invokeMethod<String>('exportBackupDocument', {
        'fileName': fileName,
        'mimeType': mimeType,
        'bytes': bytes,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List?> importBackupDocument() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('importBackupDocument');
    } catch (_) {
      return null;
    }
  }
}

/// Background-capable Hi-Res audio handler integrating `just_audio`
/// (ExoPlayer / Media3 on Android, AVPlayer on iOS) with `audio_service`,
/// `audio_session`, native Android Equalizer / LoudnessEnhancer DSP,
/// Tempo/Pitch controls, Hi-Res Direct Output Mode, and rich lockscreen /
/// notification controls (Prev, Play/Pause, Next, Like, Seekbar, Artwork).
class NeodymAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  NeodymAudioHandler({
    AudioPlayer? player,
    bool configureAudioSession = true,
  }) {
    const loadConfig = AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 12),
        maxBufferDuration: Duration(seconds: 30),
        bufferForPlaybackDuration: Duration(milliseconds: 1000),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 2),
      ),
    );
    final attachAndroidPipeline = !kIsWeb && Platform.isAndroid && player == null;
    if (attachAndroidPipeline) {
      _equalizer = AndroidEqualizer();
      _loudnessEnhancer = AndroidLoudnessEnhancer();
      _player = AudioPlayer(
        audioLoadConfiguration: loadConfig,
        audioPipeline: AudioPipeline(
          androidAudioEffects: [_equalizer!, _loudnessEnhancer!],
        ),
      );
    } else {
      _player = player ?? AudioPlayer(audioLoadConfiguration: loadConfig);
    }
    _init(configureAudioSession: configureAudioSession);
  }

  late final AudioPlayer _player;
  AndroidEqualizer? _equalizer;
  AndroidLoudnessEnhancer? _loudnessEnhancer;

  /// Callback triggered when the user taps the Like action in the media notification.
  Future<void> Function(NeodymTrack track)? onNotificationLikeToggle;

  /// Callback triggered when the last track in the queue finishes naturally.
  VoidCallback? onQueueCompleted;

  /// Callback invoked once when an online stream drops mid-track so the
  /// controller can resolve a fresh stream URL and resume at [resumePosition].
  Future<bool> Function(NeodymTrack track, Duration resumePosition)?
  onRecoverOnlineStream;

  /// Callback invoked on-demand when advancing to an unresolved online track
  /// inside a multi-track virtual queue (e.g. a 35-track imported playlist).
  Future<NeodymTrack?> Function(NeodymTrack track)? onResolveOnlineTrack;

  Directory? _streamCacheDir;
  Duration _lastKnownPosition = Duration.zero;
  final Set<int> _recoveredOnceTrackIds = {};
  bool _isRecovering = false;
  bool _virtualQueueMode = false;
  int _logicalIndex = 0;
  int _virtualSwitchGen = 0;

  bool get isRecovering => _isRecovering;

  void setStreamCacheDirectory(Directory? dir) {
    _streamCacheDir = dir;
  }

  /// Syncs the displayed Shuffle state without reshuffling an already-ordered
  /// queue produced by `NeodymController.playTracks`.
  void setShuffleVisualState(bool enabled) {
    if (_shuffleSubject.value != enabled) {
      _shuffleSubject.add(enabled);
    }
    _broadcastState();
  }

  static bool _trackHasPlayableSource(NeodymTrack track) {
    if (!track.isOnline) {
      return track.uri.isNotEmpty || track.filePath.isNotEmpty;
    }
    if (track.filePath.isNotEmpty &&
        !kIsWeb &&
        File(track.filePath).existsSync()) {
      return true;
    }
    final parsed = Uri.tryParse(track.uri);
    return parsed != null &&
        (parsed.scheme == 'http' ||
            parsed.scheme == 'https' ||
            parsed.scheme == 'file' ||
            parsed.scheme == 'content');
  }

  bool _currentTrackLiked = false;
  bool _notifiedQueueComplete = false;
  final Map<int, _StreamPlaybackSpec> _streamSpecsByTrackId = {};
  final Map<int, String> _localNotifArtPaths = {};
  final Set<int> _extractingArtIds = {};
  bool _pauseWhenMuted = true;
  bool _resumeOnBluetoothConnect = false;
  bool _autoSkipOnError = true;
  bool _stopMusicOnTaskRemoval = false;
  bool _crossfadeEnabled = false;
  int _crossfadeSeconds = 4;
  bool _audioNormalization = false;
  double _loudnessTargetDb = -14.0;
  double _dspLoudnessBoost = 0.0;
  bool _wasBluetoothConnected = false;
  Timer? _crossfadeTimer;

  final List<NeodymTrack> _tracks = [];
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  final BehaviorSubject<NeodymTrack?> _currentTrackSubject =
      BehaviorSubject<NeodymTrack?>.seeded(null);
  final BehaviorSubject<bool> _shuffleSubject =
      BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<NeodymRepeatMode> _repeatSubject =
      BehaviorSubject<NeodymRepeatMode>.seeded(NeodymRepeatMode.off);
  final BehaviorSubject<AudioOutputRoute> _outputRouteSubject =
      BehaviorSubject<AudioOutputRoute>.seeded(AudioOutputRoute.defaultSpeaker);
  final BehaviorSubject<bool> _hiResDirectSubject =
      BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<double> _speedSubject =
      BehaviorSubject<double>.seeded(1.0);
  final BehaviorSubject<double> _pitchSubject =
      BehaviorSubject<double>.seeded(1.0);
  final BehaviorSubject<double> _volumeSubject =
      BehaviorSubject<double>.seeded(1.0);

  Stream<NeodymTrack?> get currentTrackStream => _currentTrackSubject.stream;
  NeodymTrack? get currentTrack => _currentTrackSubject.value;

  Stream<bool> get playingStream => _player.playingStream;
  bool get isPlaying => _player.playing;

  Stream<bool> get shuffleEnabledStream => _shuffleSubject.stream;
  bool get isShuffleEnabled => _shuffleSubject.value;

  Stream<NeodymRepeatMode> get repeatModeStream => _repeatSubject.stream;
  NeodymRepeatMode get currentRepeatMode => _repeatSubject.value;

  Stream<AudioOutputRoute> get outputRouteStream => _outputRouteSubject.stream;
  AudioOutputRoute get currentOutputRoute => _outputRouteSubject.value;

  Stream<bool> get hiResDirectModeStream => _hiResDirectSubject.stream;
  bool get isHiResDirectMode => _hiResDirectSubject.value;

  Stream<double> get playbackSpeedStream => _speedSubject.stream;
  double get playbackSpeed => _speedSubject.value;

  Stream<double> get playbackPitchStream => _pitchSubject.stream;
  double get playbackPitch => _pitchSubject.value;

  Stream<double> get volumeStream => _volumeSubject.stream;
  double get currentVolume => _volumeSubject.value;

  int? get androidAudioSessionId => _player.androidAudioSessionId;

  List<NeodymTrack> get activeQueue => List.unmodifiable(_tracks);
  int? get currentIndex => _tracks.isEmpty
      ? null
      : (_virtualQueueMode
            ? _logicalIndex
            : (_player.currentIndex ?? _logicalIndex));

  late final ValueStream<PositionData> _positionDataStream =
      Rx.combineLatest3<Duration, Duration, Duration?, PositionData>(
        _player.positionStream,
        _player.bufferedPositionStream,
        _player.durationStream,
        (position, bufferedPosition, duration) {
          if (position > Duration.zero) {
            _lastKnownPosition = position;
          }
          return PositionData(
            position: position,
            bufferedPosition: bufferedPosition,
            duration: duration ?? currentTrack?.duration ?? Duration.zero,
          );
        },
      ).shareValueSeeded(PositionData.zero);

  Stream<PositionData> get positionDataStream => _positionDataStream;

  Future<void> _init({required bool configureAudioSession}) async {
    if (configureAudioSession) {
      try {
        final session = await AudioSession.instance;
        await session.configure(
          AudioSessionConfiguration(
            avAudioSessionCategory: AVAudioSessionCategory.playback,
            avAudioSessionCategoryOptions:
                AVAudioSessionCategoryOptions.allowAirPlay |
                AVAudioSessionCategoryOptions.allowBluetoothA2dp,
            avAudioSessionMode: AVAudioSessionMode.defaultMode,
            avAudioSessionRouteSharingPolicy:
                AVAudioSessionRouteSharingPolicy.longFormAudio,
            avAudioSessionSetActiveOptions:
                AVAudioSessionSetActiveOptions.none,
            androidAudioAttributes: const AndroidAudioAttributes(
              contentType: AndroidAudioContentType.music,
              flags: AndroidAudioFlags.none,
              usage: AndroidAudioUsage.media,
            ),
            androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
            androidWillPauseWhenDucked: true,
          ),
        );

        _subscriptions.add(
          session.becomingNoisyEventStream.listen((_) {
            pause();
          }),
        );
        _subscriptions.add(
          session.interruptionEventStream.listen((event) {
            if (event.begin) {
              if (event.type == AudioInterruptionType.pause ||
                  event.type == AudioInterruptionType.unknown) {
                pause();
              }
            }
          }),
        );
        _subscriptions.add(
          session.devicesStream.listen(_handleDevicesUpdated),
        );
      } catch (_) {}
    }

    final sysVol = await AndroidAudioSystemBridge.getSystemVolume();
    if (sysVol != null) {
      _volumeSubject.add(sysVol.clamp(0.0, 1.0));
    }

    _subscriptions.add(
      _player.positionStream.listen((position) {
        if (position > Duration.zero) {
          _lastKnownPosition = position;
        }
      }),
    );

    _subscriptions.add(
      _player.playbackEventStream.listen(
        (_) {
          _broadcastState();
          if (_player.processingState == ProcessingState.completed) {
            if (_virtualQueueMode) {
              if (!_notifiedQueueComplete) {
                _notifiedQueueComplete = true;
                if (_repeatSubject.value == NeodymRepeatMode.one) {
                  unawaited(_replayCurrentVirtualTrack());
                } else if (_logicalIndex + 1 < _tracks.length) {
                  unawaited(skipToQueueItem(_logicalIndex + 1));
                } else if (_repeatSubject.value == NeodymRepeatMode.all &&
                    _tracks.isNotEmpty) {
                  unawaited(skipToQueueItem(0));
                } else {
                  onQueueCompleted?.call();
                }
              }
            } else if (!_player.hasNext && _player.loopMode == LoopMode.off) {
              if (!_notifiedQueueComplete) {
                _notifiedQueueComplete = true;
                onQueueCompleted?.call();
              }
            }
          } else if (_player.processingState == ProcessingState.ready) {
            _notifiedQueueComplete = false;
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          unawaited(_handlePlaybackError(error));
        },
      ),
    );
    _subscriptions.add(
      _player.playingStream.listen((_) => _broadcastState()),
    );
    _subscriptions.add(
      _player.currentIndexStream.listen(_handleIndexChanged),
    );
    _subscriptions.add(
      _player.durationStream.listen(_handleDurationChanged),
    );
    _subscriptions.add(
      _player.shuffleModeEnabledStream.listen((enabled) {
        if (!_virtualQueueMode) {
          _shuffleSubject.add(enabled);
          _broadcastState();
        }
      }),
    );
    _subscriptions.add(
      _player.loopModeStream.listen((mode) {
        if (!_virtualQueueMode) {
          _repeatSubject.add(_mapLoopModeToNeodym(mode));
          _broadcastState();
        }
      }),
    );
  }

  /// Syncs liked state with media notification / lockscreen Like control.
  void setCurrentTrackLiked(bool liked) {
    if (_currentTrackLiked == liked) return;
    _currentTrackLiked = liked;
    _broadcastState();
  }

  /// Sets playback tempo (0.5x – 2.0x).
  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.0);
    _speedSubject.add(clamped);
    try {
      await _player.setSpeed(clamped);
    } catch (_) {}
    _broadcastState();
  }

  /// Sets playback pitch multiplier (0.5x – 2.0x).
  Future<void> setPlaybackPitch(double pitch) async {
    final clamped = pitch.clamp(0.5, 2.0);
    _pitchSubject.add(clamped);
    try {
      await _player.setPitch(clamped);
    } catch (_) {}
  }

  /// Adjusts media volume (native Android STREAM_MUSIC + player volume fallback).
  Future<void> setMediaVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    _volumeSubject.add(clamped);
    if (!kIsWeb && Platform.isAndroid) {
      await AndroidAudioSystemBridge.setSystemVolume(clamped);
    } else {
      try {
        await _player.setVolume(clamped);
      } catch (_) {}
    }
    if (_pauseWhenMuted && clamped <= 0.005 && _player.playing) {
      await pause();
    }
  }

  /// Applies Player & Audio runtime settings (Skip Silence, Loudness
  /// Normalization, Mute-Pause, Bluetooth Auto-Resume, Auto-skip on Error,
  /// Task Removal stop, Crossfade, and Varispeed).
  Future<void> applyPlayerPreferences({
    required bool skipSilence,
    required bool audioNormalization,
    required double loudnessTargetDb,
    required bool pauseWhenMuted,
    required bool resumeOnBluetoothConnect,
    required bool autoSkipOnError,
    bool stopMusicOnTaskRemoval = false,
    bool crossfadeEnabled = false,
    int crossfadeSeconds = 4,
    bool enableVarispeed = true,
  }) async {
    _pauseWhenMuted = pauseWhenMuted;
    _resumeOnBluetoothConnect = resumeOnBluetoothConnect;
    _autoSkipOnError = autoSkipOnError;
    _stopMusicOnTaskRemoval = stopMusicOnTaskRemoval;
    _crossfadeEnabled = crossfadeEnabled;
    _crossfadeSeconds = crossfadeSeconds.clamp(1, 12);

    if (!enableVarispeed) {
      if (_speedSubject.value != 1.0) {
        await setPlaybackSpeed(1.0);
      }
      if (_pitchSubject.value != 1.0) {
        await setPlaybackPitch(1.0);
      }
    }

    _audioNormalization = audioNormalization;
    _loudnessTargetDb = loudnessTargetDb;

    try {
      await _player.setSkipSilenceEnabled(skipSilence);
    } catch (_) {}

    await _syncLoudnessEnhancer();
  }

  Future<void> _syncLoudnessEnhancer() async {
    final loudness = _loudnessEnhancer;
    if (loudness == null) return;
    try {
      if (isHiResDirectMode) {
        await loudness.setEnabled(false);
        await loudness.setTargetGain(0.0);
        return;
      }
      final normGain = _audioNormalization
          ? ((_loudnessTargetDb + 18.0) * 0.65).clamp(0.0, 8.0)
          : 0.0;
      final combinedGain = (normGain + _dspLoudnessBoost).clamp(0.0, 8.4);
      await loudness.setEnabled(combinedGain > 0.02);
      await loudness.setTargetGain(combinedGain);
    } catch (_) {}
  }

  /// Seeks relative to current playback position (used by Progressive Seek +/-5s).
  Future<void> seekRelative(Duration delta) async {
    final total = _player.duration ?? currentTrack?.duration ?? Duration.zero;
    final rawMs = _player.position.inMilliseconds + delta.inMilliseconds;
    final clampedMs = total > Duration.zero
        ? rawMs.clamp(0, total.inMilliseconds)
        : rawMs.clamp(0, 86400000);
    await seek(Duration(milliseconds: clampedMs));
  }

  /// Refreshes current volume from OS media stream before opening options sheet.
  Future<double> syncSystemVolume() async {
    final sysVol = await AndroidAudioSystemBridge.getSystemVolume();
    if (sysVol != null) {
      _volumeSubject.add(sysVol.clamp(0.0, 1.0));
      return sysVol.clamp(0.0, 1.0);
    }
    return _volumeSubject.value;
  }

  /// Launches Android's built-in System Equalizer control panel.
  Future<bool> openSystemEqualizer() {
    return AndroidAudioSystemBridge.openSystemEqualizer(
      audioSessionId: _player.androidAudioSessionId,
    );
  }

  void _handleDevicesUpdated(Set<AudioDevice> devices) {
    final outputs = devices.where((d) => d.isOutput).toList();
    if (outputs.isEmpty) {
      _outputRouteSubject.add(AudioOutputRoute.defaultSpeaker);
      return;
    }

    for (final d in outputs) {
      final typeName = d.type.name.toLowerCase();
      if (typeName.contains('usb')) {
        _outputRouteSubject.add(
          AudioOutputRoute(
            label: d.name.isNotEmpty ? 'USB DAC • ${d.name}' : 'External USB DAC',
            isExternalDacOrHiRes: true,
          ),
        );
        return;
      }
    }

    for (final d in outputs) {
      final typeName = d.type.name.toLowerCase();
      if (typeName.contains('bluetootha2dp') ||
          typeName.contains('bluetoothle')) {
        if (_resumeOnBluetoothConnect &&
            !_wasBluetoothConnected &&
            currentTrack != null &&
            !_player.playing) {
          play();
        }
        _wasBluetoothConnected = true;
        _outputRouteSubject.add(
          AudioOutputRoute(
            label: d.name.isNotEmpty ? 'Hi-Res BT • ${d.name}' : 'Hi-Res Bluetooth',
            isExternalDacOrHiRes: true,
          ),
        );
        return;
      }
    }
    _wasBluetoothConnected = false;

    for (final d in outputs) {
      final typeName = d.type.name.toLowerCase();
      if (typeName.contains('wired') || typeName.contains('line')) {
        _outputRouteSubject.add(
          const AudioOutputRoute(
            label: 'Wired Hi-Fi Output',
            isExternalDacOrHiRes: true,
          ),
        );
        return;
      }
    }

    _outputRouteSubject.add(AudioOutputRoute.defaultSpeaker);
  }

  /// Applies Equalizer bands & DSP effects, or cleanly bypasses all DSP
  /// when [hiResDirectMode] is active to preserve bit-perfect purity.
  Future<void> applyDspSettings({
    required bool hiResDirectMode,
    required List<double> eqBandGains,
    required double bassBoost,
    required double reverb,
    required double virtualizer,
  }) async {
    _hiResDirectSubject.add(hiResDirectMode);

    final eq = _equalizer;
    final loudness = _loudnessEnhancer;
    if (eq == null && loudness == null) return;

    try {
      if (hiResDirectMode) {
        await eq?.setEnabled(false);
        await loudness?.setEnabled(false);
        await loudness?.setTargetGain(0.0);
        return;
      }

      if (eq != null) {
        final hasActiveCurve =
            eqBandGains.any((g) => g.abs() > 0.1) ||
            bassBoost > 0.05 ||
            virtualizer > 0.05 ||
            reverb > 0.05;
        await eq.setEnabled(hasActiveCurve);

        if (hasActiveCurve) {
          final params = await eq.parameters;
          final bands = params.bands;
          final minDb = params.minDecibels;
          final maxDb = params.maxDecibels;

          for (var i = 0; i < bands.length; i++) {
            final mappedIdx = bands.length == eqBandGains.length
                ? i
                : ((i / bands.length) * eqBandGains.length).floor().clamp(
                    0,
                    eqBandGains.length - 1,
                  );
            var targetDb = eqBandGains[mappedIdx];
            if (i == 0) {
              targetDb += bassBoost * 5.5;
            } else if (i == 1) {
              targetDb += bassBoost * 2.5;
            } else if (i == bands.length - 1) {
              targetDb += virtualizer * 3.0;
            }
            await bands[i].setGain(targetDb.clamp(minDb, maxDb));
          }
        }
      }

      _dspLoudnessBoost = (bassBoost * 0.25 + virtualizer * 0.15).clamp(
        0.0,
        0.4,
      );
      await _syncLoudnessEnhancer();
    } catch (_) {}
  }

  /// Registers full resolved stream playback metadata (headers, content type,
  /// total byte length, and bounded chunked-range flag) for an online track.
  void registerResolvedStream(int trackId, ResolvedAudioStream resolved) {
    _streamSpecsByTrackId[trackId] = _StreamPlaybackSpec(
      headers: resolved.headers.isNotEmpty
          ? resolved.headers
          : kStandardBrowserAudioHeaders,
      totalBytes: resolved.totalBytes,
      contentType: resolved.contentType,
      requiresChunkedRange: resolved.requiresChunkedRange,
      isPreviewFallback: resolved.isPreviewFallback,
    );
  }

  /// Registers HTTP headers (e.g. standard browser User-Agent) for a stream track.
  void registerStreamHeaders(int trackId, Map<String, String> headers) {
    if (headers.isEmpty) {
      _streamSpecsByTrackId.remove(trackId);
    } else {
      final prev = _streamSpecsByTrackId[trackId];
      _streamSpecsByTrackId[trackId] = _StreamPlaybackSpec(
        headers: headers,
        totalBytes: prev?.totalBytes ?? 0,
        contentType: prev?.contentType ?? 'audio/mp4',
        requiresChunkedRange: prev?.requiresChunkedRange ?? false,
        isPreviewFallback: prev?.isPreviewFallback ?? false,
      );
    }
  }

  File? _streamCacheFileForTrack(NeodymTrack track) {
    final dir = _streamCacheDir;
    if (dir == null) return null;
    final rawKey = (track.sourceId != null && track.sourceId!.isNotEmpty)
        ? track.sourceId!
        : 'track_${track.id}';
    final safeId = rawKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File(p.join(dir.path, '$safeId.audio'));
  }

  /// Deletes any partial or cached `LockCachingAudioSource` files for [track]
  /// before attempting mid-track stream recovery with a fresh URL.
  Future<void> purgeStreamCacheForTrack(NeodymTrack track) async {
    final baseFile = _streamCacheFileForTrack(track);
    if (baseFile == null) return;
    for (final candidate in [
      baseFile,
      File('${baseFile.path}.part'),
      File('${baseFile.path}.mime'),
    ]) {
      try {
        if (candidate.existsSync()) {
          await candidate.delete();
        }
      } catch (_) {}
    }
  }

  MediaItem _buildNotificationMediaItem(NeodymTrack track) {
    var base = track.toMediaItem();
    final cachedLocalArt = _localNotifArtPaths[track.id];
    if (cachedLocalArt != null && cachedLocalArt.isNotEmpty) {
      base = base.copyWith(artUri: Uri.file(cachedLocalArt));
    }
    return base;
  }

  Future<void> _ensureLocalNotificationArtwork(NeodymTrack track) async {
    if (track.isOnline || track.id <= 0 || kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    if (_localNotifArtPaths.containsKey(track.id) ||
        _extractingArtIds.contains(track.id)) {
      return;
    }

    _extractingArtIds.add(track.id);
    try {
      final bytes = await OnAudioQuery().queryArtwork(
        track.id,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: 512,
      );
      if (bytes == null || bytes.isEmpty) return;

      final tempRoot = await getTemporaryDirectory();
      final artDir = Directory(p.join(tempRoot.path, 'neodym_notif_art'));
      if (!artDir.existsSync()) {
        await artDir.create(recursive: true);
      }
      final artFile = File(p.join(artDir.path, 'art_${track.id}.jpg'));
      await artFile.writeAsBytes(bytes, flush: true);
      _localNotifArtPaths[track.id] = artFile.path;

      if (_currentTrackSubject.value?.id == track.id) {
        mediaItem.add(_buildNotificationMediaItem(track));
      }
    } catch (_) {
      // Optional artwork enhancement; notification still works without cover.
    } finally {
      _extractingArtIds.remove(track.id);
    }
  }

  AudioSource _buildAudioSource(NeodymTrack track) {
    final media = _buildNotificationMediaItem(track);

    // 1. Always prefer a verified local/offline file on disk (zero network,
    //    instant Airplane Mode playback) unless using an Android content:// URI.
    if (track.filePath.isNotEmpty &&
        !kIsWeb &&
        !track.uri.startsWith('content://') &&
        File(track.filePath).existsSync()) {
      return AudioSource.file(track.filePath, tag: media);
    }

    if (track.uri.isNotEmpty) {
      final parsed = Uri.tryParse(track.uri);
      if (parsed != null && parsed.hasScheme) {
        if (parsed.scheme == 'http' || parsed.scheme == 'https') {
          final spec = _streamSpecsByTrackId[track.id];
          final effectiveHeaders = <String, String>{
            ...kStandardBrowserAudioHeaders,
            if (spec != null && spec.headers.isNotEmpty) ...spec.headers,
          };

          final useChunkedProxy =
              !kIsWeb &&
              !Platform.environment.containsKey('FLUTTER_TEST') &&
              spec != null &&
              spec.requiresChunkedRange &&
              spec.totalBytes > 0;

          if (useChunkedProxy) {
            return NeodymChunkedRangeAudioSource(
              uri: parsed,
              totalBytes: spec.totalBytes,
              contentType: spec.contentType,
              headers: effectiveHeaders,
              tag: media,
            );
          }

          // Pure incremental memory-buffered streaming (AndroidLoadControl 25s-90s).
          // Never auto-downloads full files to disk during normal streaming/playlists.
          return AudioSource.uri(
            parsed,
            headers: effectiveHeaders,
            tag: media,
          );
        }
        return AudioSource.uri(parsed, tag: media);
      }
    }
    return AudioSource.file(track.filePath, tag: media);
  }

  /// Replaces the playback queue and starts playing at [initialIndex], enforcing
  /// an 8-second load timeout and clean error rollback so the player never
  /// freezes or shows a stuck Play/Pause state on failed streams.
  ///
  /// When [tracks] contains unresolved online tracks (e.g. a 35-track imported
  /// Spotify/Apple Music playlist where only [initialIndex] is resolved upfront),
  /// all [tracks] are immediately published into [activeQueue] & [queue], while
  /// ExoPlayer loads ONLY the active track on demand (zero mass-downloading).
  Future<void> setQueueAndPlay(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    if (tracks.isEmpty) return;
    _notifiedQueueComplete = false;
    _lastKnownPosition = Duration.zero;

    final clampedIndex = initialIndex.clamp(0, tracks.length - 1);
    final prevTracks = List<NeodymTrack>.from(_tracks);
    final prevQueue = List<MediaItem>.from(queue.value);
    final prevTrack = _currentTrackSubject.value;
    final prevMedia = mediaItem.value;
    final prevVirtual = _virtualQueueMode;
    final prevLogicalIdx = _logicalIndex;

    final mediaItems = tracks.map(_buildNotificationMediaItem).toList();
    final activeTrack = tracks[clampedIndex];
    final allDirectlyPlayable = tracks.every(_trackHasPlayableSource);
    _recoveredOnceTrackIds.remove(activeTrack.id);

    _tracks
      ..clear()
      ..addAll(tracks);
    _virtualQueueMode = !allDirectlyPlayable;
    _logicalIndex = clampedIndex;
    _virtualSwitchGen++;
    queue.add(mediaItems);
    _currentTrackSubject.add(activeTrack);
    mediaItem.add(mediaItems[clampedIndex]);

    try {
      if (_virtualQueueMode) {
        await _player
            .setAudioSources(
              [_buildAudioSource(activeTrack)],
              initialIndex: 0,
              initialPosition: Duration.zero,
            )
            .timeout(const Duration(seconds: 8));
      } else {
        final sources = tracks.map(_buildAudioSource).toList();
        await _player
            .setAudioSources(
              sources,
              initialIndex: clampedIndex,
              initialPosition: Duration.zero,
            )
            .timeout(const Duration(seconds: 8));
      }
    } catch (_) {
      // Cleanly abort stuck load and roll back broken UI state
      try {
        await _player.stop();
      } catch (_) {}
      _tracks
        ..clear()
        ..addAll(prevTracks);
      _virtualQueueMode = prevVirtual;
      _logicalIndex = prevLogicalIdx;
      queue.add(prevQueue);
      _currentTrackSubject.add(prevTrack);
      if (prevMedia != null) {
        mediaItem.add(prevMedia);
      }
      _broadcastState();
      rethrow;
    }

    unawaited(_ensureLocalNotificationArtwork(activeTrack));

    if (autoPlay) {
      // Do not await _player.play(): in just_audio, play() resolves only when
      // playback pauses, stops, or finishes.
      unawaited(play());
    }
    _broadcastState();
  }

  void updateCurrentTrackMetadata(NeodymTrack enriched) {
    final current = _currentTrackSubject.value;
    if (current != null && current.id == enriched.id) {
      _currentTrackSubject.add(enriched);
      mediaItem.add(_buildNotificationMediaItem(enriched));
    }
    final idx = _tracks.indexWhere((t) => t.id == enriched.id);
    if (idx != -1) {
      _tracks[idx] = enriched;
    }
  }

  /// Replaces the active track's resolved audio source in-place and resumes
  /// playback cleanly at [position] (used by 1x mid-track stream auto-recovery).
  Future<void> reloadCurrentTrackAtPosition(
    NeodymTrack refreshedTrack,
    Duration position,
  ) async {
    final idx = _tracks.indexWhere((t) => t.id == refreshedTrack.id);
    if (idx == -1) {
      await setQueueAndPlay([refreshedTrack], autoPlay: false);
      if (position > Duration.zero) {
        await _player.seek(position);
      }
      unawaited(play());
      return;
    }

    _tracks[idx] = refreshedTrack;
    final updatedItem = _buildNotificationMediaItem(refreshedTrack);
    final updatedQueue = List<MediaItem>.from(queue.value);
    if (idx < updatedQueue.length) {
      updatedQueue[idx] = updatedItem;
    }
    queue.add(updatedQueue);
    _currentTrackSubject.add(refreshedTrack);
    mediaItem.add(updatedItem);

    if (_virtualQueueMode) {
      _logicalIndex = idx;
      await _player
          .setAudioSources(
            [_buildAudioSource(refreshedTrack)],
            initialIndex: 0,
            initialPosition: position,
          )
          .timeout(const Duration(seconds: 10));
    } else {
      final sources = _tracks.map(_buildAudioSource).toList();
      await _player
          .setAudioSources(
            sources,
            initialIndex: idx,
            initialPosition: position,
          )
          .timeout(const Duration(seconds: 10));
    }
    unawaited(play());
    _broadcastState();
  }

  Future<void> _replayCurrentVirtualTrack() async {
    _notifiedQueueComplete = false;
    try {
      await _player.seek(Duration.zero);
      unawaited(_player.play());
      _broadcastState();
    } catch (_) {}
  }

  Future<void> _activateVirtualQueueIndex(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final gen = ++_virtualSwitchGen;
    _notifiedQueueComplete = false;
    _lastKnownPosition = Duration.zero;
    _logicalIndex = index;

    var target = _tracks[index];
    final initialItem = _buildNotificationMediaItem(target);
    _currentTrackSubject.add(target);
    mediaItem.add(initialItem);
    _broadcastState();

    try {
      await _player.stop();
    } catch (_) {}
    if (gen != _virtualSwitchGen) return;

    if (!_trackHasPlayableSource(target)) {
      if (onResolveOnlineTrack == null) return;
      final resolved = await onResolveOnlineTrack!(target);
      if (gen != _virtualSwitchGen) return;
      if (resolved == null) {
        if (_autoSkipOnError && _tracks.length > 1 && index + 1 < _tracks.length) {
          await _activateVirtualQueueIndex(index + 1);
        }
        return;
      }
      target = resolved;
      _tracks[index] = target;
      final updatedItem = _buildNotificationMediaItem(target);
      final updatedQueue = List<MediaItem>.from(queue.value);
      if (index < updatedQueue.length) {
        updatedQueue[index] = updatedItem;
        queue.add(updatedQueue);
      }
      _currentTrackSubject.add(target);
      mediaItem.add(updatedItem);
    }

    _recoveredOnceTrackIds.remove(target.id);
    try {
      await _player
          .setAudioSources(
            [_buildAudioSource(target)],
            initialIndex: 0,
            initialPosition: Duration.zero,
          )
          .timeout(const Duration(seconds: 8));
      if (gen != _virtualSwitchGen) return;
      unawaited(_ensureLocalNotificationArtwork(target));
      unawaited(_player.play());
      if (_crossfadeEnabled) {
        _triggerCrossfadeRamp();
      }
      _broadcastState();
    } catch (_) {
      if (gen != _virtualSwitchGen) return;
      if (_autoSkipOnError && _tracks.length > 1 && index + 1 < _tracks.length) {
        await _activateVirtualQueueIndex(index + 1);
      } else {
        _broadcastState();
      }
    }
  }

  Future<void> _handlePlaybackError(Object error) async {
    final active = _currentTrackSubject.value;
    final dur = _player.duration ?? active?.duration ?? Duration.zero;
    final pos = _player.position > Duration.zero
        ? _player.position
        : _lastKnownPosition;
    final canRecoverOnline =
        active != null &&
        active.isOnline &&
        !active.isDownloadedOffline &&
        onRecoverOnlineStream != null &&
        !_isRecovering &&
        !_recoveredOnceTrackIds.contains(active.id) &&
        (dur <= Duration.zero || pos < dur - const Duration(seconds: 3));

    if (canRecoverOnline) {
      _isRecovering = true;
      _recoveredOnceTrackIds.add(active.id);
      try {
        await purgeStreamCacheForTrack(active);
        final recovered = await onRecoverOnlineStream!(active, pos);
        if (recovered) {
          return;
        }
      } catch (_) {
        // Fall through to auto-skip if configured.
      } finally {
        _isRecovering = false;
      }
    }

    if (_autoSkipOnError && _tracks.length > 1) {
      await skipToNext();
    }
  }

  Future<void> playNext(NeodymTrack track) async {
    if (_tracks.isEmpty) {
      await setQueueAndPlay([track]);
      return;
    }

    final baseIdx = _virtualQueueMode
        ? _logicalIndex
        : (_player.currentIndex ?? 0);
    final insertIndex = (baseIdx + 1).clamp(0, _tracks.length);

    _tracks.insert(insertIndex, track);
    final updatedQueue = List<MediaItem>.from(queue.value)
      ..insert(insertIndex, _buildNotificationMediaItem(track));
    queue.add(updatedQueue);

    if (!_virtualQueueMode) {
      if (_trackHasPlayableSource(track)) {
        await _player.insertAudioSource(insertIndex, _buildAudioSource(track));
      } else {
        _virtualQueueMode = true;
        _logicalIndex = baseIdx;
      }
    }
    _broadcastState();
  }

  /// Appends a track to the end of the active queue without interrupting
  /// current playback (supports both resolved tracks and lazy online items).
  Future<void> appendTrackToQueue(NeodymTrack track) async {
    if (_tracks.isEmpty) {
      await setQueueAndPlay([track]);
      return;
    }
    try {
      _tracks.add(track);
      final updatedQueue = List<MediaItem>.from(queue.value)
        ..add(_buildNotificationMediaItem(track));
      queue.add(updatedQueue);
      if (!_virtualQueueMode) {
        if (_trackHasPlayableSource(track)) {
          await _player.addAudioSource(_buildAudioSource(track));
        } else {
          _virtualQueueMode = true;
          _logicalIndex = (_player.currentIndex ?? 0).clamp(
            0,
            _tracks.length - 1,
          );
        }
      }
      _broadcastState();
    } catch (_) {}
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> toggleShuffle() async {
    final target = !_shuffleSubject.value;
    await setShuffleMode(
      target ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    );
  }

  Future<void> cycleRepeatMode() async {
    final nextMode = switch (_repeatSubject.value) {
      NeodymRepeatMode.off => AudioServiceRepeatMode.all,
      NeodymRepeatMode.all => AudioServiceRepeatMode.one,
      NeodymRepeatMode.one => AudioServiceRepeatMode.none,
    };
    await setRepeatMode(nextMode);
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (name == 'toggle_like') {
      final track = _currentTrackSubject.value;
      if (track != null && onNotificationLikeToggle != null) {
        await onNotificationLikeToggle!(track);
      }
      return null;
    }
    return super.customAction(name, extras);
  }

  @override
  Future<void> play() async {
    if (_player.processingState == ProcessingState.completed) {
      if (_virtualQueueMode) {
        await _player.seek(Duration.zero);
      } else {
        await _player.seek(Duration.zero, index: 0);
      }
    } else if (_player.processingState == ProcessingState.idle &&
        _tracks.isNotEmpty) {
      // Recover cleanly if ExoPlayer entered idle after a transient network drop
      final resumeIdx =
          (_virtualQueueMode ? _logicalIndex : (_player.currentIndex ?? 0))
              .clamp(0, _tracks.length - 1);
      final resumePos = _player.position > Duration.zero
          ? _player.position
          : _lastKnownPosition;
      try {
        if (_virtualQueueMode) {
          await _player
              .setAudioSources(
                [_buildAudioSource(_tracks[resumeIdx])],
                initialIndex: 0,
                initialPosition: resumePos,
              )
              .timeout(const Duration(seconds: 8));
        } else {
          final sources = _tracks.map(_buildAudioSource).toList();
          await _player
              .setAudioSources(
                sources,
                initialIndex: resumeIdx,
                initialPosition: resumePos,
              )
              .timeout(const Duration(seconds: 8));
        }
      } catch (_) {
        final active = _tracks[resumeIdx];
        if (active.isOnline &&
            !active.isDownloadedOffline &&
            onRecoverOnlineStream != null &&
            !_isRecovering) {
          _isRecovering = true;
          try {
            await purgeStreamCacheForTrack(active);
            final recovered = await onRecoverOnlineStream!(active, resumePos);
            if (recovered) return;
          } catch (_) {
          } finally {
            _isRecovering = false;
          }
        }
        _broadcastState();
        return;
      }
    }
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    if (_virtualQueueMode) {
      await _activateVirtualQueueIndex(index);
      return;
    }
    await _player.seek(Duration.zero, index: index);
    if (!_player.playing) {
      unawaited(_player.play());
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_virtualQueueMode) {
      if (_tracks.isEmpty) return;
      final nextIdx = (_logicalIndex + 1 < _tracks.length)
          ? _logicalIndex + 1
          : 0;
      await _activateVirtualQueueIndex(nextIdx);
      return;
    }
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (_tracks.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
    }
    if (!_player.playing && _tracks.isNotEmpty) {
      unawaited(_player.play());
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
      return;
    }
    if (_virtualQueueMode) {
      if (_tracks.isEmpty) return;
      final prevIdx = _logicalIndex > 0
          ? _logicalIndex - 1
          : _tracks.length - 1;
      await _activateVirtualQueueIndex(prevIdx);
      return;
    }
    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else if (_tracks.isNotEmpty) {
      await _player.seek(Duration.zero, index: _tracks.length - 1);
    }
    if (!_player.playing && _tracks.isNotEmpty) {
      unawaited(_player.play());
    }
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode != AudioServiceShuffleMode.none;
    if (_virtualQueueMode) {
      if (enabled && _tracks.length > 1) {
        final safeIdx = _logicalIndex.clamp(0, _tracks.length - 1);
        final current = _tracks[safeIdx];
        final rest = <NeodymTrack>[
          for (var i = 0; i < _tracks.length; i++)
            if (i != safeIdx) _tracks[i],
        ]..shuffle(math.Random());
        _tracks
          ..clear()
          ..add(current)
          ..addAll(rest);
        _logicalIndex = 0;
        queue.add(_tracks.map(_buildNotificationMediaItem).toList());
      }
      _shuffleSubject.add(enabled);
      _broadcastState();
      return;
    }
    if (enabled) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(enabled);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    if (_virtualQueueMode) {
      final mapped = switch (repeatMode) {
        AudioServiceRepeatMode.none => NeodymRepeatMode.off,
        AudioServiceRepeatMode.one => NeodymRepeatMode.one,
        AudioServiceRepeatMode.all ||
        AudioServiceRepeatMode.group => NeodymRepeatMode.all,
      };
      _repeatSubject.add(mapped);
      await _player.setLoopMode(
        repeatMode == AudioServiceRepeatMode.one ? LoopMode.one : LoopMode.off,
      );
      _broadcastState();
      return;
    }
    final loopMode = switch (repeatMode) {
      AudioServiceRepeatMode.none => LoopMode.off,
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => LoopMode.all,
    };
    await _player.setLoopMode(loopMode);
  }

  @override
  Future<void> onTaskRemoved() async {
    if (_stopMusicOnTaskRemoval) {
      await stop();
    } else {
      await super.onTaskRemoved();
    }
  }

  @override
  Future<void> stop() async {
    _crossfadeTimer?.cancel();
    await _player.stop();
    await super.stop();
  }

  Future<void> disposeHandler() async {
    _crossfadeTimer?.cancel();
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    await _currentTrackSubject.close();
    await _shuffleSubject.close();
    await _repeatSubject.close();
    await _outputRouteSubject.close();
    await _hiResDirectSubject.close();
    await _speedSubject.close();
    await _pitchSubject.close();
    await _volumeSubject.close();
    await _player.dispose();
  }

  void _triggerCrossfadeRamp() {
    if (!_crossfadeEnabled) return;
    _crossfadeTimer?.cancel();
    var step = 1;
    const totalSteps = 5;
    final stepMs = ((_crossfadeSeconds * 200) ~/ totalSteps).clamp(40, 350);
    try {
      _player.setVolume(0.25);
    } catch (_) {}
    _crossfadeTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
      step++;
      final factor = (0.25 + (0.75 * (step / totalSteps))).clamp(0.25, 1.0);
      try {
        _player.setVolume(factor);
      } catch (_) {}
      if (step >= totalSteps) {
        timer.cancel();
      }
    });
  }

  void _handleIndexChanged(int? index) {
    if (_virtualQueueMode) return;
    if (index == null || index < 0 || index >= _tracks.length) {
      return;
    }
    _logicalIndex = index;
    _lastKnownPosition = Duration.zero;
    final track = _tracks[index];
    _currentTrackSubject.add(track);
    if (index < queue.value.length) {
      mediaItem.add(queue.value[index]);
    } else {
      mediaItem.add(_buildNotificationMediaItem(track));
    }
    unawaited(_ensureLocalNotificationArtwork(track));
    if (_crossfadeEnabled && _player.playing) {
      _triggerCrossfadeRamp();
    }
    _broadcastState();
  }

  void _handleDurationChanged(Duration? duration) {
    if (duration == null) return;
    final current = mediaItem.value;
    if (current != null && current.duration != duration) {
      mediaItem.add(current.copyWith(duration: duration));
    }
  }

  void _broadcastState() {
    final playing = _player.playing;
    final likeControl = MediaControl.custom(
      androidIcon: _currentTrackLiked
          ? 'drawable/ic_stat_favorite'
          : 'drawable/ic_stat_favorite_border',
      label: _currentTrackLiked ? 'Unlike' : 'Like',
      name: 'toggle_like',
    );

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          likeControl,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.setShuffleMode,
          MediaAction.setRepeatMode,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: _mapProcessingState(_player.processingState),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: currentIndex,
        shuffleMode: _shuffleSubject.value
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: switch (_repeatSubject.value) {
          NeodymRepeatMode.off => AudioServiceRepeatMode.none,
          NeodymRepeatMode.one => AudioServiceRepeatMode.one,
          NeodymRepeatMode.all => AudioServiceRepeatMode.all,
        },
      ),
    );
  }

  AudioProcessingState _mapProcessingState(ProcessingState state) {
    return switch (state) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
  }

  NeodymRepeatMode _mapLoopModeToNeodym(LoopMode mode) {
    return switch (mode) {
      LoopMode.off => NeodymRepeatMode.off,
      LoopMode.one => NeodymRepeatMode.one,
      LoopMode.all => NeodymRepeatMode.all,
    };
  }
}
