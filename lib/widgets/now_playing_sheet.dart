import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/audio_visualizer.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/song_options_sheet.dart';
import 'package:neodym/widgets/synced_lyrics_sheet.dart';

/// Zero-Lag redesigned Now Playing Screen:
/// - Top Header: Small uppercase "NOW PLAYING" + source/playlist name on left,
///   down-arrow dismiss button on right
/// - Large square album art (`BorderRadius.circular(20)`)
/// - Bold title, artist + "HI-RES LOSSLESS" or "HQ STREAM" badge, and 2 circular
///   glass buttons on the right (Favorite Heart & `⋮` Song Options Menu)
/// - Isolated [RepaintBoundary] slim Seekbar with elapsed (`0:19`) & remaining (`-3:09`)
/// - 5 Clean Primary Controls: Shuffle, Previous, large Play/Pause (no filled circle),
///   Next, and Repeat
/// - Bottom Shortcut Bar (4 labeled circular buttons): Lyrics, Queue, Share, Sleep Timer
class NowPlayingSheet extends StatelessWidget {
  const NowPlayingSheet({
    super.key,
    required this.controller,
    this.onNavigateToArtist,
  });

  final NeodymController controller;
  final VoidCallback? onNavigateToArtist;

  static Future<void> show(
    BuildContext context,
    NeodymController controller, {
    VoidCallback? onNavigateToArtist,
  }) {
    controller.playerPrefs.syncWakelock(playerSurfaceOpen: true);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (_) => NowPlayingSheet(
        controller: controller,
        onNavigateToArtist: onNavigateToArtist,
      ),
    ).whenComplete(() {
      controller.playerPrefs.syncWakelock(playerSurfaceOpen: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final view = View.of(context);
    final viewTop = view.padding.top / view.devicePixelRatio;
    final viewBottom = view.padding.bottom / view.devicePixelRatio;
    final topPadding = math.max(MediaQuery.paddingOf(context).top, viewTop);
    final bottomPadding = math.max(
      MediaQuery.paddingOf(context).bottom,
      viewBottom,
    );
    final palette = NeodymThemeScope.paletteOf(context);
    final handler = controller.audioHandler;
    final style = palette.uiStyle;
    final isAmoled = style == NeodymUiStyle.amoledPureBlack;
    final isMinimal = style == NeodymUiStyle.cleanMinimalist;
    final isGlass = style == NeodymUiStyle.liquidGlass;
    final dynamicBackdrop = (isAmoled || isMinimal)
        ? LinearGradient(
            colors: [palette.backgroundMid, palette.backgroundMid],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(
                palette.backgroundTop,
                palette.primary,
                palette.isLight ? 0.22 : (style == NeodymUiStyle.materialTonal ? 0.42 : 0.36),
              )!,
              Color.lerp(
                palette.backgroundMid,
                palette.primary,
                palette.isLight ? 0.08 : 0.14,
              )!,
              Color.lerp(
                palette.backgroundBottom,
                palette.secondary,
                palette.isLight ? 0.10 : 0.18,
              )!,
            ],
            stops: const [0.0, 0.52, 1.0],
          );

    return Container(
      height: screenHeight,
      decoration: BoxDecoration(
        gradient: dynamicBackdrop,
      ),
      child: Stack(
        children: [
          if (isGlass) ...[
            Positioned(
              top: -80,
              left: -60,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.primary.withValues(alpha: 0.24),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 30,
              right: -80,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.secondary.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          StreamBuilder<NeodymTrack?>(
            stream: handler.currentTrackStream,
            initialData: handler.currentTrack,
            builder: (context, snapshot) {
              final track = snapshot.data;
              if (track == null) {
                return SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.noTrackPlaying,
                          style: TextStyle(color: palette.textPrimary),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.close),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final sourceTitle = controller.activeSourceName ?? track.album;

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  topPadding + 10,
                  24,
                  bottomPadding + 18,
                ),
                child: Column(
                  children: [
                    // 1. Top Header (left-aligned NOW PLAYING + source, right down-arrow)
                    _buildHeader(context, sourceTitle),

                    // 2. Large Responsive Square Album Cover (BorderRadius 20)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: _buildSquareArtwork(context, track),
                      ),
                    ),

                    // 3. Title, Artist + HI-RES LOSSLESS / HQ STREAM badge + circular buttons
                    _buildTrackInfoRow(context, track),
                    const SizedBox(height: 8),

                    // 3b. Isolated RepaintBoundary Audio Visualizer (Glowing Wave / Spectrum Bars / Circular Pulse)
                    _buildVisualizerSection(
                      context,
                      handler,
                      compact: screenHeight < 700,
                    ),
                    const SizedBox(height: 6),

                    // 4. Isolated RepaintBoundary Seekbar (0:19 / -3:09 + optional +/-5s Progressive Seek)
                    _IsolatedSeekBarSection(
                      handler: handler,
                      progressiveSeekEnabled:
                          controller.playerPrefs.progressiveSeek,
                    ),
                    const SizedBox(height: 12),

                    // 5. 5 Clean Primary Controls (Shuffle, Prev, Play/Pause, Next, Repeat)
                    _buildFiveControlsDeck(context, handler),
                    const SizedBox(height: 18),

                    // 6. Bottom Shortcut Bar (4 Labeled Circular Glass Buttons)
                    _buildBottomShortcuts(context, track),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String sourceTitle) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.nowPlayingHeading,
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sourceTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        LiquidGlassContainer(
          width: 40,
          height: 40,
          borderRadius: 20,
          onTap: () => Navigator.of(context).pop(),
          child: Center(
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 26,
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSquareArtwork(BuildContext context, NeodymTrack track) {
    final themeCtrl = NeodymThemeScope.of(context);
    final palette = NeodymThemeScope.paletteOf(context);
    final handler = controller.audioHandler;
    final artRadius = palette.geometry.heroArtworkRadius;
    final showArtGlow = palette.uiStyle != NeodymUiStyle.cleanMinimalist;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double artSize = constraints.biggest.shortestSide
            .clamp(0.0, 324.0)
            .toDouble();
        if (artSize <= 0) {
          return const SizedBox.shrink();
        }
        return Center(
          child: RepaintBoundary(
            child: ValueListenableBuilder<bool>(
              valueListenable: themeCtrl.animatedArtworkNotifier,
              builder: (context, animateEnabled, _) {
                final artChild = NeodymArtwork(
                  id: track.id,
                  artworkUrl: track.artworkUrl,
                  localArtworkPath: track.localArtworkPath,
                  size: artSize,
                  artworkSize: 480,
                  artworkQuality: FilterQuality.medium,
                  borderRadius: artRadius,
                  showGlow: showArtGlow,
                );
                if (!animateEnabled) return artChild;
                return StreamBuilder<bool>(
                  stream: handler.playingStream,
                  initialData: handler.isPlaying,
                  builder: (context, playingSnap) {
                    return _AnimatedCanvasArtwork(
                      active: playingSnap.data ?? false,
                      child: artChild,
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrackInfoRow(BuildContext context, NeodymTrack track) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isHiResLossless = track.isHiResOrLossless;
    final qualityLabel = isHiResLossless
        ? l10n.badgeHiResLossless
        : l10n.badgeHqStream;
    final badgeAccent = isHiResLossless
        ? NeodymColors.hiResGold
        : palette.primary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.push(
                        MaterialPageRoute<void>(
                          builder: (_) => ArtistDetailScreen(
                            controller: controller,
                            artistName: ArtistDetailScreen.primaryArtistName(
                              track.artist,
                            ),
                            initialAvatarUrl: track.artworkUrl,
                          ),
                        ),
                      );
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: palette.textMuted,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: badgeAccent.withValues(alpha: 0.55),
                        width: 0.9,
                      ),
                    ),
                    child: Text(
                      qualityLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: badgeAccent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        if (track.isOnline) ...[
          // Circular Offline Download / 0%-100% Progress / Offline-Pin Button
          RepaintBoundary(
            child: ListenableBuilder(
              listenable: Listenable.merge([
                controller,
                controller.storageCacheService.downloadProgressListenable,
              ]),
              builder: (context, _) {
                final isDownloaded = controller.isTrackDownloaded(track);
                final dlProgress = controller.storageCacheService
                    .downloadProgressFor(track.sourceId);

                if (dlProgress != null) {
                  return LiquidGlassContainer(
                    width: 44,
                    height: 44,
                    borderRadius: 22,
                    highlighted: true,
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              value: dlProgress,
                              strokeWidth: 2.2,
                              color: NeodymColors.mintGlow,
                            ),
                          ),
                          Text(
                            '${(dlProgress * 100).round()}%',
                            style: const TextStyle(
                              color: NeodymColors.mintGlow,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Tooltip(
                  message: isDownloaded
                      ? l10n.downloadedOffline
                      : l10n.downloadForOffline,
                  child: LiquidGlassContainer(
                    width: 44,
                    height: 44,
                    borderRadius: 22,
                    highlighted: isDownloaded,
                    onTap: isDownloaded
                        ? null
                        : () async {
                            final ok = await controller.downloadTrackOffline(
                              track,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? l10n.downloadSuccessSnack(track.title)
                                        : l10n.downloadFailedSnack,
                                  ),
                                ),
                              );
                            }
                          },
                    child: Center(
                      child: Icon(
                        isDownloaded
                            ? Icons.offline_pin_rounded
                            : Icons.download_rounded,
                        color: isDownloaded
                            ? NeodymColors.mintGlow
                            : palette.textPrimary,
                        size: 21,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
        ],
        // Circular Favorite Heart Button
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final isFav = controller.isFavorite(track.id);
            return Tooltip(
              message: isFav
                  ? l10n.removeFromLikedTooltip
                  : l10n.addToLikedTooltip,
              child: LiquidGlassContainer(
                width: 44,
                height: 44,
                borderRadius: 22,
                highlighted: isFav,
                onTap: () => controller.toggleFavorite(track),
                child: Center(
                  child: Icon(
                    isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFav
                        ? NeodymColors.plasmaMagenta
                        : palette.textPrimary,
                    size: 21,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 8),
        // Circular `⋮` Options Menu Button
        Tooltip(
          message: l10n.songOptionsTooltip,
          child: LiquidGlassContainer(
            width: 44,
            height: 44,
            borderRadius: 22,
            onTap: () => SongOptionsSheet.show(
              context,
              controller,
              track,
              onNavigateToArtist: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
                onNavigateToArtist?.call();
              },
            ),
            child: Center(
              child: Icon(
                Icons.more_vert_rounded,
                color: palette.textPrimary,
                size: 21,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVisualizerSection(
    BuildContext context,
    NeodymAudioHandler handler, {
    required bool compact,
  }) {
    final themeCtrl = NeodymThemeScope.of(context);
    return RepaintBoundary(
      child: ValueListenableBuilder<VisualizerStyle>(
        valueListenable: themeCtrl.visualizerStyleNotifier,
        builder: (context, style, _) {
          return StreamBuilder<bool>(
            stream: handler.playingStream,
            initialData: handler.isPlaying,
            builder: (context, playingSnap) {
              return NeodymAudioVisualizer(
                style: style,
                isPlaying: playingSnap.data ?? false,
                height: compact ? 32 : 46,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFiveControlsDeck(
    BuildContext context,
    NeodymAudioHandler handler,
  ) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // 1. Shuffle
        StreamBuilder<bool>(
          stream: handler.shuffleEnabledStream,
          initialData: handler.isShuffleEnabled,
          builder: (context, snapshot) {
            final enabled = snapshot.data ?? false;
            return IconButton(
              tooltip: l10n.shuffleTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: handler.toggleShuffle,
              icon: Icon(
                Icons.shuffle_rounded,
                size: 23,
                color: enabled ? palette.primary : palette.textMuted,
              ),
            );
          },
        ),
        // 2. Previous
        IconButton(
          tooltip: l10n.previousTooltip,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints.tightFor(width: 46, height: 46),
          onPressed: handler.skipToPrevious,
          icon: Icon(
            Icons.skip_previous_rounded,
            size: 36,
            color: palette.textPrimary,
          ),
        ),
        // 3. Polymorphic Primary Play / Pause Deck Button matching active UI Style
        StreamBuilder<bool>(
          stream: handler.playingStream,
          initialData: handler.isPlaying,
          builder: (context, snapshot) {
            final isPlaying = snapshot.data ?? false;
            final style = palette.uiStyle;
            final double btnWidth = switch (style) {
              NeodymUiStyle.materialTonal => 74.0,
              NeodymUiStyle.liquidGlass => 64.0,
              NeodymUiStyle.cleanMinimalist => 62.0,
              NeodymUiStyle.ytMusicModern || NeodymUiStyle.amoledPureBlack =>
                60.0,
            };
            final double btnHeight = switch (style) {
              NeodymUiStyle.materialTonal => 54.0,
              NeodymUiStyle.liquidGlass => 64.0,
              NeodymUiStyle.cleanMinimalist => 52.0,
              NeodymUiStyle.ytMusicModern || NeodymUiStyle.amoledPureBlack =>
                60.0,
            };
            final double btnRadius = switch (style) {
              NeodymUiStyle.ytMusicModern => 30.0,
              NeodymUiStyle.liquidGlass => 32.0,
              NeodymUiStyle.amoledPureBlack => 12.0,
              NeodymUiStyle.materialTonal => 27.0,
              NeodymUiStyle.cleanMinimalist => 4.0,
            };
            final Color iconColor = switch (style) {
              NeodymUiStyle.ytMusicModern => palette.textPrimary,
              NeodymUiStyle.liquidGlass => palette.onPrimary,
              NeodymUiStyle.amoledPureBlack => palette.primary,
              NeodymUiStyle.materialTonal => palette.onPrimary,
              NeodymUiStyle.cleanMinimalist => palette.backgroundMid,
            };
            final BoxDecoration decoration = switch (style) {
              NeodymUiStyle.ytMusicModern => BoxDecoration(
                color: palette.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(btnRadius),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.72),
                  width: 1.4,
                ),
              ),
              NeodymUiStyle.liquidGlass => BoxDecoration(
                gradient: palette.primaryGradient,
                borderRadius: BorderRadius.circular(btnRadius),
                boxShadow: [
                  BoxShadow(
                    color: palette.primary.withValues(alpha: 0.42),
                    blurRadius: 18,
                    spreadRadius: -2,
                  ),
                ],
              ),
              NeodymUiStyle.amoledPureBlack => BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(btnRadius),
                border: Border.all(color: palette.primary, width: 1.6),
                boxShadow: [
                  BoxShadow(
                    color: palette.primary.withValues(alpha: 0.30),
                    blurRadius: 14,
                    spreadRadius: -3,
                  ),
                ],
              ),
              NeodymUiStyle.materialTonal => BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(btnRadius),
              ),
              NeodymUiStyle.cleanMinimalist => BoxDecoration(
                color: palette.textPrimary,
                borderRadius: BorderRadius.circular(btnRadius),
              ),
            };

            return Container(
              width: btnWidth,
              height: btnHeight,
              decoration: decoration,
              child: IconButton(
                tooltip: isPlaying ? l10n.pauseTooltip : l10n.playTooltip,
                iconSize: style == NeodymUiStyle.materialTonal ||
                        style == NeodymUiStyle.cleanMinimalist
                    ? 34
                    : 36,
                padding: EdgeInsets.zero,
                onPressed: handler.togglePlayPause,
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: iconColor,
                ),
              ),
            );
          },
        ),
        // 4. Next
        IconButton(
          tooltip: l10n.nextTooltip,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints.tightFor(width: 46, height: 46),
          onPressed: handler.skipToNext,
          icon: Icon(
            Icons.skip_next_rounded,
            size: 36,
            color: palette.textPrimary,
          ),
        ),
        // 5. Repeat
        StreamBuilder<NeodymRepeatMode>(
          stream: handler.repeatModeStream,
          initialData: handler.currentRepeatMode,
          builder: (context, snapshot) {
            final mode = snapshot.data ?? NeodymRepeatMode.off;
            final icon = switch (mode) {
              NeodymRepeatMode.one => Icons.repeat_one_rounded,
              NeodymRepeatMode.all || NeodymRepeatMode.off => Icons.repeat_rounded,
            };
            final color = mode == NeodymRepeatMode.off
                ? palette.textMuted
                : palette.primary;
            return IconButton(
              tooltip: l10n.repeatTooltip(mode.name),
              visualDensity: VisualDensity.compact,
              onPressed: handler.cycleRepeatMode,
              icon: Icon(icon, size: 23, color: color),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBottomShortcuts(BuildContext context, NeodymTrack track) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: _CircularShortcutButton(
            icon: Icons.lyrics_outlined,
            label: l10n.shortcutLyrics,
            onTap: () => _showLyricsSheet(context, track),
          ),
        ),
        Expanded(
          child: _CircularShortcutButton(
            icon: Icons.queue_music_rounded,
            label: l10n.shortcutQueue,
            onTap: () => _showQueueSheet(context),
          ),
        ),
        Expanded(
          child: _CircularShortcutButton(
            icon: Icons.ios_share_rounded,
            label: l10n.shortcutShare,
            onTap: () => showShareSongCardDialog(context, track),
          ),
        ),
        // Sleep Timer with isolated ValueListenableBuilder so 1s ticks never rebuild parent!
        Expanded(
          child: RepaintBoundary(
            child: ValueListenableBuilder<Duration?>(
              valueListenable: controller.sleepTimerRemaining,
              builder: (context, remaining, _) {
                final active = remaining != null;
                final label = active
                    ? _formatCompactDuration(remaining)
                    : l10n.shortcutSleepTimer;
                return _CircularShortcutButton(
                  icon: active ? Icons.bedtime_rounded : Icons.bedtime_outlined,
                  label: label,
                  highlighted: active,
                  onTap: () => _showSleepTimerSheet(context),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  void _showLyricsSheet(BuildContext context, NeodymTrack track) {
    SyncedLyricsSheet.show(
      context,
      controller: controller,
      track: track,
    );
  }

  void _showSleepTimerSheet(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    const presets = [15, 30, 45, 60];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: palette.borderSubtle),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: ValueListenableBuilder<Duration?>(
              valueListenable: controller.sleepTimerRemaining,
              builder: (context, remaining, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.borderSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          l10n.sleepTimerTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (remaining != null)
                          Text(
                            l10n.sleepTimerActiveLabel(
                              _formatCompactDuration(remaining),
                            ),
                            style: TextStyle(
                              color: palette.primary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final mins in presets) ...[
                          Expanded(
                            child: LiquidGlassContainer(
                              borderRadius: 16,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              onTap: () {
                                controller.setSleepTimer(
                                  Duration(minutes: mins),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.sleepTimerSetSnack(mins)),
                                  ),
                                );
                              },
                              child: Center(
                                child: Text(
                                  l10n.sleepTimerMinutes(mins),
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (mins != presets.last) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    if (remaining != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () {
                            controller.cancelSleepTimer();
                            Navigator.of(sheetContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(l10n.sleepTimerCancelledSnack),
                              ),
                            );
                          },
                          child: Text(l10n.sleepTimerCancel),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showQueueSheet(BuildContext context) {
    final l10n = context.l10n;
    final handler = controller.audioHandler;
    final palette = NeodymThemeScope.paletteOf(context);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: palette.borderSubtle),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: StreamBuilder<List<MediaItem>>(
            stream: handler.queue,
            initialData: handler.queue.value,
            builder: (context, _) {
              return StreamBuilder<NeodymTrack?>(
                stream: handler.currentTrackStream,
                initialData: handler.currentTrack,
                builder: (context, currentSnap) {
                  final queue = handler.activeQueue;
                  final activeId = currentSnap.data?.id;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.borderSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                        child: Row(
                          children: [
                            Text(
                              l10n.upNextHeading,
                              style: TextStyle(
                                color: palette.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              l10n.trackCountLabel(queue.length),
                              style: TextStyle(
                                color: palette.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemExtent: 68.0,
                          itemCount: queue.length,
                          itemBuilder: (context, index) {
                            final item = queue[index];
                            final isCurrent = item.id == activeId;
                            return ListTile(
                              leading: NeodymArtwork(
                                id: item.id,
                                artworkUrl: item.artworkUrl,
                                localArtworkPath: item.localArtworkPath,
                                size: 44,
                                borderRadius: 10,
                                showGlow: isCurrent,
                              ),
                              title: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isCurrent
                                      ? palette.primary
                                      : palette.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                '${item.artist} • ${item.technicalSummary}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: HiResGlassBadge(track: item),
                              onTap: () {
                                handler.skipToQueueItem(index);
                                Navigator.of(sheetContext).pop();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

/// Completely isolated Seekbar + elapsed/remaining timer wrapped in [RepaintBoundary]
/// so high-frequency `positionDataStream` ticks NEVER rebuild NowPlayingSheet!
class _IsolatedSeekBarSection extends StatefulWidget {
  const _IsolatedSeekBarSection({
    required this.handler,
    this.progressiveSeekEnabled = false,
  });

  final NeodymAudioHandler handler;
  final bool progressiveSeekEnabled;

  @override
  State<_IsolatedSeekBarSection> createState() => _IsolatedSeekBarSectionState();
}

class _IsolatedSeekBarSectionState extends State<_IsolatedSeekBarSection> {
  double? _dragValueMs;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return RepaintBoundary(
      child: StreamBuilder<PositionData>(
        stream: widget.handler.positionDataStream,
        initialData: PositionData.zero,
        builder: (context, snapshot) {
          final data = snapshot.data ?? PositionData.zero;
          final durationMs = data.duration.inMilliseconds.toDouble();
          final safeMax = durationMs > 0 ? durationMs : 1.0;
          final currentMs =
              (_dragValueMs ?? data.position.inMilliseconds.toDouble()).clamp(
                0.0,
                safeMax,
              );
          final elapsed = Duration(milliseconds: currentMs.round());
          final remainingMs = (durationMs - currentMs).clamp(0.0, safeMax);
          final remaining = Duration(milliseconds: remainingMs.round());

          return Column(
            children: [
              SliderTheme(
                data: Theme.of(context).sliderTheme.copyWith(
                  trackHeight: switch (palette.uiStyle) {
                    NeodymUiStyle.materialTonal => 6.0,
                    NeodymUiStyle.cleanMinimalist => 2.0,
                    NeodymUiStyle.amoledPureBlack => 3.0,
                    NeodymUiStyle.ytMusicModern || NeodymUiStyle.liquidGlass =>
                      3.8,
                  },
                  activeTrackColor: palette.primary,
                  inactiveTrackColor: palette.textMuted.withValues(alpha: 0.28),
                  secondaryActiveTrackColor: palette.secondary.withValues(
                    alpha: 0.4,
                  ),
                  thumbColor: palette.isLight ? palette.primary : Colors.white,
                  thumbShape: RoundSliderThumbShape(
                    enabledThumbRadius: switch (palette.uiStyle) {
                      NeodymUiStyle.materialTonal => 7.0,
                      NeodymUiStyle.cleanMinimalist => 4.5,
                      NeodymUiStyle.ytMusicModern ||
                      NeodymUiStyle.liquidGlass ||
                      NeodymUiStyle.amoledPureBlack => 5.5,
                    },
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                ),
                child: Slider(
                  value: currentMs,
                  max: safeMax,
                  secondaryTrackValue: data.bufferedPosition.inMilliseconds
                      .toDouble()
                      .clamp(0.0, safeMax),
                  onChanged: (value) {
                    setState(() => _dragValueMs = value);
                  },
                  onChangeEnd: (value) async {
                    await widget.handler.seek(
                      Duration(milliseconds: value.round()),
                    );
                    if (mounted) {
                      setState(() => _dragValueMs = null);
                    }
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatCompactDuration(elapsed),
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (widget.progressiveSeekEnabled)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => widget.handler.seekRelative(
                              const Duration(seconds: -5),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              child: Text(
                                '-5s',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => widget.handler.seekRelative(
                              const Duration(seconds: 5),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              child: Text(
                                '+5s',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    Text(
                      '-${_formatCompactDuration(remaining)}',
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CircularShortcutButton extends StatelessWidget {
  const _CircularShortcutButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidGlassContainer(
                width: 48,
                height: 48,
                borderRadius: 24,
                highlighted: highlighted,
                child: Center(
                  child: Icon(
                    icon,
                    size: 21,
                    color: highlighted ? palette.primary : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: highlighted ? palette.primary : palette.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle zero-lag Canvas / Animated Artwork Ken-Burns breathing loop.
/// Stops completely when paused or when the battery-saving toggle is turned off.
class _AnimatedCanvasArtwork extends StatefulWidget {
  const _AnimatedCanvasArtwork({
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<_AnimatedCanvasArtwork> createState() => _AnimatedCanvasArtworkState();
}

class _AnimatedCanvasArtworkState extends State<_AnimatedCanvasArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    if (widget.active) {
      _anim.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedCanvasArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_anim.isAnimating) {
      _anim.repeat(reverse: true);
    } else if (!widget.active && _anim.isAnimating) {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final scale = 1.0 + (_anim.value * 0.032);
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}

/// Formats durations compactly without leading zero on minutes (`0:19`, `3:09`, `1:04:09`).
String _formatCompactDuration(Duration duration) {
  final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final mm = minutes.toString().padLeft(2, '0');
    return '$hours:$mm:$ss';
  }
  return '$minutes:$ss';
}

/// Reusable sheet to add a track to Liked Songs, an existing custom playlist,
/// or create a brand-new playlist.
Future<void> showAddToPlaylistDialog(
  BuildContext context,
  NeodymController controller,
  NeodymTrack track,
) async {
  final l10n = context.l10n;
  final palette = NeodymThemeScope.paletteOf(context);
  final playlists = [
    NeodymPlaylist(
      id: 'smart_liked',
      name: l10n.likedSongs,
      tracks: controller.likedSongs,
      isSmart: true,
    ),
    ...controller.customPlaylists,
  ];

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: palette.borderSubtle),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.addToPlaylist,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: palette.primaryGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    color: palette.onPrimary,
                  ),
                ),
                title: Text(
                  l10n.createNewPlaylist,
                  style: TextStyle(
                    color: palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await showCreatePlaylistDialog(
                    context,
                    controller,
                    initialTrack: track,
                  );
                },
              ),
              for (final playlist in playlists)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: palette.backgroundMid.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    child: Icon(
                      playlist.id == 'smart_liked'
                          ? Icons.favorite_rounded
                          : Icons.queue_music_rounded,
                      color: playlist.id == 'smart_liked'
                          ? NeodymColors.plasmaMagenta
                          : palette.primary,
                    ),
                  ),
                  title: Text(
                    playlist.name,
                    style: TextStyle(color: palette.textPrimary),
                  ),
                  subtitle: Text(
                    l10n.songCountLabel(playlist.tracks.length),
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () async {
                    final added = await controller.addTrackToPlaylist(
                      playlist.id,
                      track,
                    );
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            added
                                ? l10n.addedToPlaylistSnack(playlist.name)
                                : l10n.alreadyInPlaylistSnack(playlist.name),
                          ),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showCreatePlaylistDialog(
  BuildContext context,
  NeodymController controller, {
  NeodymTrack? initialTrack,
}) async {
  final l10n = context.l10n;
  final palette = NeodymThemeScope.paletteOf(context);
  final textController = TextEditingController();
  String? created;
  try {
    created = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.newPlaylistDialogTitle),
          content: TextField(
            controller: textController,
            autofocus: true,
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.newPlaylistHint,
              hintStyle: TextStyle(color: palette.textMuted),
              filled: true,
              fillColor: palette.backgroundMid.withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: palette.borderSubtle),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: palette.primary),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                final name = textController.text.trim();
                if (name.isNotEmpty) {
                  Navigator.of(dialogContext).pop(name);
                }
              },
              child: Text(l10n.create),
            ),
          ],
        );
      },
    );
  } finally {
    textController.dispose();
  }

  if (created != null && created.isNotEmpty) {
    await controller.createPlaylist(
      created,
      initial: initialTrack != null ? [initialTrack] : null,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.playlistCreatedSnack(created))),
      );
    }
  }
}
