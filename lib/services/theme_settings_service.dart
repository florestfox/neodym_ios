import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/network_image_cache_service.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists UI Theme Style, Dynamic Island, Canvas Artwork, Liquid Glass
/// customization & DSP preferences using `shared_preferences`, with isolated
/// [ValueNotifier]s for zero-lag 60fps/120fps reactivity.
class NeodymThemeController extends ChangeNotifier {
  NeodymThemeController({
    NeodymThemeSettings? initialSettings,
    OnAudioQuery? audioQuery,
  }) : _settings = initialSettings ?? const NeodymThemeSettings(),
       _audioQuery = audioQuery ?? OnAudioQuery() {
    uiStyleNotifier.value = _settings.uiStyle;
    dynamicIslandNotifier.value = _settings.dynamicIslandEnabled;
    animatedArtworkNotifier.value = _settings.animatedArtworkEnabled;
    visualizerStyleNotifier.value = _settings.visualizerStyle;
    paletteNotifier = ValueNotifier<NeodymPalette>(palette);
  }

  static const _kUiStyle = 'neodym_ui_style';
  static const _kDynamicIsland = 'neodym_dynamic_island_enabled';
  static const _kAnimatedArtwork = 'neodym_animated_artwork_enabled';
  static const _kPreset = 'neodym_theme_preset';
  static const _kAdaptiveGlow = 'neodym_adaptive_glow';
  static const _kUseCustomColors = 'neodym_use_custom_colors';
  static const _kCustomPrimary = 'neodym_custom_primary';
  static const _kCustomSecondary = 'neodym_custom_secondary';
  static const _kCustomIsLight = 'neodym_custom_is_light';
  static const _kWallpaperPath = 'neodym_wallpaper_path';
  static const _kWallpaperDim = 'neodym_wallpaper_dim';
  static const _kWallpaperBlur = 'neodym_wallpaper_blur';
  static const _kGlassBlurEnabled = 'neodym_glass_blur_enabled';
  static const MethodChannel _systemChannel = MethodChannel(
    'com.neodym.neodym/audio_system',
  );
  static const _kBlurSigma = 'neodym_blur_sigma';
  static const _kGlassOpacity = 'neodym_glass_opacity';
  static const _kVisualizer = 'neodym_visualizer_style';
  static const _kHiResDirect = 'neodym_hires_direct_mode';
  static const _kEqPreset = 'neodym_eq_preset';
  static const _kEqGains = 'neodym_eq_band_gains';
  static const _kBassBoost = 'neodym_bass_boost';
  static const _kReverb = 'neodym_reverb';
  static const _kVirtualizer = 'neodym_virtualizer';

  final OnAudioQuery _audioQuery;
  SharedPreferences? _prefs;

  NeodymThemeSettings _settings;
  Color? _adaptivePrimary;
  Color? _adaptiveSecondary;
  int? _lastAnalyzedTrackId;
  int _glowExtractGen = 0;
  bool _disposed = false;
  final Map<int, (Color, Color?)> _thumbnailColorCache = {};

  /// Isolated ValueNotifiers so root MaterialApp and Dynamic Island react
  /// instantaneously on every UI Style or Color Preset tap.
  late final ValueNotifier<NeodymPalette> paletteNotifier;
  final ValueNotifier<NeodymUiStyle> uiStyleNotifier =
      ValueNotifier<NeodymUiStyle>(NeodymUiStyle.ytMusicModern);
  final ValueNotifier<bool> dynamicIslandNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> animatedArtworkNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<VisualizerStyle> visualizerStyleNotifier =
      ValueNotifier<VisualizerStyle>(VisualizerStyle.glowingWave);

  void _emitThemeUpdate() {
    if (_disposed) return;
    paletteNotifier.value = palette;
    notifyListeners();
  }

  NeodymThemeSettings get settings => _settings;

  Color? get activeThumbnailColor => _adaptivePrimary;

  NeodymPalette get palette => NeodymPalette.resolve(
    _settings,
    adaptivePrimary: _adaptivePrimary,
    adaptiveSecondary: _adaptiveSecondary,
  );

  /// Loads saved settings from `shared_preferences`.
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final p = _prefs!;

