import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Named isolate ports connecting the main Neodym isolate and the overlay isolate.
abstract final class NeodymIslandPorts {
  static const String main = 'neodym_island_main_port';
  static const String overlay = 'neodym_island_overlay_port';
}

/// Logical dimensions (dp) for the Home Screen Dynamic Island capsule.
abstract final class NeodymIslandSizes {
  static const int collapsedWidthDp = 252;
  static const int collapsedHeightDp = 52;
  static const int expandedWidthDp = 336;
  static const int expandedHeightDp = 152;
}

/// Manages the system-level floating Dynamic Island overlay shown at the top
/// of the phone Home Screen when Neodym moves to background (`AppLifecycleState.paused`)
/// while music is playing, and automatically hides it on `AppLifecycleState.resumed`
/// so it never overlaps with the in-app Dynamic Island.
class DynamicIslandOverlayService with WidgetsBindingObserver {
  DynamicIslandOverlayService({
    required this.audioHandler,
    required this.themeController,
  });

  static DynamicIslandOverlayService? instance;
  static const _kPromptShown = 'neodym_island_overlay_prompt_v1';

  final NeodymAudioHandler audioHandler;
  final NeodymThemeController themeController;

  /// Fires once when music plays and overlay permission has not yet been granted.
  final ValueNotifier<bool> permissionPromptNotifier = ValueNotifier<bool>(
    false,
  );

  final List<StreamSubscription<dynamic>> _subs = [];
  ReceivePort? _port;
  bool _started = false;
  bool _inBackground = false;
  bool _overlayShown = false;
  bool _syncing = false;
  bool _requestingPermission = false;
  bool _promptChecked = false;

  int? _artTrackId;
  String? _artBase64;

