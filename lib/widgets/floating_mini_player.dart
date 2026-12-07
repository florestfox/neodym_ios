import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/now_playing_sheet.dart';

/// Polymorphic multi-theme mini-player adapting its physical silhouette across all
/// 5 [NeodymUiStyle] modes:
/// - **Neodym Studio**: flush edge-to-edge docked console strip with top progress bar
/// - **Liquid Glass**: floating stadium capsule pill (`999px`) with circular art & glowing play pill
/// - **AMOLED Pure Black**: pitch-black `#000000` neon-outlined cyber deck (`10px`)
/// - **Material Tonal**: expressive borderless M3 `28px` squircle card with squircle Play FAB
/// - **Clean Minimalist**: sharp `4px` architectural rectangular block with flat square controls
class FloatingMiniPlayer extends StatelessWidget {
  const FloatingMiniPlayer({
    super.key,
    required this.controller,
    this.bottomMargin = 12,
    this.hasBottomNavBelow = false,
    this.onNavigateToArtist,
  });

  final NeodymController controller;
  final double bottomMargin;
  final bool hasBottomNavBelow;
  final VoidCallback? onNavigateToArtist;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final handler = controller.audioHandler;
    final palette = NeodymThemeScope.paletteOf(context);
    final style = palette.uiStyle;
    final isStudioDocked =
        style == NeodymUiStyle.ytMusicModern && hasBottomNavBelow;
    final isLiquidGlass = style == NeodymUiStyle.liquidGlass;
    final isAmoled = style == NeodymUiStyle.amoledPureBlack;
    final isTonal = style == NeodymUiStyle.materialTonal;
    final isMinimal = style == NeodymUiStyle.cleanMinimalist;

    final double radius = switch (style) {
      NeodymUiStyle.ytMusicModern => isStudioDocked ? 0.0 : 12.0,
      NeodymUiStyle.liquidGlass => 999.0,
      NeodymUiStyle.amoledPureBlack => 10.0,
      NeodymUiStyle.materialTonal => 28.0,
      NeodymUiStyle.cleanMinimalist => 4.0,
    };

    final double artRadius = switch (style) {
      NeodymUiStyle.ytMusicModern => 8.0,
      NeodymUiStyle.liquidGlass => 22.0,
      NeodymUiStyle.amoledPureBlack => 6.0,
      NeodymUiStyle.materialTonal => 16.0,
      NeodymUiStyle.cleanMinimalist => 3.0,
    };

    final EdgeInsets outerPadding = isStudioDocked
        ? EdgeInsets.zero
        : EdgeInsets.fromLTRB(
            isLiquidGlass ? 12 : 10,
            0,
            isLiquidGlass ? 12 : 10,
            bottomMargin,
          );