      final styleName = p.getString(_kUiStyle);
      final uiStyle = NeodymUiStyle.values.firstWhere(
        (e) => e.name == styleName,
        orElse: () => NeodymUiStyle.ytMusicModern,
      );

      final presetName = p.getString(_kPreset);
      final preset = NeodymThemePreset.values.firstWhere(
        (e) => e.name == presetName,
        orElse: () => NeodymThemePreset.neodymCyan,
      );

      final visName = p.getString(_kVisualizer);
      final visualizer = VisualizerStyle.values.firstWhere(
        (e) => e.name == visName,
        orElse: () => VisualizerStyle.glowingWave,
      );

      final eqName = p.getString(_kEqPreset);
      final eqPreset = EqualizerPreset.values.firstWhere(
        (e) => e.name == eqName,
        orElse: () => EqualizerPreset.flat,
      );

      final rawGains = p.getStringList(_kEqGains);
      final eqGains = rawGains != null && rawGains.length == 5
          ? rawGains.map((s) => double.tryParse(s) ?? 0.0).toList()
          : List<double>.from(eqPreset.gainsDb);

      final rawWallpaper = p.getString(_kWallpaperPath);
      final customPrimaryInt = p.getInt(_kCustomPrimary);
      final customSecondaryInt = p.getInt(_kCustomSecondary);

