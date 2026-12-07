import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/home_screen.dart';
import 'package:neodym/screens/splash_screen.dart';
import 'package:neodym/services/display_mode_service.dart';
import 'package:neodym/services/dynamic_island_overlay_service.dart';
import 'package:neodym/services/library_service.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/storage_cache_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/dynamic_island_overlay_app.dart';
import 'package:permission_handler/permission_handler.dart';

/// Dedicated entry point launched by `flutter_overlay_window` when Neodym
/// renders its floating Dynamic Island capsule on the phone Home Screen.
@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NeodymDynamicIslandOverlayApp());
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final displayModeService = DisplayModeService();
  await displayModeService.initialize();

  final themeController = NeodymThemeController();
  await themeController.load();

  final localeController = LocaleController();
  await localeController.load();

  final storageCacheService = StorageCacheService();
  await storageCacheService.initialize();

  final onlineMusicService = OnlineMusicService();

  late final NeodymAudioHandler audioHandler;
  try {
    audioHandler = await AudioService.init<NeodymAudioHandler>(
      builder: () => NeodymAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.neodym.neodym.audio',
        androidNotificationChannelName: 'Neodym Hi-Res Audio Playback',
        androidNotificationIcon: 'drawable/ic_stat_neodym',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidShowNotificationBadge: true,
        notificationColor: Color(0xFF0A1428),
      ),
    );
  } catch (e, st) {
    debugPrint('AudioService.init fallback: $e\n$st');
    audioHandler = NeodymAudioHandler(configureAudioSession: false);
  }
  audioHandler.setStreamCacheDirectory(storageCacheService.streamCacheDir);

  final controller = NeodymController(
    audioHandler: audioHandler,
    libraryService: LibraryService(),
    database: NeodymDatabase(),
    themeController: themeController,
    onlineMusicService: onlineMusicService,
    storageCacheService: storageCacheService,
  );

  final overlayService = DynamicIslandOverlayService(
    audioHandler: audioHandler,
    themeController: themeController,
  );

  runApp(
    NeodymApp(
      controller: controller,
      themeController: themeController,
      displayModeService: displayModeService,
      localeController: localeController,
    ),
  );

  // Request Android 13+ POST_NOTIFICATIONS & start Home Screen overlay observer
  // right after the first frame attaches to MainActivity.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (!kIsWeb &&
        Platform.isAndroid &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      try {
        final notifStatus = await Permission.notification.status;
        if (!notifStatus.isGranted && !notifStatus.isPermanentlyDenied) {
          await Permission.notification.request();
        }
      } catch (_) {}
      await overlayService.start();
    }
  });
}

class NeodymApp extends StatelessWidget {
  const NeodymApp({
    super.key,
    required this.controller,
    required this.themeController,
    required this.displayModeService,
    required this.localeController,
    this.showSplash = true,
  });

  final NeodymController controller;
  final NeodymThemeController themeController;
  final DisplayModeService displayModeService;
  final LocaleController localeController;
  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return NeodymLocaleScope(
      controller: localeController,
      child: ValueListenableBuilder<NeodymPalette>(
        valueListenable: themeController.paletteNotifier,
        builder: (context, palette, _) {
          return ListenableBuilder(
            listenable: localeController,
            builder: (context, _) {
              final isLight = palette.isLight;

              SystemChrome.setSystemUIOverlayStyle(
                SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: isLight
                      ? Brightness.dark
                      : Brightness.light,
                  statusBarBrightness: isLight
                      ? Brightness.light
                      : Brightness.dark,
                  systemNavigationBarColor: palette.backgroundMid,
                  systemNavigationBarIconBrightness: isLight
                      ? Brightness.dark
                      : Brightness.light,
                ),
              );

              return NeodymThemeScope(
                controller: themeController,
                resolvedPalette: palette,
                child: MaterialApp(
                  title: 'Neodym',
                  debugShowCheckedModeBanner: false,
                  locale: localeController.explicitLocale,
                  supportedLocales: LocaleController.supportedLocales,
                  localizationsDelegates: const [
                    SafeAppLocalizationsDelegate(),
                    ...GlobalMaterialLocalizations.delegates,
                  ],
                  localeResolutionCallback: (deviceLocale, supported) {
                    return localeController.explicitLocale ??
                        deviceLocale ??
                        LocaleController.defaultLocale;
                  },
                  theme: NeodymTheme.fromPalette(palette),
                  themeAnimationDuration: const Duration(milliseconds: 140),
                  builder: (context, navChild) {
                    final inner = navChild ?? const SizedBox.shrink();
                    final content = palette.hasCustomWallpaper
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              _NeodymWallpaperBackdrop(
                                path: palette.customWallpaperPath!,
                                blurSigma: palette.wallpaperBlurSigma,
                                fallbackColor: palette.backgroundMid,
                              ),
                              inner,
                            ],
                          )
                        : inner;
                    return NeodymThemeScope(
                      controller: themeController,
                      resolvedPalette: palette,
                      child: content,
                    );
                  },
                  home: showSplash
                      ? SplashScreen(
                          controller: controller,
                          displayModeService: displayModeService,
                        )
                      : NeodymHomeScreen(
                          controller: controller,
                          displayModeService: displayModeService,
                        ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// GPU-cached root-level personal photo wallpaper rendered behind all routes
/// when the user picks a custom wallpaper image in Theme & Appearance.
class _NeodymWallpaperBackdrop extends StatelessWidget {
  const _NeodymWallpaperBackdrop({
    required this.path,
    required this.blurSigma,
    required this.fallbackColor,
  });

  final String path;
  final double blurSigma;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    Widget photo = Image.file(
      File(path),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 1080,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );

    if (blurSigma >= 0.5) {
      final sigma = blurSigma.clamp(0.5, 14.0);
      photo = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: photo,
      );
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: ColoredBox(
          color: fallbackColor,
          child: ClipRect(child: photo),
        ),
      ),
    );
  }
}