    return StreamBuilder<NeodymTrack?>(
      stream: handler.currentTrackStream,
      initialData: handler.currentTrack,
      builder: (context, trackSnapshot) {
        final track = trackSnapshot.data;
        if (track == null) {
          return const SizedBox.shrink();
        }

        final rowBody = Padding(
          padding: EdgeInsets.fromLTRB(
            isStudioDocked ? 12 : 10,
            8,
            isStudioDocked ? 10 : 8,
            8,
          ),
          child: Row(
            children: [
              NeodymArtwork(
                id: track.id,
                artworkUrl: track.artworkUrl,
                localArtworkPath: track.localArtworkPath,
                size: 44,
                borderRadius: artRadius,
                showGlow: isLiquidGlass || isAmoled,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          flex: 0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 74),
                            child: HiResGlassBadge(track: track),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  final liked = controller.isFavorite(track.id);
                  return IconButton(
                    tooltip: l10n.likedSongs,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 36,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => controller.toggleFavorite(track),
                    icon: Icon(
                      liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 20,
                      color: liked ? palette.primary : palette.textPrimary,
                    ),
                  );
                },
              ),
              const SizedBox(width: 2),
              RepaintBoundary(
                child: ValueListenableBuilder<bool>(
                  valueListenable: controller.isResolvingStreamNotifier,
                  builder: (context, resolving, _) {
                    return StreamBuilder<bool>(
                      stream: handler.playingStream,
                      initialData: handler.isPlaying,
                      builder: (context, playingSnapshot) {
                        final isPlaying = playingSnapshot.data ?? false;
                        final double playW = isTonal
                            ? 44
                            : (isLiquidGlass ? 42 : 38);
                        final double playH = isTonal ? 40 : 38;
                        final double playRadius = switch (style) {
                          NeodymUiStyle.ytMusicModern => 19.0,
                          NeodymUiStyle.liquidGlass => 999.0,
                          NeodymUiStyle.amoledPureBlack => 10.0,
                          NeodymUiStyle.materialTonal => 16.0,
                          NeodymUiStyle.cleanMinimalist => 4.0,
                        };
                        final Color playIconColor = isAmoled
                            ? palette.primary
                            : (isMinimal
                                  ? palette.backgroundMid
                                  : palette.onPrimary);
                        return Container(
                          width: playW,
                          height: playH,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(playRadius),
                            gradient: isLiquidGlass
                                ? palette.primaryGradient
                                : null,
                            color: isLiquidGlass
                                ? null
                                : (isAmoled
                                      ? Colors.black
                                      : (isMinimal
                                            ? palette.textPrimary
                                            : palette.primary)),
                            border: isAmoled
                                ? Border.all(
                                    color: palette.primary,
                                    width: 1.3,
                                  )
                                : null,
                            boxShadow: isLiquidGlass
                                ? [
                                    BoxShadow(
                                      color: palette.primary.withValues(
                                        alpha: 0.38,
                                      ),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
                          ),
                          child: resolving
                              ? Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: playIconColor,
                                  ),
                                )
                              : IconButton(
                                  tooltip: isPlaying
                                      ? l10n.pauseTooltip
                                      : l10n.playTooltip,
                                  padding: EdgeInsets.zero,
                                  onPressed: handler.togglePlayPause,
                                  icon: Icon(
                                    isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: playIconColor,
                                    size: 23,
                                  ),
                                ),
                        );
                      },
                    );
                  },
                ),
              ),
              IconButton(
                tooltip: l10n.nextTooltip,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 36,
                ),
                visualDensity: VisualDensity.compact,
                onPressed: handler.skipToNext,
                icon: Icon(
                  Icons.skip_next_rounded,
                  size: 22,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
        );

        final progressLine = _MiniProgressLine(
          handler: handler,
          height: isTonal ? 4.0 : (isMinimal ? 3.0 : 2.5),
          solidFlat: isMinimal,
        );

        final innerColumn = Column(
          mainAxisSize: MainAxisSize.min,
          children: isStudioDocked
              ? [progressLine, rowBody]
              : [rowBody, progressLine],
        );

        Widget shell;
        if (isStudioDocked) {
          shell = DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(palette.surface, palette.primary, 0.14),
              border: Border(
                top: BorderSide(color: palette.borderSubtle, width: 0.8),
              ),
            ),
            child: innerColumn,
          );
        } else {
          shell = LiquidGlassContainer(
            borderRadius: radius,
            adaptRadiusToStyle: false,
            highlighted: isLiquidGlass || isAmoled,
            enableBlur: isLiquidGlass,
            tintColor: isLiquidGlass
                ? null
                : (isAmoled
                      ? Colors.black
                      : (isMinimal
                            ? palette.surface
                            : Color.lerp(
                                palette.surface,
                                palette.primary,
                                isTonal ? 0.22 : 0.18,
                              ))),
            borderColor: isLiquidGlass || isTonal
                ? null
                : (isAmoled
                      ? palette.primary.withValues(alpha: 0.85)
                      : (isMinimal
                            ? palette.borderSubtle
                            : palette.primary.withValues(alpha: 0.34))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: innerColumn,
            ),
          );
        }

        return Padding(
          padding: outerPadding,
          child: GestureDetector(
            onTap: () => NowPlayingSheet.show(
              context,
              controller,
              onNavigateToArtist: onNavigateToArtist,
            ),
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity < -250) {
                handler.skipToNext();
              } else if (velocity > 250) {
                handler.skipToPrevious();
              }
            },
            child: shell,
          ),
        );
      },
    );
  }
}

class _MiniProgressLine extends StatelessWidget {
  const _MiniProgressLine({
    required this.handler,
    this.height = 2.5,
    this.solidFlat = false,
  });

  final NeodymAudioHandler handler;
  final double height;
  final bool solidFlat;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return RepaintBoundary(
      child: StreamBuilder<PositionData>(
        stream: handler.positionDataStream,
        initialData: PositionData.zero,
        builder: (context, snapshot) {
          final data = snapshot.data ?? PositionData.zero;
          final totalMs = data.duration.inMilliseconds;
          final progress = totalMs > 0
              ? (data.position.inMilliseconds / totalMs).clamp(0.0, 1.0)
              : 0.0;

          return SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              children: [
                Container(
                  color: palette.borderSubtle.withValues(alpha: 0.5),
                ),
                FractionallySizedBox(
                  widthFactor: progress,
                  child: Container(
                    decoration: BoxDecoration(
                      color: solidFlat ? palette.primary : null,
                      gradient: solidFlat ? null : palette.primaryGradient,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
