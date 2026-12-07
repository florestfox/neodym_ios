import 'package:material_ui/material_ui.dart';
import 'package:neodym/l10n/app_localizations.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/track_tile.dart';

/// Displays an Album, Folder, Smart List, or Playlist with Liquid Glass header,
/// Play / Shuffle actions, drag-and-drop reordering (`ReorderableListView`) for
/// custom playlists, and the floating mini-player docked at the bottom.
class CollectionDetailScreen extends StatelessWidget {
  const CollectionDetailScreen.album({
    super.key,
    required this.controller,
    required NeodymAlbum this.album,
  }) : folder = null,
       playlistId = null;

  const CollectionDetailScreen.folder({
    super.key,
    required this.controller,
    required NeodymFolder this.folder,
  }) : album = null,
       playlistId = null;

  const CollectionDetailScreen.playlist({
    super.key,
    required this.controller,
    required String this.playlistId,
  }) : album = null,
       folder = null;

  final NeodymController controller;
  final NeodymAlbum? album;
  final NeodymFolder? folder;
  final String? playlistId;

  Future<void> _playWithFeedback(
    BuildContext context,
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
    String? sourceName,
  }) async {
    final l10n = context.l10n;
    final ok = await controller.playTracks(
      tracks,
      initialIndex: initialIndex,
      shuffle: shuffle,
      sourceName: sourceName,
    );
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    } else if (controller.lastPlaybackUsedPreviewFallback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(l10n.streamPreviewFallbackSnack),
        ),
      );
    }
  }

  String _resolvePlaylistTitle(AppLocalizations l10n, NeodymPlaylist? playlist) {
    if (playlist == null) return l10n.collectionDefaultTitle;
    return switch (playlist.id) {
      'smart_liked' => l10n.likedSongs,
      'smart_recent' => l10n.continueListening,
      'smart_added' => l10n.recentlyAdded,
      'smart_most_played' => l10n.mostPlayed,
      'smart_offline' => l10n.offlineDownloadsTitle,
      _ => playlist.name,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final playlist = playlistId == null
            ? null
            : controller.findPlaylistById(playlistId!);

        final title =
            album?.name ?? folder?.name ?? _resolvePlaylistTitle(l10n, playlist);
        final categoryLabel = album != null
            ? l10n.categoryAlbum
            : folder != null
            ? l10n.categoryFolder
            : playlist?.isSmart == true
            ? l10n.categorySmartList
            : l10n.categoryPlaylist;
        final subtitle = album != null
            ? album!.artist
            : folder != null
            ? folder!.path
            : playlist?.isSmart == true
            ? l10n.smartCollectionAuto
            : (playlist?.isSystem == true
                  ? l10n.devicePlaylistFull
                  : l10n.dragDropReorderHint);

        final tracks =
            album?.tracks ??
            folder?.tracks ??
            playlist?.tracks ??
            const <NeodymTrack>[];
        final artworkId =
            album?.artworkSongId ??
            folder?.coverSongId ??
            playlist?.coverSongId ??
            0;
        final totalDuration = tracks.fold(
          Duration.zero,
          (sum, t) => sum + t.duration,
        );
        final canReorder = playlist?.canReorder == true;
        final canRemoveTracks =
            playlist != null &&
            !playlist.isSystem &&
            (!playlist.isSmart || playlist.id == 'smart_liked');
        final showPlayCount = playlist?.id == 'smart_most_played';

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(gradient: palette.scaffoldGradient),
            child: Stack(
              children: [
                CustomScrollView(
                  slivers: [
                    SliverAppBar(
                      pinned: true,
                      backgroundColor: palette.surface,
                      scrolledUnderElevation: 0,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        child: LiquidGlassContainer(
                          borderRadius: 24,
                          padding: const EdgeInsets.all(16),
                          highlighted: true,
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  NeodymArtwork(
                                    id: artworkId,
                                    artworkUrl: playlist?.coverArtworkUrl,
                                    size: 102,
                                    borderRadius: 22,
                                    showGlow: true,
                                    icon: album != null
                                        ? Icons.album_rounded
                                        : folder != null
                                        ? Icons.folder_rounded
                                        : Icons.queue_music_rounded,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          categoryLabel,
                                          style: TextStyle(
                                            color: palette.primary,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.8,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.textPrimary,
                                            fontSize: 19,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          subtitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${l10n.songCountLabel(tracks.length)} • ${formatDuration(totalDuration)}',
                                          style: TextStyle(
                                            color: palette.textMuted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _GradientButton(
                                      icon: Icons.play_arrow_rounded,
                                      label: l10n.playAll,
                                      onPressed: tracks.isEmpty
                                          ? null
                                          : () => _playWithFeedback(
                                              context,
                                              tracks,
                                              sourceName: title,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _GlassOutlineButton(
                                      icon: Icons.shuffle_rounded,
                                      label: l10n.shuffle,
                                      onPressed: tracks.isEmpty
                                          ? null
                                          : () => _playWithFeedback(
                                              context,
                                              tracks,
                                              shuffle: true,
                                              sourceName: title,
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (tracks.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              l10n.emptyCollectionHint,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: palette.textSecondary,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),
                      )
                    else if (canReorder && playlist != null)
                      SliverToBoxAdapter(
                        child: ReorderableListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          itemCount: tracks.length,
                          onReorderItem: (oldIndex, newIndex) {
                            controller.reorderPlaylistTracks(
                              playlist.id,
                              oldIndex,
                              newIndex,
                            );
                          },
                          proxyDecorator: (child, index, animation) {
                            return Material(
                              color: Colors.transparent,
                              elevation: 10,
                              shadowColor: palette.primary.withValues(
                                alpha: 0.35,
                              ),
                              child: child,
                            );
                          },
                          itemBuilder: (context, index) {
                            final track = tracks[index];
                            return Container(
                              key: ValueKey('reorder_${playlist.id}_${track.id}'),
                              child: TrackTile(
                                track: track,
                                controller: controller,
                                leadingDragIndex: index,
                                onTap: () => _playWithFeedback(
                                  context,
                                  tracks,
                                  initialIndex: index,
                                ),
                                trailingAction: IconButton(
                                  tooltip: l10n.removeFromPlaylistTooltip,
                                  onPressed: () =>
                                      controller.removeTrackFromPlaylist(
                                        playlist.id,
                                        track,
                                      ),
                                  icon: Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 20,
                                    color: palette.textMuted,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      )
                    else
                      SliverFixedExtentList.builder(
                        itemExtent: 72.0,
                        itemCount: tracks.length,
                        itemBuilder: (context, index) {
                          final track = tracks[index];
                          return TrackTile(
                            track: track,
                            controller: controller,
                            showPlayCount: showPlayCount,
                            onTap: () => _playWithFeedback(
                              context,
                              tracks,
                              initialIndex: index,
                              sourceName: title,
                            ),
                            trailingAction: canRemoveTracks
                                ? IconButton(
                                    tooltip: l10n.remove,
                                    onPressed: () =>
                                        controller.removeTrackFromPlaylist(
                                          playlist.id,
                                          track,
                                        ),
                                    icon: Icon(
                                      Icons.remove_circle_outline_rounded,
                                      size: 20,
                                      color: palette.textMuted,
                                    ),
                                  )
                                : null,
                          );
                        },
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 144)),
                  ],
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    top: false,
                    child: FloatingMiniPlayer(controller: controller),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            gradient: palette.primaryGradient,
            borderRadius: BorderRadius.circular(15),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: palette.primary.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: palette.onPrimary, size: 22),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  color: palette.onPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassOutlineButton extends StatelessWidget {
  const _GlassOutlineButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: LiquidGlassContainer(
        height: 46,
        borderRadius: 15,
        onTap: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: palette.primary, size: 19),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
