import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/screens/equalizer_screen.dart';
import 'package:neodym/screens/listen_together_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/now_playing_sheet.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

String _buildNeodymTrackShareLink(NeodymTrack track) {
  if (track.isOnline && track.sourceId != null && track.sourceId!.isNotEmpty) {
    final sid = track.sourceId!;
    if (sid.startsWith('dz_')) {
      return 'https://www.deezer.com/track/${sid.substring(3)}';
    }
    if (sid.startsWith('sp_')) {
      return 'https://open.spotify.com/track/${sid.substring(3)}';
    }
    if (sid.startsWith('am_')) {
      return 'https://music.apple.com/song/${sid.substring(3)}';
    }
    if (sid.startsWith('sc_')) {
      final q = Uri.encodeQueryComponent('${track.title} ${track.artist}');
      return 'https://soundcloud.com/search?q=$q';
    }
    return 'https://music.youtube.com/watch?v=$sid';
  }
  return '${track.title} — ${track.artist} (${track.technicalSummary})';
}

/// Draggable Modal Bottom Sheet triggered from the `⋮` button on Now Playing.
///
/// Features:
/// - Drag handle + wide pill-shaped media Volume slider at top
/// - 3-column Quick Actions Grid: Start Radio, Add to Playlist, Copy Link, Share Song Card
/// - Group 1 Card: View Artist, Add to Library, Pin to Speed Dial
/// - Standalone Card: Download (save online track for offline play)
/// - Group 2 Card: Details, Equalizer, System Equalizer, Advanced (Tempo 0.5x–2.0x & Pitch)
class SongOptionsSheet extends StatefulWidget {
  const SongOptionsSheet({
    super.key,
    required this.controller,
    required this.track,
    this.onNavigateToArtist,
  });

  final NeodymController controller;
  final NeodymTrack track;
  final VoidCallback? onNavigateToArtist;

  static Future<void> show(
    BuildContext context,
    NeodymController controller,
    NeodymTrack track, {
    VoidCallback? onNavigateToArtist,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SongOptionsSheet(
        controller: controller,
        track: track,
        onNavigateToArtist: onNavigateToArtist,
      ),
    );
  }

  @override
  State<SongOptionsSheet> createState() => _SongOptionsSheetState();
}

class _SongOptionsSheetState extends State<SongOptionsSheet> {
  double _volume = 0.7;

  @override
  void initState() {
    super.initState();
    _volume = widget.controller.audioHandler.currentVolume;
    _syncVolume();
  }

  Future<void> _syncVolume() async {
    final current = await widget.controller.audioHandler.syncSystemVolume();
    if (mounted) {
      setState(() => _volume = current);
    }
  }

  String _trackShareLink(NeodymTrack track) => _buildNeodymTrackShareLink(track);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final track = widget.track;

