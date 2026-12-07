import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages 120fps / High Refresh Rate display mode across Android
/// (`flutter_displaymode`) and iOS (ProMotion via `CADisableMinimumFrameDurationOnPhone`),
/// persisting user preference via `shared_preferences`.
class DisplayModeService extends ChangeNotifier {
  DisplayModeService({bool? initialHighRefreshRate})
    : _highRefreshRateEnabled = initialHighRefreshRate ?? true;

  static const _kHighRefreshRateKey = 'neodym_high_refresh_rate_enabled';

  SharedPreferences? _prefs;

  bool _highRefreshRateEnabled;
  bool _supportsHighRefreshRate = false;
  double _activeRefreshRateHz = 60.0;
  double _maxRefreshRateHz = 60.0;
  bool _initialized = false;

  bool get highRefreshRateEnabled => _highRefreshRateEnabled;
  bool get supportsHighRefreshRate => _supportsHighRefreshRate;
  double get activeRefreshRateHz => _activeRefreshRateHz;
  double get maxRefreshRateHz => _maxRefreshRateHz;
  bool get isInitialized => _initialized;

  /// Human-readable refresh rate status label shown in "Display & Performance".
  String get statusLabel {
    final hz = _activeRefreshRateHz.round();
    if (hz > 65) {
      return 'Detected: $hz Hz';
    }
    return 'Standard ${hz > 0 ? hz : 60} Hz';
  }

  /// Loads saved preference, detects display capabilities, and applies the
  /// preferred refresh rate (defaults to enabled on 90Hz/120Hz+ hardware).
  Future<void> initialize() async {
    bool? savedPref;
    try {
      _prefs = await SharedPreferences.getInstance();
      savedPref = _prefs!.getBool(_kHighRefreshRateKey);
    } catch (_) {
      // Safe fallback in headless tests.
    }

    await _detectCapabilities();

    // Default to enabled when the device supports high refresh rate.
    _highRefreshRateEnabled = savedPref ?? _supportsHighRefreshRate;
    _initialized = true;

    await _applyCurrentMode();
    notifyListeners();
  }

  /// Toggles High Refresh Rate (120fps) on/off, persists to `shared_preferences`,
  /// and immediately switches the display mode (high Hz vs 60Hz power saver).
  Future<void> setHighRefreshRateEnabled(bool enabled) async {
    _highRefreshRateEnabled = enabled;
    notifyListeners();

    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      _prefs = p;
      await p.setBool(_kHighRefreshRateKey, enabled);
    } catch (_) {
      // Ignore storage errors in non-platform test harnesses.
    }

    await _applyCurrentMode();
    notifyListeners();
  }

  Future<void> _detectCapabilities() async {
    if (kIsWeb) {
      _setSingleRate(60.0);
      return;
    }

    if (Platform.isAndroid) {
      try {
        final modes = await FlutterDisplayMode.supported;
        final active = await FlutterDisplayMode.active;
        var maxHz = active.refreshRate;
        for (final mode in modes) {
          if (mode.refreshRate > maxHz) {
            maxHz = mode.refreshRate;
          }
        }
        _activeRefreshRateHz = active.refreshRate > 0 ? active.refreshRate : 60.0;
        _maxRefreshRateHz = maxHz > 0 ? maxHz : 60.0;
        _supportsHighRefreshRate = _maxRefreshRateHz > 65.0;
        return;
      } catch (_) {
        // Fall through to Flutter engine display info.
      }
    }

    // iOS ProMotion (with CADisableMinimumFrameDurationOnPhone=true) or fallback
    try {
      final displays = PlatformDispatcher.instance.displays;
      if (displays.isNotEmpty) {
        final rate = displays.first.refreshRate;
        if (rate > 0) {
          _activeRefreshRateHz = rate;
          _maxRefreshRateHz = rate;
          _supportsHighRefreshRate = rate > 65.0;
          return;
        }
      }
    } catch (_) {
      // Fall back to standard 60 Hz.
    }

    _setSingleRate(60.0);
  }

  void _setSingleRate(double hz) {
    _activeRefreshRateHz = hz;
    _maxRefreshRateHz = hz;
    _supportsHighRefreshRate = hz > 65.0;
  }

  Future<void> _applyCurrentMode() async {
    if (kIsWeb || !Platform.isAndroid) {
      // On iOS ProMotion, CADisableMinimumFrameDurationOnPhone enables up to 120Hz natively.
      if (!_highRefreshRateEnabled && _activeRefreshRateHz > 65.0) {
        _activeRefreshRateHz = 60.0;
      } else if (_highRefreshRateEnabled) {
        _activeRefreshRateHz = _maxRefreshRateHz;
      }
      return;
    }

    try {
      if (_highRefreshRateEnabled) {
        await FlutterDisplayMode.setHighRefreshRate();
      } else {
        await _setStandard60Hz();
      }
      final updated = await FlutterDisplayMode.active;
      if (updated.refreshRate > 0) {
        _activeRefreshRateHz = updated.refreshRate;
      } else {
        _activeRefreshRateHz = _highRefreshRateEnabled
            ? _maxRefreshRateHz
            : 60.0;
      }
    } catch (_) {
      _activeRefreshRateHz = _highRefreshRateEnabled
          ? _maxRefreshRateHz
          : 60.0;
    }
  }

  Future<void> _setStandard60Hz() async {
    final modes = await FlutterDisplayMode.supported;
    final current = await FlutterDisplayMode.active;

    DisplayMode? best60;
    double bestDelta = double.infinity;

    for (final mode in modes) {
      if (mode.id == 0) continue; // skip DisplayMode.auto
      if (mode.width == current.width && mode.height == current.height) {
        final delta = (mode.refreshRate - 60.0).abs();
        if (delta < bestDelta) {
          bestDelta = delta;
          best60 = mode;
        }
      }
    }

    if (best60 != null) {
      await FlutterDisplayMode.setPreferredMode(best60);
    } else {
      await FlutterDisplayMode.setLowRefreshRate();
    }
  }
}
