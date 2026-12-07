import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/now_playing_sheet.dart';

/// 120fps-optimized translucent track row (no BackdropFilter inside scrolling
/// lists) supporting both local Hi-Res tracks and online YouTube Music / Spotify
/// tracks with one-tap Offline Download & progress indicator.
class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.controller,
    required this.onTap,
    this.trailingAction,
    this.leadingDragIndex,
    this.showPlayCount = false,
    this.horizontalMargin = 16,
  });

  final NeodymTrack track;
  final NeodymController controller;
  final VoidCallback onTap;
  final Widget? trailingAction;
  final int? leadingDragIndex;
  final bool showPlayCount;
  final double horizontalMargin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final handler = controller.audioHandler;
    final palette = NeodymThemeScope.paletteOf(context);
    final playCount = showPlayCount ? controller.playCountOf(track.id) : 0;
    final isDownloaded = controller.isTrackDownloaded(track);

    return StreamBuilder<NeodymTrack?>(
      stream: handler.currentTrackStream,
      initialData: handler.currentTrack,
      builder: (context, currentSnap) {
        final isActive = currentSnap.data?.id == track.id;

        return StreamBuilder<bool>(
          stream: handler.playingStream,
          initialData: handler.isPlaying,
          builder: (context, playingSnap) {
            final isPlaying = isActive && (playingSnap.data ?? false);
            final style = palette.uiStyle;
            final artRadius = palette.geometry.artworkRadius.clamp(3.0, 16.0);

            final rowContent = Row(
              children: [
                  if (leadingDragIndex != null) ...[
                    ReorderableDragStartListener(
                      index: leadingDragIndex!,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8, left: 2),
                        child: Icon(
                          Icons.drag_indicator_rounded,
                          size: 20,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                  ],
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      NeodymArtwork(
                        id: track.id,
                        artworkUrl: track.artworkUrl,
                        localArtworkPath: track.localArtworkPath,
                        size: 46,
                        borderRadius: artRadius,
                        showGlow:
                            isActive &&
                            (style == NeodymUiStyle.liquidGlass ||
                                style == NeodymUiStyle.amoledPureBlack),
                      ),
                      if (isActive)
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(artRadius),
                            color: Colors.black.withValues(alpha: 0.48),
                          ),
                          child: Center(
                            child: EqualizerPulse(
                              isPlaying: isPlaying,
                              size: 16,
                            ),
                          ),
                        ),
                      RepaintBoundary(
                        child: ValueListenableBuilder<int?>(
                          valueListenable: controller.resolvingTrackIdNotifier,
                          builder: (context, resolvingId, _) {
                            if (resolvingId != track.id) {
                              return const SizedBox.shrink();
                            }
                            return Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(artRadius),
                                color: Colors.black.withValues(alpha: 0.58),
                              ),
                              child: Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: palette.primary,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isActive
                                ? palette.primary
                                : palette.textPrimary,
                            fontSize: 14.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            HiResGlassBadge(track: track),
                            if (track.isExplicit) ...[
                              const SizedBox(width: 5),
                              const ExplicitBadge(size: 13),
                            ],
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                '${track.artist} • ${track.technicalSummary}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 11.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  RepaintBoundary(
                    child: ValueListenableBuilder<Map<String, double>>(
                      valueListenable: controller
                          .storageCacheService
                          .downloadProgressListenable,
                      builder: (context, progressMap, _) {
                        final dlProgress = track.sourceId == null
                            ? null
                            : progressMap[track.sourceId!];

                        if (dlProgress != null) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(dlProgress * 100).round()}%',
                                  style: const TextStyle(
                                    color: NeodymColors.mintGlow,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 5),
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    value: dlProgress,
                                    strokeWidth: 2.1,
                                    color: NeodymColors.mintGlow,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatDuration(track.duration),
                                  style: TextStyle(
                                    color: palette.textMuted,
                                    fontSize: 11.5,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                if (showPlayCount && playCount > 0) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '${playCount}x',
                                    style: TextStyle(
                                      color: palette.primary,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (track.isOnline && trailingAction == null) ...[
                              if (isDownloaded)
                                const Padding(
                                  padding: EdgeInsets.only(left: 5),
                                  child: Icon(
                                    Icons.offline_pin_rounded,
                                    size: 16,
                                    color: NeodymColors.mintGlow,
                                  ),
                                )
                              else
                                Padding(
                                  padding: const EdgeInsets.only(left: 2),
                                  child: IconButton(
                                    tooltip: l10n.downloadForOffline,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 30,
                                      height: 30,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.download_for_offline_outlined,
                                      size: 19,
                                      color: palette.textMuted,
                                    ),
                                    onPressed: () async {
                                      final ok = await controller
                                          .downloadTrackOffline(track);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              ok
                                                  ? l10n.downloadSuccessSnack(
                                                      track.title,
                                                    )
                                                  : l10n.downloadFailedSnack,
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  trailingAction ??
                      PopupMenuButton<String>(
                        color: palette.surface,
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: palette.textMuted,
                        ),
                        onSelected: (value) async {
                          if (value == 'next') {
                            await controller.playNext(track);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.playNextSnack(track.title)),
                                ),
                              );
                            }
                          } else if (value == 'radio') {
                            final count = await controller.startRadioForTrack(
                              track,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    count > 0
                                        ? l10n.radioStartedBasedOnSnack(
                                            track.title,
                                            count,
                                          )
                                        : l10n.radioUnavailableSnack,
                                  ),
                                ),
                              );
                            }
                          } else if (value == 'fav') {
                            await controller.toggleFavorite(track);
                          } else if (value == 'playlist') {
                            await showAddToPlaylistDialog(
                              context,
                              controller,
                              track,
                            );
                          } else if (value == 'download') {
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
                          } else if (value == 'remove_offline') {
                            await controller.removeOfflineDownload(track);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'next',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.playlist_play_rounded,
                                  size: 19,
                                  color: palette.primary,
                                ),
                                const SizedBox(width: 10),
                                Text(l10n.playNext),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'radio',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.radio_rounded,
                                  size: 19,
                                  color: palette.primary,
                                ),
                                const SizedBox(width: 10),
                                Text(l10n.actionStartRadio),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'fav',
                            child: Row(
                              children: [
                                Icon(
                                  controller.isFavorite(track.id)
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 19,
                                  color: NeodymColors.plasmaMagenta,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  controller.isFavorite(track.id)
                                      ? l10n.removeFromLikedTooltip
                                      : l10n.addToLikedTooltip,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'playlist',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.playlist_add_rounded,
                                  size: 19,
                                  color: palette.secondary,
                                ),
                                const SizedBox(width: 10),
                                Text(l10n.addToPlaylist),
                              ],
                            ),
                          ),
                          if (track.isOnline && !isDownloaded)
                            PopupMenuItem(
                              value: 'download',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.download_rounded,
                                    size: 19,
                                    color: NeodymColors.mintGlow,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(l10n.downloadForOffline),
                                ],
                              ),
                            )
                          else if (track.isOnline && isDownloaded)
                            PopupMenuItem(
                              value: 'remove_offline',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    size: 19,
                                    color: palette.textMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(l10n.removeOfflineDownload),
                                ],
                              ),
                            ),
                        ],
                      ),
                ],
              );

            // 5 distinct TrackTile layouts matching the active NeodymUiStyle
            if (style == NeodymUiStyle.liquidGlass) {
              return LiquidGlassContainer(
                height: 64,
                margin: EdgeInsets.symmetric(
                  horizontal: horizontalMargin,
                  vertical: 4.0,
                ),
                padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
                borderRadius: 20,
                adaptRadiusToStyle: false,
                highlighted: isActive,
                enableBlur: false,
                onTap: onTap,
                child: rowContent,
              );
            }

            if (style == NeodymUiStyle.amoledPureBlack) {
              final safeMargin = (horizontalMargin - 2).clamp(0.0, 16.0);
              return RepaintBoundary(
                child: Container(
                  height: 64,
                  margin: EdgeInsets.symmetric(
                    horizontal: safeMargin,
                    vertical: 3.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF050608),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive
                          ? palette.primary
                          : palette.primary.withValues(alpha: 0.22),
                      width: isActive ? 1.2 : 0.7,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
                        child: rowContent,
                      ),
                    ),
                  ),
                ),
              );
            }

            if (style == NeodymUiStyle.materialTonal) {
              final safeMargin = (horizontalMargin - 2).clamp(0.0, 16.0);
              return RepaintBoundary(
                child: Container(
                  height: 64,
                  margin: EdgeInsets.symmetric(
                    horizontal: safeMargin,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      palette.surface,
                      palette.primary,
                      isActive ? 0.22 : 0.07,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
                        child: rowContent,
                      ),
                    ),
                  ),
                ),
              );
            }

            if (style == NeodymUiStyle.cleanMinimalist) {
              final safeMargin = (horizontalMargin - 2).clamp(0.0, 16.0);
              return RepaintBoundary(
                child: Container(
                  height: 64,
                  margin: EdgeInsets.symmetric(
                    horizontal: safeMargin,
                    vertical: 2.0,
                  ),
                  decoration: BoxDecoration(
                    color: isActive ? palette.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(4),
                    border: isActive
                        ? Border.all(color: palette.primary, width: 1.2)
                        : Border(
                            bottom: BorderSide(
                              color: palette.borderSubtle,
                              width: 1.0,
                            ),
                          ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
                        child: rowContent,
                      ),
                    ),
                  ),
                ),
              );
            }

            // Neodym Studio: borderless open row with active left vertical accent bar
            final safeMargin = (horizontalMargin - 6).clamp(0.0, 16.0);
            return RepaintBoundary(
              child: Container(
                height: 66,
                margin: EdgeInsets.symmetric(
                  horizontal: safeMargin,
                  vertical: 2.0,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? palette.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
                      decoration: BoxDecoration(
                        border: isActive
                            ? Border(
                                left: BorderSide(
                                  color: palette.primary,
                                  width: 3.0,
                                ),
                              )
                            : Border(
                                bottom: BorderSide(
                                  color: palette.borderSubtle.withValues(
                                    alpha: 0.32,
                                  ),
                                  width: 0.6,
                                ),
                              ),
                      ),
                      child: rowContent,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