      _settings = NeodymThemeSettings(
        uiStyle: uiStyle,
        dynamicIslandEnabled: p.getBool(_kDynamicIsland) ?? true,
        animatedArtworkEnabled: p.getBool(_kAnimatedArtwork) ?? true,
        preset: preset,
        adaptiveAlbumGlow: p.getBool(_kAdaptiveGlow) ?? true,
        useCustomColors: p.getBool(_kUseCustomColors) ?? false,
        customPrimary: customPrimaryInt != null
            ? Color(customPrimaryInt)
            : const Color(0xFFFF3B7F),
        customSecondary: customSecondaryInt != null
            ? Color(customSecondaryInt)
            : const Color(0xFF7C4DFF),
        customIsLight: p.getBool(_kCustomIsLight) ?? false,
        customWallpaperPath:
            (rawWallpaper != null && rawWallpaper.isNotEmpty)
            ? rawWallpaper
            : null,
        wallpaperDimOpacity: (p.getDouble(_kWallpaperDim) ?? 0.56).clamp(
          0.15,
          0.88,
        ),
        wallpaperBlurSigma: (p.getDouble(_kWallpaperBlur) ?? 0.0).clamp(
          0.0,
          14.0,
        ),
        glassBlurEnabled: p.getBool(_kGlassBlurEnabled) ?? false,
        blurSigma: (p.getDouble(_kBlurSigma) ?? 10.0).clamp(4.0, 12.0),
        glassOpacity: (p.getDouble(_kGlassOpacity) ?? 0.22).clamp(0.08, 0.55),
        visualizerStyle: visualizer,
        hiResDirectMode: p.getBool(_kHiResDirect) ?? false,
        eqPreset: eqPreset,
        eqBandGains: eqGains,
        bassBoost: (p.getDouble(_kBassBoost) ?? 0.2).clamp(0.0, 1.0),
        reverb: (p.getDouble(_kReverb) ?? 0.1).clamp(0.0, 1.0),
        virtualizer: (p.getDouble(_kVirtualizer) ?? 0.15).clamp(0.0, 1.0),
      );
      uiStyleNotifier.value = _settings.uiStyle;
      dynamicIslandNotifier.value = _settings.dynamicIslandEnabled;
      animatedArtworkNotifier.value = _settings.animatedArtworkEnabled;
      visualizerStyleNotifier.value = _settings.visualizerStyle;
      _emitThemeUpdate();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setString(_kUiStyle, _settings.uiStyle.name);
      await p.setBool(_kDynamicIsland, _settings.dynamicIslandEnabled);
      await p.setBool(_kAnimatedArtwork, _settings.animatedArtworkEnabled);
      await p.setString(_kPreset, _settings.preset.name);
      await p.setBool(_kAdaptiveGlow, _settings.adaptiveAlbumGlow);
      await p.setBool(_kUseCustomColors, _settings.useCustomColors);
      await p.setInt(_kCustomPrimary, _settings.customPrimary.toARGB32());
      await p.setInt(_kCustomSecondary, _settings.customSecondary.toARGB32());
      await p.setBool(_kCustomIsLight, _settings.customIsLight);
      if (_settings.customWallpaperPath != null &&
          _settings.customWallpaperPath!.isNotEmpty) {
        await p.setString(_kWallpaperPath, _settings.customWallpaperPath!);
      } else {
        await p.remove(_kWallpaperPath);
      }
      await p.setDouble(_kWallpaperDim, _settings.wallpaperDimOpacity);
      await p.setDouble(_kWallpaperBlur, _settings.wallpaperBlurSigma);
      await p.setBool(_kGlassBlurEnabled, _settings.glassBlurEnabled);
      await p.setDouble(_kBlurSigma, _settings.blurSigma);
      await p.setDouble(_kGlassOpacity, _settings.glassOpacity);
      await p.setString(_kVisualizer, _settings.visualizerStyle.name);
      await p.setBool(_kHiResDirect, _settings.hiResDirectMode);
      await p.setString(_kEqPreset, _settings.eqPreset.name);
      await p.setStringList(
        _kEqGains,
        _settings.eqBandGains.map((v) => v.toStringAsFixed(2)).toList(),
      );
      await p.setDouble(_kBassBoost, _settings.bassBoost);
      await p.setDouble(_kReverb, _settings.reverb);
      await p.setDouble(_kVirtualizer, _settings.virtualizer);
    } catch (_) {}
  }

  Future<void> setUiStyle(NeodymUiStyle style) async {
    _settings = _settings.copyWith(uiStyle: style);
    uiStyleNotifier.value = style;
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setDynamicIslandEnabled(bool enabled) async {
    if (_settings.dynamicIslandEnabled == enabled) return;
    _settings = _settings.copyWith(dynamicIslandEnabled: enabled);
    dynamicIslandNotifier.value = enabled;
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setAnimatedArtworkEnabled(bool enabled) async {
    if (_settings.animatedArtworkEnabled == enabled) return;
    _settings = _settings.copyWith(animatedArtworkEnabled: enabled);
    animatedArtworkNotifier.value = enabled;
    _emitThemeUpdate();
    await _save();
  }

  /// Applies the selected Color Preset immediately across the entire app
  /// (disabling Dynamic Thumbnail Color & custom color override so the chosen
  /// preset always takes immediate visible effect) and saves to `shared_preferences`.
  Future<void> setPreset(NeodymThemePreset preset) async {
    _adaptivePrimary = null;
    _adaptiveSecondary = null;
    _lastAnalyzedTrackId = null;
    _settings = _settings.copyWith(
      preset: preset,
      adaptiveAlbumGlow: false,
      useCustomColors: false,
    );
    _emitThemeUpdate();
    await _save();
  }

  /// Applies user-chosen manual custom primary/secondary colors & optional
  /// dark/light surface preference immediately across the entire app.
  Future<void> setCustomColors({
    required Color primary,
    Color? secondary,
    bool? isLight,
    bool persist = true,
  }) async {
    _adaptivePrimary = null;
    _adaptiveSecondary = null;
    _lastAnalyzedTrackId = null;
    final resolvedSec =
        secondary ??
        HSLColor.fromColor(primary)
            .withHue((HSLColor.fromColor(primary).hue + 38.0) % 360.0)
            .toColor();
    _settings = _settings.copyWith(
      useCustomColors: true,
      adaptiveAlbumGlow: false,
      customPrimary: primary,
      customSecondary: resolvedSec,
      customIsLight: isLight ?? _settings.customIsLight,
    );
    _emitThemeUpdate();
    if (persist) {
      await _save();
    }
  }

  /// Launches the native Android photo picker to select a personal wallpaper
  /// image and applies it across the app.
  Future<String?> pickAndApplyCustomWallpaper() async {
    try {
      final path = await _systemChannel.invokeMethod<String>(
        'pickWallpaperImage',
      );
      if (path != null && path.isNotEmpty) {
        await setCustomWallpaperPath(path);
        return path;
      }
    } catch (_) {}
    return null;
  }

  Future<void> setCustomWallpaperPath(String? path) async {
    final cleaned = path?.trim();
    final clearing = cleaned == null || cleaned.isEmpty;
    final previous = _settings.customWallpaperPath;
    _settings = _settings.copyWith(
      customWallpaperPath: clearing ? null : cleaned,
      clearWallpaper: clearing,
    );
    _emitThemeUpdate();
    await _save();
    if (clearing && previous != null && previous.contains('custom_wallpaper_')) {
      try {
        final f = File(previous);
        if (f.existsSync()) {
          await f.delete();
        }
      } catch (_) {}
    }
  }

  Future<void> setWallpaperDimOpacity(double value, {bool persist = true}) async {
    _settings = _settings.copyWith(wallpaperDimOpacity: value.clamp(0.15, 0.88));
    _emitThemeUpdate();
    if (persist) {
      await _save();
    }
  }

  Future<void> setWallpaperBlurSigma(double value, {bool persist = true}) async {
    _settings = _settings.copyWith(wallpaperBlurSigma: value.clamp(0.0, 14.0));
    _emitThemeUpdate();
    if (persist) {
      await _save();
    }
  }

  /// Extracts dominant accent colors from the user's active personal photo
  /// wallpaper and applies them as custom theme colors in 1 tap.
  Future<bool> applyColorsFromWallpaper() async {
    final path = _settings.customWallpaperPath;
    if (path == null || path.isEmpty) return false;
    try {
      final file = File(path);
      if (!file.existsSync()) return false;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return false;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 48,
        targetHeight: 48,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData == null) return false;
      final extracted = extractColorsFromRgba(byteData.buffer.asUint8List());
      if (extracted == null) return false;
      final primary = _boostLegibility(extracted.$1, _settings.customIsLight);
      final secondary = extracted.$2 != null
          ? _boostLegibility(extracted.$2!, _settings.customIsLight)
          : HSLColor.fromColor(primary)
                .withHue((HSLColor.fromColor(primary).hue + 38.0) % 360.0)
                .toColor();
      await setCustomColors(primary: primary, secondary: secondary);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setAdaptiveAlbumGlow(bool enabled) async {
    _settings = _settings.copyWith(adaptiveAlbumGlow: enabled);
    if (!enabled) {
      _adaptivePrimary = null;
      _adaptiveSecondary = null;
      _lastAnalyzedTrackId = null;
    }
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setGlassBlurEnabled(bool enabled) async {
    _settings = _settings.copyWith(glassBlurEnabled: enabled);
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setBlurSigma(double sigma) async {
    _settings = _settings.copyWith(blurSigma: sigma.clamp(4.0, 12.0));
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setGlassOpacity(double opacity) async {
    _settings = _settings.copyWith(glassOpacity: opacity.clamp(0.08, 0.55));
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setVisualizerStyle(VisualizerStyle style) async {
    _settings = _settings.copyWith(visualizerStyle: style);
    visualizerStyleNotifier.value = style;
    _emitThemeUpdate();
    await _save();
  }

  Future<void> setHiResDirectMode(bool enabled) async {
    _settings = _settings.copyWith(hiResDirectMode: enabled);
    notifyListeners();
    await _save();
  }

  Future<void> setEqualizerPreset(EqualizerPreset preset) async {
    _settings = _settings.copyWith(
      eqPreset: preset,
      eqBandGains: List<double>.from(preset.gainsDb),
    );
    notifyListeners();
    await _save();
  }

  Future<void> setBandGain(int index, double gainDb) async {
    if (index < 0 || index >= _settings.eqBandGains.length) return;
    final updated = List<double>.from(_settings.eqBandGains);
    updated[index] = gainDb.clamp(-12.0, 12.0);
    _settings = _settings.copyWith(eqBandGains: updated);
    notifyListeners();
    await _save();
  }

  Future<void> setBassBoost(double value) async {
    _settings = _settings.copyWith(bassBoost: value.clamp(0.0, 1.0));
    notifyListeners();
    await _save();
  }

  Future<void> setReverb(double value) async {
    _settings = _settings.copyWith(reverb: value.clamp(0.0, 1.0));
    notifyListeners();
    await _save();
  }

  Future<void> setVirtualizer(double value) async {
    _settings = _settings.copyWith(virtualizer: value.clamp(0.0, 1.0));
    notifyListeners();
    await _save();
  }

  /// Fast, deterministic RGBA pixel quantizer that extracts dominant vibrant
  /// thumbnail colors while ignoring transparent pixels and YouTube black/white
  /// letterbox bars.
  static (Color, Color?)? extractColorsFromRgba(Uint8List rgbaBytes) {
    if (rgbaBytes.length < 4) return null;

    const binCount = 24;
    final binWeight = List<double>.filled(binCount, 0.0);
    final binR = List<double>.filled(binCount, 0.0);
    final binG = List<double>.filled(binCount, 0.0);
    final binB = List<double>.filled(binCount, 0.0);

    var neutralWeight = 0.0;
    var neutralR = 0.0;
    var neutralG = 0.0;
    var neutralB = 0.0;

    for (var i = 0; i + 3 < rgbaBytes.length; i += 4) {
      final r = rgbaBytes[i];
      final g = rgbaBytes[i + 1];
      final b = rgbaBytes[i + 2];
      final a = rgbaBytes[i + 3];
      if (a < 128) continue;

      final maxC = math.max(r, math.max(g, b));
      final minC = math.min(r, math.min(g, b));
      // Ignore pure-black letterbox bars and blown-out white borders
      if (maxC < 18 || minC > 244) continue;

      final color = Color.fromARGB(255, r, g, b);
      final hsl = HSLColor.fromColor(color);
      if (hsl.saturation < 0.10) {
        neutralWeight += 1.0;
        neutralR += r;
        neutralG += g;
        neutralB += b;
        continue;
      }

      final bin = ((hsl.hue / 360.0) * binCount).floor().clamp(0, binCount - 1);
      final lightBalance = 1.0 - (hsl.lightness - 0.5).abs();
      final weight = (0.6 + hsl.saturation * 2.8) * (0.5 + lightBalance);
      binWeight[bin] += weight;
      binR[bin] += r * weight;
      binG[bin] += g * weight;
      binB[bin] += b * weight;
    }

    var bestBin = -1;
    var bestScore = 0.0;
    for (var i = 0; i < binCount; i++) {
      if (binWeight[i] > bestScore) {
        bestScore = binWeight[i];
        bestBin = i;
      }
    }

    if (bestBin == -1 || bestScore <= 0.0) {
      if (neutralWeight > 0.0) {
        final avgR = (neutralR / neutralWeight).round().clamp(110, 200);
        final avgG = (neutralG / neutralWeight).round().clamp(115, 208);
        final avgB = (neutralB / neutralWeight).round().clamp(128, 220);
        return (
          Color.fromARGB(255, avgR, avgG, avgB),
          const Color(0xFF64748B),
        );
      }
      return null;
    }

    final primary = Color.fromARGB(
      255,
      (binR[bestBin] / bestScore).round().clamp(0, 255),
      (binG[bestBin] / bestScore).round().clamp(0, 255),
      (binB[bestBin] / bestScore).round().clamp(0, 255),
    );

    var secondBin = -1;
    var secondScore = 0.0;
    for (var i = 0; i < binCount; i++) {
      final rawDist = (i - bestBin).abs();
      final dist = math.min(rawDist, binCount - rawDist);
      if (dist < 2) continue;
      if (binWeight[i] > secondScore) {
        secondScore = binWeight[i];
        secondBin = i;
      }
    }

    final Color secondary;
    if (secondBin != -1 && secondScore >= bestScore * 0.22) {
      secondary = Color.fromARGB(
        255,
        (binR[secondBin] / secondScore).round().clamp(0, 255),
        (binG[secondBin] / secondScore).round().clamp(0, 255),
        (binB[secondBin] / secondScore).round().clamp(0, 255),
      );
    } else {
      final hsl = HSLColor.fromColor(primary);
      secondary = hsl
          .withHue((hsl.hue + 24) % 360)
          .withLightness((hsl.lightness * 0.78).clamp(0.24, 0.62))
          .toColor();
    }

    return (primary, secondary);
  }

  static final Map<String, (Color, Color?)> _urlColorCache = {};

  /// Extracts dominant & secondary colors from any remote artwork/portrait URL
  /// (used for Artist Profile & Online Album/Playlist ambient backdrops) with
  /// in-memory caching and safe timeout fallback.
  static Future<(Color, Color?)?> extractColorsFromImageUrl(
    String? url, {
    http.Client? httpClient,
  }) async {
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty ||
        (!trimmed.startsWith('http://') && !trimmed.startsWith('https://'))) {
      return null;
    }
    final optimized = NetworkImageCacheService.optimizeArtworkUrl(
      trimmed,
      targetPx: 96,
      dataSaver: true,
    );
    final cached = _urlColorCache[trimmed] ?? _urlColorCache[optimized];
    if (cached != null) return cached;

    try {
      final bytes = await NetworkImageCacheService.instance.getOrDownloadBytes(
        optimized,
        targetPx: 96,
        forceDataSaver: true,
        httpClient: httpClient,
      );
      if (bytes == null || bytes.isEmpty) return null;

      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 48,
        targetHeight: 48,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData == null) return null;

      final extracted = extractColorsFromRgba(byteData.buffer.asUint8List());
      if (extracted != null) {
        if (_urlColorCache.length >= 64) {
          _urlColorCache.remove(_urlColorCache.keys.first);
        }
        _urlColorCache[trimmed] = extracted;
        _urlColorCache[optimized] = extracted;
      }
      return extracted;
    } catch (_) {
      return null;
    }
  }

  /// Extracts vibrant/dominant colors from ANY active song's thumbnail photo
  /// (online `artworkUrl`, YouTube `hqdefault.jpg`, downloaded `localArtworkPath`,
  /// or Android/iOS MediaStore artwork) and updates the live palette in real time.
  Future<void> updateAdaptiveGlowFromTrack(
    NeodymTrack? track, {
    http.Client? httpClient,
    Uint8List? overrideBytes,
    Uint8List? overrideRgbaPixels,
  }) async {
    if (track == null || _disposed) return;
    if (!_settings.adaptiveAlbumGlow &&
        _settings.uiStyle != NeodymUiStyle.materialTonal) {
      return;
    }

    final cached = _thumbnailColorCache[track.id];
    if (cached != null && overrideBytes == null && overrideRgbaPixels == null) {
      _lastAnalyzedTrackId = track.id;
      _adaptivePrimary = _boostLegibility(cached.$1, _settings.preset.isLight);
      _adaptiveSecondary = cached.$2 != null
          ? _boostLegibility(cached.$2!, _settings.preset.isLight)
          : null;
      _emitThemeUpdate();
      return;
    }

    if (_lastAnalyzedTrackId == track.id &&
        _adaptivePrimary != null &&
        overrideBytes == null &&
        overrideRgbaPixels == null) {
      return;
    }

    final gen = ++_glowExtractGen;
    _lastAnalyzedTrackId = track.id;

    (Color, Color?)? extracted;

    if (overrideRgbaPixels != null && overrideRgbaPixels.isNotEmpty) {
      extracted = extractColorsFromRgba(overrideRgbaPixels);
    } else {
      Uint8List? bytes = overrideBytes;

      // 1. Offline / cached local artwork file
      if (bytes == null &&
          !kIsWeb &&
          track.localArtworkPath != null &&
          track.localArtworkPath!.isNotEmpty) {
        try {
          final file = File(track.localArtworkPath!);
          if (file.existsSync()) {
            bytes = await file.readAsBytes();
          }
        } catch (_) {}
      }

      // 2. Online song thumbnail URL (compact 96px / mqdefault via shared disk cache)
      if (bytes == null) {
        String? artUrl = track.artworkUrl?.trim();
        if ((artUrl == null || !artUrl.startsWith('http')) &&
            track.sourceId != null &&
            RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(track.sourceId!)) {
          artUrl = 'https://i.ytimg.com/vi/${track.sourceId}/mqdefault.jpg';
        }
        if (artUrl != null && artUrl.startsWith('http')) {
          bytes = await NetworkImageCacheService.instance.getOrDownloadBytes(
            artUrl,
            targetPx: 96,
            forceDataSaver: true,
            httpClient: httpClient,
          );
        }
      }

      // 3. Device MediaStore embedded album art for local songs
      if (bytes == null &&
          !track.isOnline &&
          !kIsWeb &&
          (Platform.isAndroid || Platform.isIOS) &&
          track.id > 0) {
        try {
          bytes = await _audioQuery.queryArtwork(
            track.id,
            ArtworkType.AUDIO,
            format: ArtworkFormat.JPEG,
            size: 160,
          );
        } catch (_) {
          bytes = null;
        }
      }

      if (_disposed || gen != _glowExtractGen) return;
      if (bytes == null || bytes.isEmpty) return;

      // Decode compact 48x48 frame in native engine (fast, zero UI jank)
      try {
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 48,
          targetHeight: 48,
        );
        final frame = await codec.getNextFrame();
        final byteData = await frame.image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        frame.image.dispose();
        codec.dispose();
        if (byteData != null) {
          extracted = extractColorsFromRgba(byteData.buffer.asUint8List());
        }
      } catch (_) {}

      // Fallback to PaletteGenerator if codec decoding failed
      if (extracted == null && !_disposed && gen == _glowExtractGen) {
        try {
          final generator = await PaletteGenerator.fromImageProvider(
            MemoryImage(bytes),
            maximumColorCount: 12,
          );
          final p =
              generator.lightVibrantColor?.color ??
              generator.vibrantColor?.color ??
              generator.dominantColor?.color;
          final s =
              generator.mutedColor?.color ??
              generator.darkVibrantColor?.color ??
              generator.lightMutedColor?.color;
          if (p != null) extracted = (p, s);
        } catch (_) {}
      }
    }

    if (_disposed || gen != _glowExtractGen || extracted == null) return;

    if (_thumbnailColorCache.length >= 80) {
      _thumbnailColorCache.remove(_thumbnailColorCache.keys.first);
    }
    _thumbnailColorCache[track.id] = extracted;

    _adaptivePrimary = _boostLegibility(extracted.$1, _settings.preset.isLight);
    _adaptiveSecondary = extracted.$2 != null
        ? _boostLegibility(extracted.$2!, _settings.preset.isLight)
        : null;
    _emitThemeUpdate();
  }

  /// Legacy ID-based hook retained for backward compatibility.
  Future<void> updateAdaptiveGlowForTrack(
    int trackId, {
    Uint8List? embeddedArtworkBytes,
  }) async {
    await updateAdaptiveGlowFromTrack(
      NeodymTrack(
        id: trackId,
        title: '',
        artist: '',
        album: '',
        albumId: null,
        duration: Duration.zero,
        uri: '',
        filePath: '',
        format: 'MP3',
      ),
      overrideBytes: embeddedArtworkBytes,
    );
  }

  Color _boostLegibility(Color color, bool isLightTheme) {
    final hsl = HSLColor.fromColor(color);
    // Preserve clean silver/slate look for monochrome / B&W thumbnails
    final saturation = hsl.saturation < 0.10
        ? hsl.saturation.clamp(0.04, 0.18)
        : hsl.saturation.clamp(0.42, 0.90);
    final lightness = isLightTheme
        ? hsl.lightness.clamp(0.32, 0.50)
        : hsl.lightness.clamp(0.54, 0.74);
    return hsl.withSaturation(saturation).withLightness(lightness).toColor();
  }

  @override
  void dispose() {
    _disposed = true;
    paletteNotifier.dispose();
    uiStyleNotifier.dispose();
    dynamicIslandNotifier.dispose();
    animatedArtworkNotifier.dispose();
    visualizerStyleNotifier.dispose();
    super.dispose();
  }
}

/// Inherited scope exposing [NeodymThemeController] & active [NeodymPalette]
/// across the entire widget tree (including pushed routes, sheets, and dialogs)
/// so every card and container updates instantaneously on tap.
class NeodymThemeScope extends InheritedNotifier<NeodymThemeController> {
  NeodymThemeScope({
    super.key,
    required NeodymThemeController controller,
    NeodymPalette? resolvedPalette,
    required super.child,
  }) : palette = resolvedPalette ?? controller.palette,
       super(notifier: controller);

  final NeodymPalette palette;

  @override
  bool updateShouldNotify(covariant NeodymThemeScope oldWidget) {
    return oldWidget.palette != palette || super.updateShouldNotify(oldWidget);
  }

  static NeodymThemeController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NeodymThemeScope>();
    assert(scope != null, 'NeodymThemeScope not found in widget tree');
    return scope!.notifier!;
  }

  static NeodymThemeController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<NeodymThemeScope>()
        ?.notifier;
  }

  static NeodymPalette paletteOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NeodymThemeScope>();
    return scope?.palette ??
        scope?.notifier?.palette ??
        NeodymPalette.resolve(const NeodymThemeSettings());
  }
}
