import 'dart:async';
import 'dart:io' show Platform;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Real-time network connectivity monitor powered by `connectivity_plus`.
/// Exposes an isolated [isOnlineNotifier] so status badges & Home Online/Offline
/// transitions remain zero-lag at 60/120fps.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService({
    bool initialOnline = true,
    bool initialMobileData = false,
    this._listenToPlatform = true,
    this._connectivity,
  }) : _isOnline = initialOnline,
       _isMobileData = initialMobileData,
       isOnlineNotifier = ValueNotifier<bool>(initialOnline),
       isMobileDataNotifier = ValueNotifier<bool>(initialMobileData);

  final bool _listenToPlatform;
  final Connectivity? _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  bool _isOnline;
  bool _isMobileData;
  bool _disposed = false;

  /// Isolated ValueNotifiers for targeted UI updates.
  final ValueNotifier<bool> isOnlineNotifier;
  final ValueNotifier<bool> isMobileDataNotifier;

  bool get isOnline => _isOnline;
  bool get isMobileData => _isMobileData;

  Future<void> initialize() async {
    if (!_listenToPlatform) return;
    if (!kIsWeb &&
        _connectivity == null &&
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    final plugin = _connectivity ?? Connectivity();

    try {
      final current = await plugin.checkConnectivity();
      _applyConnectivityResults(current);
    } catch (_) {
      // Keep initialOnline fallback in headless or unsupported environments.
    }

    try {
      _sub?.cancel();
      _sub = plugin.onConnectivityChanged.listen(
        _applyConnectivityResults,
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _applyConnectivityResults(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    final mobileOnly =
        results.contains(ConnectivityResult.mobile) &&
        !results.contains(ConnectivityResult.wifi) &&
        !results.contains(ConnectivityResult.ethernet);
    _updateNetworkState(online: online, mobileData: mobileOnly);
  }

  void _updateNetworkState({required bool online, required bool mobileData}) {
    if (_disposed) return;
    final changed = _isOnline != online || _isMobileData != mobileData;
    if (!changed) return;
    _isOnline = online;
    _isMobileData = mobileData;
    if (isOnlineNotifier.value != online) {
      isOnlineNotifier.value = online;
    }
    if (isMobileDataNotifier.value != mobileData) {
      isMobileDataNotifier.value = mobileData;
    }
    notifyListeners();
  }

  /// Deterministic override for widget/unit tests simulating Wi-Fi <-> Offline.
  @visibleForTesting
  void setOnlineForTest(bool online) {
    _updateNetworkState(online: online, mobileData: online ? _isMobileData : false);
  }

  /// Deterministic override for widget/unit tests simulating Cellular <-> Wi-Fi.
  @visibleForTesting
  void setMobileDataForTest(bool mobileData) {
    _updateNetworkState(online: mobileData ? true : _isOnline, mobileData: mobileData);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_sub?.cancel());
    isOnlineNotifier.dispose();
    isMobileDataNotifier.dispose();
    super.dispose();
  }
}