    return DraggableScrollableSheet(
      initialChildSize: 0.76,
      minChildSize: 0.48,
      maxChildSize: 0.94,
      expand: false,
      builder: (sheetContext, scrollController) {
        return Container(
          decoration: BoxDecoration(
            gradient: palette.scaffoldGradient,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: palette.borderSubtle, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: ListenableBuilder(
              listenable: Listenable.merge([
                widget.controller,
                widget.controller.storageCacheService,
                widget.controller.storageCacheService.downloadProgressListenable,
              ]),
              builder: (context, _) {
                final isLiked = widget.controller.isFavorite(track.id);
                final isPinned = widget.controller.isPinnedToSpeedDial(track.id);
                final isDownloaded = widget.controller.isTrackDownloaded(track);
                final dlProgress = widget.controller.storageCacheService
                    .downloadProgressFor(track.sourceId);

                return ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                  children: [
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 44,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: palette.textMuted.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Wide Pill-Shaped Volume Slider
                    _PillVolumeSlider(
                      volume: _volume,
                      onChanged: (value) {
                        setState(() => _volume = value);
                        widget.controller.audioHandler.setMediaVolume(value);
                      },
                    ),
                    const SizedBox(height: 16),

                    // Compact Track Summary Header
                    Row(
                      children: [
                        NeodymArtwork(
                          id: track.id,
                          artworkUrl: track.artworkUrl,
                          localArtworkPath: track.localArtworkPath,
                          size: 46,
                          borderRadius: 12,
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
                                  color: palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${track.artist} • ${track.technicalSummary}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 3-Column Quick Actions Grid
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.15,
                      children: [
                        _QuickActionTile(
                          icon: Icons.radio_rounded,
                          label: l10n.actionStartRadio,
                          onTap: () async {
                            Navigator.of(sheetContext).pop();
                            final count = await widget.controller
                                .startRadioForTrack(track);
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
                          },
                        ),
                        _QuickActionTile(
                          icon: Icons.playlist_add_rounded,
                          label: l10n.addToPlaylist,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            showAddToPlaylistDialog(
                              context,
                              widget.controller,
                              track,
                            );
                          },
                        ),
                        _QuickActionTile(
                          icon: Icons.link_rounded,
                          label: l10n.actionCopyLink,
                          onTap: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _trackShareLink(track)),
                            );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.linkCopiedSnack)),
                              );
                            }
                          },
                        ),
                        _QuickActionTile(
                          icon: Icons.ios_share_rounded,
                          label: l10n.actionShareSongCard,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            showShareSongCardDialog(context, track);
                          },
                        ),
                        _QuickActionTile(
                          icon: Icons.groups_rounded,
                          label: l10n.listenTogetherTitle,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ListenTogetherScreen(
                                  controller: widget.controller,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Group 1 Card: View Artist, Add to Library, Pin to Speed Dial
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          _MenuRow(
                            icon: Icons.person_search_rounded,
                            label: l10n.actionViewArtist,
                            subtitle: track.artist,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              ArtistDetailScreen.open(
                                context,
                                controller: widget.controller,
                                artistName: track.artist,
                                initialAvatarUrl: track.artworkUrl,
                              );
                            },
                          ),
                          _RowDivider(),
                          _MenuRow(
                            icon: isLiked
                                ? Icons.library_add_check_rounded
                                : Icons.library_add_rounded,
                            accent: isLiked
                                ? NeodymColors.plasmaMagenta
                                : null,
                            label: isLiked
                                ? l10n.actionSavedInLibrary
                                : l10n.actionAddToLibrary,
                            onTap: () async {
                              await widget.controller.toggleFavorite(track);
                            },
                          ),
                          _RowDivider(),
                          _MenuRow(
                            icon: isPinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            accent: isPinned ? palette.primary : null,
                            label: isPinned
                                ? l10n.actionUnpinSpeedDial
                                : l10n.actionPinToSpeedDial,
                            onTap: () async {
                              final nowPinned = await widget.controller
                                  .togglePinToSpeedDial(track);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      nowPinned
                                          ? l10n.pinnedSpeedDialSnack(
                                              track.title,
                                            )
                                          : l10n.unpinnedSpeedDialSnack(
                                              track.title,
                                            ),
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Standalone Download Card
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      highlighted: track.isOnline && !isDownloaded,
                      child: _MenuRow(
                        icon: isDownloaded
                            ? Icons.offline_pin_rounded
                            : Icons.download_rounded,
                        accent: NeodymColors.mintGlow,
                        label: !track.isOnline
                            ? l10n.actionLocalFileReady
                            : (isDownloaded
                                  ? l10n.downloadedOffline
                                  : l10n.actionDownload),
                        trailing: dlProgress != null
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${(dlProgress * 100).round()}%',
                                    style: const TextStyle(
                                      color: NeodymColors.mintGlow,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      value: dlProgress,
                                      strokeWidth: 2.2,
                                      color: NeodymColors.mintGlow,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                        onTap: (!track.isOnline || isDownloaded || dlProgress != null)
                            ? null
                            : () async {
                                final ok = await widget.controller
                                    .downloadTrackOffline(track);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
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
                    const SizedBox(height: 12),

                    // Group 2 Card: Details, Equalizer, System Equalizer, Advanced
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          _MenuRow(
                            icon: Icons.info_outline_rounded,
                            label: l10n.actionDetails,
                            subtitle: track.technicalSummary,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _showTrackDetailsDialog(context, track);
                            },
                          ),
                          _RowDivider(),
                          _MenuRow(
                            icon: Icons.equalizer_rounded,
                            label: l10n.actionEqualizer,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => EqualizerScreen(
                                    controller: widget.controller,
                                  ),
                                ),
                              );
                            },
                          ),
                          _RowDivider(),
                          _MenuRow(
                            icon: Icons.tune_rounded,
                            label: l10n.actionSystemEqualizer,
                            onTap: () async {
                              final opened = await widget
                                  .controller
                                  .audioHandler
                                  .openSystemEqualizer();
                              if (!opened && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      l10n.systemEqUnavailableSnack,
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          _RowDivider(),
                          _MenuRow(
                            icon: Icons.speed_rounded,
                            label: l10n.actionAdvanced,
                            subtitle:
                                '${widget.controller.audioHandler.playbackSpeed.toStringAsFixed(2)}x • Pitch ${widget.controller.audioHandler.playbackPitch.toStringAsFixed(2)}x',
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _showAdvancedAudioSheet(
                                context,
                                widget.controller,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showTrackDetailsDialog(BuildContext context, NeodymTrack track) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final tech = track.techInfo;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.trackDetailsTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailLine(label: l10n.detailCodec, value: track.effectiveCodec),
              _DetailLine(
                label: l10n.detailBitDepth,
                value: tech?.bitDepth != null ? '${tech!.bitDepth}-bit' : '—',
              ),
              _DetailLine(
                label: l10n.detailSampleRate,
                value: tech?.sampleRateHz != null
                    ? '${tech!.sampleRateHz} Hz (${tech.sampleRateLabel})'
                    : '—',
              ),
              _DetailLine(
                label: l10n.detailBitrate,
                value: tech?.bitrateKbps != null
                    ? '${tech!.bitrateKbps} kbps'
                    : '—',
              ),
              _DetailLine(
                label: l10n.detailDuration,
                value: formatDuration(track.duration),
              ),
              _DetailLine(
                label: l10n.detailSource,
                value: track.filePath.isNotEmpty
                    ? track.filePath
                    : (track.isOnline &&
                              track.sourceId != null &&
                              track.sourceId!.isNotEmpty
                          ? _trackShareLink(track)
                          : track.album),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: palette.primary,
                foregroundColor: palette.onPrimary,
              ),
              child: Text(l10n.close),
            ),
          ],
        );
      },
    );
  }

  void _showAdvancedAudioSheet(
    BuildContext context,
    NeodymController controller,
  ) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final handler = controller.audioHandler;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: palette.borderSubtle),
      ),
      builder: (sheetContext) {
        final prefs = controller.playerPrefs;
        return SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: prefs,
            builder: (context, _) {
              final varispeedOn = prefs.enableVarispeed;
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.advancedAudioTitle,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await handler.setPlaybackSpeed(1.0);
                            await handler.setPlaybackPitch(1.0);
                          },
                          child: Text(l10n.resetDefaults),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.paVarispeedTitle,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      value: varispeedOn,
                      onChanged: prefs.setEnableVarispeed,
                    ),
                    const SizedBox(height: 6),
                    StreamBuilder<double>(
                      stream: handler.playbackSpeedStream,
                      initialData: handler.playbackSpeed,
                      builder: (context, snap) {
                        final speed = (snap.data ?? 1.0).clamp(0.5, 2.0);
                        return Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  l10n.tempoLabel,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${speed.toStringAsFixed(2)}x',
                                  style: TextStyle(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            Slider(
                              value: speed,
                              min: 0.5,
                              max: 2.0,
                              divisions: 30,
                              onChanged: varispeedOn
                                  ? handler.setPlaybackSpeed
                                  : null,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    StreamBuilder<double>(
                      stream: handler.playbackPitchStream,
                      initialData: handler.playbackPitch,
                      builder: (context, snap) {
                        final pitch = (snap.data ?? 1.0).clamp(0.5, 2.0);
                        return Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  l10n.pitchLabel,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${pitch.toStringAsFixed(2)}x',
                                  style: TextStyle(
                                    color: palette.secondary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            Slider(
                              value: pitch,
                              min: 0.5,
                              max: 2.0,
                              divisions: 30,
                              onChanged: varispeedOn
                                  ? handler.setPlaybackPitch
                                  : null,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Spotify-style Share Song Card Studio:
/// - Renders an aesthetic card preview (HD album art, bold title, artist,
///   optional selected lyrics, quality/platform badge, 5 selectable card color
///   themes, and "Listening on Neodym" watermark) inside a [RepaintBoundary].
/// - Captures a crisp 3.0x PNG via `boundary.toImage(pixelRatio: 3.0)` +
///   `toByteData(format: ui.ImageByteFormat.png)` and shares via [SharePlus].
Future<void> showShareSongCardDialog(
  BuildContext context,
  NeodymTrack track, {
  List<String>? selectedLyrics,
}) async {
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.80),
    builder: (dialogContext) {
      return _ShareSongCardStudioDialog(
        parentContext: context,
        track: track,
        selectedLyrics: selectedLyrics,
      );
    },
  );
}

class _CardBackdropTheme {
  const _CardBackdropTheme({
    required this.name,
    required this.top,
    required this.bottom,
    required this.accent,
  });

  final String name;
  final Color top;
  final Color bottom;
  final Color accent;
}

const List<_CardBackdropTheme> _kCardThemes = [
  _CardBackdropTheme(
    name: 'Neodym Cyan',
    top: Color(0xFF0B1D36),
    bottom: Color(0xFF070B16),
    accent: Color(0xFF00E5FF),
  ),
  _CardBackdropTheme(
    name: 'Sunset Terracotta',
    top: Color(0xFF3A1A16),
    bottom: Color(0xFF140A09),
    accent: Color(0xFFE8744F),
  ),
  _CardBackdropTheme(
    name: 'Deep Violet',
    top: Color(0xFF281246),
    bottom: Color(0xFF0D071A),
    accent: Color(0xFFA855F7),
  ),
  _CardBackdropTheme(
    name: 'Emerald Studio',
    top: Color(0xFF0A2E25),
    bottom: Color(0xFF051210),
    accent: Color(0xFF10F5A0),
  ),
  _CardBackdropTheme(
    name: 'Obsidian Pure',
    top: Color(0xFF1A1E28),
    bottom: Color(0xFF050608),
    accent: Color(0xFFE2E8F0),
  ),
];

class _ShareSongCardStudioDialog extends StatefulWidget {
  const _ShareSongCardStudioDialog({
    required this.parentContext,
    required this.track,
    this.selectedLyrics,
  });

  final BuildContext parentContext;
  final NeodymTrack track;
  final List<String>? selectedLyrics;

  @override
  State<_ShareSongCardStudioDialog> createState() =>
      _ShareSongCardStudioDialogState();
}

class _ShareSongCardStudioDialogState
    extends State<_ShareSongCardStudioDialog> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  int _themeIndex = 0;
  bool _isExporting = false;
  Uint8List? _preloadedArtwork;

  @override
  void initState() {
    super.initState();
    _preloadHdArtwork();
  }

  Future<void> _preloadHdArtwork() async {
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return;
    final track = widget.track;

    try {
      final localArt = track.localArtworkPath;
      if (localArt != null && localArt.isNotEmpty) {
        final f = File(localArt);
        if (f.existsSync()) {
          final bytes = await f.readAsBytes();
          if (mounted && bytes.isNotEmpty) {
            setState(() => _preloadedArtwork = bytes);
            return;
          }
        }
      }

      if (!track.isOnline &&
          track.id > 0 &&
          (Platform.isAndroid || Platform.isIOS)) {
        final bytes = await OnAudioQuery().queryArtwork(
          track.id,
          ArtworkType.AUDIO,
          format: ArtworkFormat.JPEG,
          size: 600,
        );
        if (mounted && bytes != null && bytes.isNotEmpty) {
          setState(() => _preloadedArtwork = bytes);
          return;
        }
      }

      final url = track.artworkUrl?.trim();
      if (url != null && url.startsWith('http')) {
        final res = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 6));
        if (mounted && res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          setState(() => _preloadedArtwork = res.bodyBytes);
        }
      }
    } catch (_) {}
  }

  String _buildShareText() {
    final track = widget.track;
    final lyrics = widget.selectedLyrics;
    final hasLyrics = lyrics != null && lyrics.isNotEmpty;
    final lyricsSnippet = hasLyrics
        ? lyrics.map((l) => '“$l”').join('\n')
        : null;
    final baseInfo =
        track.isOnline &&
            track.sourceId != null &&
            track.sourceId!.isNotEmpty
        ? '${track.title} — ${track.artist}\n${_buildNeodymTrackShareLink(track)}\n#Neodym'
        : '${track.title} — ${track.artist} (${track.technicalSummary})\n#Neodym Hi-Res Audio';
    return lyricsSnippet != null ? '$lyricsSnippet\n\n$baseInfo' : baseInfo;
  }

  Future<void> _shareAsPng() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      await WidgetsBinding.instance.endOfFrame;
      final ctx = _cardBoundaryKey.currentContext;
      final boundary = ctx?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final uiImage = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      uiImage.dispose();
      if (byteData == null) return;

      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final pngPath = p.join(
        tempDir.path,
        'neodym_song_card_${widget.track.id.abs()}.png',
      );
      final pngFile = File(pngPath);
      await pngFile.writeAsBytes(pngBytes, flush: true);

      final shareText = _buildShareText();
      if (mounted) {
        Navigator.of(context).pop();
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              pngFile.path,
              mimeType: 'image/png',
              name: 'neodym_card.png',
            ),
          ],
          text: shareText,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Widget _buildCardArtwork(double size, double radius, Color accent) {
    final bytes = _preloadedArtwork;
    if (bytes != null && bytes.isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.4),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.48),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 1),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
        ),
      );
    }