  static bool get isSupported =>
      !kIsWeb &&
      Platform.isAndroid &&
      !Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> start() async {
    if (_started || !isSupported) return;
    _started = true;
    instance = this;
    WidgetsBinding.instance.addObserver(this);

    final port = ReceivePort();
    _port = port;
    IsolateNameServer.removePortNameMapping(NeodymIslandPorts.main);
    IsolateNameServer.registerPortWithName(
      port.sendPort,
      NeodymIslandPorts.main,
    );
    port.listen(_handleOverlayCommand);

    _subs.add(
      FlutterOverlayWindow.overlayListener.listen(_handleOverlayCommand),
    );
    _subs.add(
      audioHandler.currentTrackStream.listen((_) => _onPlaybackChanged()),
    );
    _subs.add(
      audioHandler.playingStream.listen((playing) {
        if (playing) unawaited(_maybeTriggerPermissionPrompt());
        _onPlaybackChanged();
      }),
    );
    themeController.dynamicIslandNotifier.addListener(_onIslandSettingChanged);
    themeController.paletteNotifier.addListener(_onPaletteChanged);

    // Ensure no leftover overlay from a previous session overlaps foreground UI
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.closeOverlay();
      }
    } catch (_) {}
  }

  Future<bool> isPermissionGranted() async {
    if (!isSupported) return false;
    try {
      return await FlutterOverlayWindow.isPermissionGranted();
    } catch (_) {
      return false;
    }
  }

  /// Opens Android's "Display over other apps" permission screen if needed.
  Future<bool> requestPermission() async {
    if (!isSupported || _requestingPermission) return false;
    _requestingPermission = true;
    try {
      if (await FlutterOverlayWindow.isPermissionGranted()) return true;
      return (await FlutterOverlayWindow.requestPermission()) ?? false;
    } catch (_) {
      return false;
    } finally {
      _requestingPermission = false;
    }
  }

  void dismissPrompt() {
    permissionPromptNotifier.value = false;
  }

  void _onIslandSettingChanged() {
    final enabled = themeController.dynamicIslandNotifier.value;
    if (enabled) {
      if (!_inBackground) {
        unawaited(requestPermission());
      }
    } else {
      unawaited(_hideOverlay());
    }
  }

  void _onPaletteChanged() {
    if (_overlayShown && audioHandler.currentTrack != null) {
      unawaited(_pushState(audioHandler.currentTrack!));
    }
  }

  Future<void> _maybeTriggerPermissionPrompt() async {
    if (_promptChecked || !themeController.dynamicIslandNotifier.value) return;
    _promptChecked = true;
    if (await isPermissionGranted()) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kPromptShown) ?? false) return;
      await prefs.setBool(_kPromptShown, true);
    } catch (_) {}
    permissionPromptNotifier.value = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        if (!_inBackground) {
          _inBackground = true;
          unawaited(_syncOverlay());
        }
      case AppLifecycleState.resumed:
        _inBackground = false;
        unawaited(_hideOverlay());
      case AppLifecycleState.detached:
        _inBackground = false;
        unawaited(_hideOverlay());
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _onPlaybackChanged() {
    if (!_inBackground) return;
    unawaited(_syncOverlay());
  }

  Future<void> _syncOverlay() async {
    if (_syncing || !isSupported) return;
    _syncing = true;
    try {
      final track = audioHandler.currentTrack;
      if (!_inBackground ||
          track == null ||
          !themeController.dynamicIslandNotifier.value) {
        await _hideOverlay();
        return;
      }

      if (!_overlayShown && !audioHandler.isPlaying) {
        return;
      }
      if (!await isPermissionGranted()) {
        return;
      }

      if (!_overlayShown) {
        final views = WidgetsBinding.instance.platformDispatcher.views;
        final dpr = views.isNotEmpty ? views.first.devicePixelRatio : 2.75;
        await FlutterOverlayWindow.showOverlay(
          width: (NeodymIslandSizes.collapsedWidthDp * dpr).round(),
          height: (NeodymIslandSizes.collapsedHeightDp * dpr).round(),
          alignment: OverlayAlignment.topCenter,
          flag: OverlayFlag.defaultFlag,
          visibility: NotificationVisibility.visibilityPublic,
          overlayTitle: 'Neodym Dynamic Island',
          overlayContent: '${track.title} • ${track.artist}',
          enableDrag: false,
          notificationIcon: 'ic_stat_neodym',
        );
        _overlayShown = true;
        await _pushState(track);
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 320), () {
            final current = audioHandler.currentTrack;
            if (_overlayShown && current != null) {
              _pushState(current);
            }
          }),
        );
      } else {
        await _pushState(track);
      }
    } catch (_) {
      // Best-effort overlay; never interrupt background audio playback.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _hideOverlay() async {
    if (!isSupported) return;
    try {
      _sendToOverlay(const {'type': 'collapse'});
      if (_overlayShown || await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.closeOverlay();
      }
    } catch (_) {}
    _overlayShown = false;
  }

  Future<void> _pushState(NeodymTrack track) async {
    String? artBase64;
    if (track.localArtworkPath != null && track.localArtworkPath!.isNotEmpty) {
      if (_artTrackId != track.id) {
        _artTrackId = track.id;
        _artBase64 = null;
        try {
          final f = File(track.localArtworkPath!);
          if (f.existsSync()) {
            _artBase64 = base64Encode(await f.readAsBytes());
          }
        } catch (_) {}
      }
      artBase64 = _artBase64;
    } else if (!track.isOnline && track.id > 0) {
      if (_artTrackId != track.id) {
        _artTrackId = track.id;
        _artBase64 = null;
        try {
          final bytes = await OnAudioQuery().queryArtwork(
            track.id,
            ArtworkType.AUDIO,
            format: ArtworkFormat.JPEG,
            size: 140,
          );
          if (bytes != null && bytes.isNotEmpty) {
            _artBase64 = base64Encode(bytes);
          }
        } catch (_) {}
      }
      artBase64 = _artBase64;
    }

    final payload = <String, Object?>{
      'type': 'state',
      'title': track.title,
      'artist': track.artist,
      'playing': audioHandler.isPlaying,
      'artUrl': track.artworkUrl,
      'artBase64': artBase64,
      'accent': themeController.palette.primary.toARGB32(),
    };
    _sendToOverlay(payload);
  }

  void _sendToOverlay(Map<String, Object?> payload) {
    try {
      final sendPort = IsolateNameServer.lookupPortByName(
        NeodymIslandPorts.overlay,
      );
      if (sendPort != null) {
        sendPort.send(payload);
        return;
      }
    } catch (_) {}
    try {
      unawaited(FlutterOverlayWindow.shareData(payload));
    } catch (_) {}
  }

  Future<void> _handleOverlayCommand(dynamic message) async {
    if (message is! Map) return;
    switch (message['cmd']) {
      case 'ready':
        final track = audioHandler.currentTrack;
        if (track != null) await _pushState(track);
      case 'toggle':
        await audioHandler.togglePlayPause();
      case 'next':
        await audioHandler.skipToNext();
      case 'prev':
        await audioHandler.skipToPrevious();
      case 'open':
        await _hideOverlay();
        await AndroidAudioSystemBridge.bringAppToFront();
      case 'close':
        await _hideOverlay();
    }
  }

  Future<void> dispose() async {
    if (!_started) return;
    WidgetsBinding.instance.removeObserver(this);
    themeController.dynamicIslandNotifier.removeListener(
      _onIslandSettingChanged,
    );
    themeController.paletteNotifier.removeListener(_onPaletteChanged);
    for (final s in _subs) {
      await s.cancel();
    }
    IsolateNameServer.removePortNameMapping(NeodymIslandPorts.main);
    _port?.close();
    permissionPromptNotifier.dispose();
    if (identical(instance, this)) instance = null;
  }
}