    return NeodymArtwork(
      id: widget.track.id,
      artworkUrl: widget.track.artworkUrl,
      localArtworkPath: widget.track.localArtworkPath,
      size: size,
      artworkSize: 480,
      artworkQuality: FilterQuality.medium,
      borderRadius: radius,
      showGlow: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final track = widget.track;
    final selectedLyrics = widget.selectedLyrics;
    final hasLyrics = selectedLyrics != null && selectedLyrics.isNotEmpty;
    final cardTheme = _kCardThemes[_themeIndex];
    final shellBg = palette.isLight
        ? const Color(0xFFF6F8FD)
        : const Color(0xFF0E121D);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: shellBg,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: palette.borderSubtle),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Capturable High-Res PNG Song Card
              RepaintBoundary(
                key: _cardBoundaryKey,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [cardTheme.top, cardTheme.bottom],
                    ),
                    border: Border.all(
                      color: cardTheme.accent.withValues(alpha: 0.45),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasLyrics) ...[
                        Row(
                          children: [
                            _buildCardArtwork(54, 13, cardTheme.accent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: cardTheme.accent.withValues(alpha: 0.42),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (
                                var i = 0;
                                i < selectedLyrics.length;
                                i++
                              ) ...[
                                Text(
                                  selectedLyrics[i],
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    height: 1.38,
                                  ),
                                ),
                                if (i != selectedLyrics.length - 1)
                                  const SizedBox(height: 6),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ] else ...[
                        _buildCardArtwork(168, 20, cardTheme.accent),
                        const SizedBox(height: 16),
                        Text(
                          track.title,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.74),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      HiResGlassBadge(track: track, showFullSpec: true),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.graphic_eq_rounded,
                            size: 14,
                            color: cardTheme.accent,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              l10n.shareCardWatermark,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 5 Background Theme Swatches
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    l10n.shareCardThemeLabel,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  for (var i = 0; i < _kCardThemes.length; i++) ...[
                    GestureDetector(
                      onTap: () => setState(() => _themeIndex = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              _kCardThemes[i].top,
                              _kCardThemes[i].accent,
                            ],
                          ),
                          border: Border.all(
                            color: _themeIndex == i
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.25),
                            width: _themeIndex == i ? 2.2 : 1.0,
                          ),
                        ),
                      ),
                    ),
                    if (i != _kCardThemes.length - 1) const SizedBox(width: 8),
                  ],
                ],
              ),

              const SizedBox(height: 16),

              // Primary Action: Share Crisp 3x PNG Image via OS Share Sheet
              SizedBox(
                width: double.infinity,
                height: 45,
                child: FilledButton.icon(
                  onPressed: _isExporting ? null : _shareAsPng,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _isExporting
                      ? SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: palette.onPrimary,
                          ),
                        )
                      : const Icon(Icons.ios_share_rounded, size: 18),
                  label: Text(
                    _isExporting
                        ? l10n.shareCardGeneratingLabel
                        : l10n.shareCardImageButton,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Secondary Action: Copy Text
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final shareText = _buildShareText();
                    await Clipboard.setData(ClipboardData(text: shareText));
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                    if (widget.parentContext.mounted) {
                      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
                        SnackBar(content: Text(l10n.shareTrackCopiedSnack)),
                      );
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.textPrimary,
                    side: BorderSide(color: palette.borderSubtle),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(
                    l10n.copyCardText,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillVolumeSlider extends StatelessWidget {
  const _PillVolumeSlider({
    required this.volume,
    required this.onChanged,
  });

  final double volume;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Icon(
            volume <= 0.01
                ? Icons.volume_off_rounded
                : Icons.volume_down_rounded,
            size: 20,
            color: palette.textSecondary,
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 12,
                activeTrackColor: palette.primary,
                inactiveTrackColor: palette.textMuted.withValues(alpha: 0.25),
                thumbColor: palette.isLight ? palette.primary : Colors.white,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: Slider(
                value: volume.clamp(0.0, 1.0),
                onChanged: onChanged,
              ),
            ),
          ),
          Icon(
            Icons.volume_up_rounded,
            size: 20,
            color: palette.primary,
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: palette.primary, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11.2,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.accent,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Color? accent;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: accent ?? palette.textPrimary, size: 21),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            trailing ??
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.textMuted,
                ),
          ],
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Divider(
      height: 1,
      indent: 48,
      endIndent: 14,
      color: palette.borderSubtle.withValues(alpha: 0.45),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
