import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/online_catalog_models.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/track_tile.dart';

/// Full YouTube Music-style Online Album, Single & EP, or Playlist Detail Screen
/// opened when tapping any online album/release/playlist card on Artist Profile
/// or Home Discovery shelves.
class OnlineCollectionScreen extends StatefulWidget {
  const OnlineCollectionScreen({
    super.key,
    required this.controller,
    required this.browseId,
    this.playlistId,
    required this.initialTitle,
    this.initialArtist,
    this.initialArtworkUrl,
    this.kind = OnlineCatalogItemKind.album,
    this.initialYear,
    this.initialExplicit = false,
  });

  final NeodymController controller;
  final String browseId;
  final String? playlistId;
  final String initialTitle;
  final String? initialArtist;
  final String? initialArtworkUrl;
  final OnlineCatalogItemKind kind;
  final String? initialYear;
  final bool initialExplicit;

  static Future<void> open(
    BuildContext context, {
    required NeodymController controller,
    required OnlineCatalogItem item,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnlineCollectionScreen(
          controller: controller,
          browseId: item.id,
          playlistId: item.playlistId,
          initialTitle: item.title,
          initialArtist: item.artistName,
          initialArtworkUrl: item.artworkUrl,
          kind: item.kind,
          initialYear: item.year,
          initialExplicit: item.isExplicit,
        ),
      ),
    );
  }

  @override
  State<OnlineCollectionScreen> createState() => _OnlineCollectionScreenState();
}

class _OnlineCollectionScreenState extends State<OnlineCollectionScreen> {
  final ScrollController _scrollController = ScrollController();
  OnlineCollectionDetail? _detail;
  bool _loading = true;
  bool _savedToLibrary = false;
  double _titleOpacity = 0.0;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadCollection();
    _extractAmbientColor(widget.initialArtworkUrl);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final next = ((_scrollController.offset - 180) / 80).clamp(0.0, 1.0);
    if ((next - _titleOpacity).abs() > 0.04) {
      setState(() => _titleOpacity = next);
    }
  }

  Future<void> _extractAmbientColor(String? url) async {
    if (url == null || url.isEmpty) return;
    final extracted = await NeodymThemeController.extractColorsFromImageUrl(
      url,
      httpClient: widget.controller.onlineMusicService.httpClient,
    );
    if (mounted && extracted != null) {
      setState(() => _ambientColor = extracted.$1);
    }
  }

  Future<void> _loadCollection({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = true);
    try {
      final detail = await widget.controller.onlineMusicService
          .fetchOnlineCollection(
            browseId: widget.browseId,
            playlistId: widget.playlistId,
            fallbackTitle: widget.initialTitle,
            fallbackArtist: widget.initialArtist,
            fallbackArtworkUrl: widget.initialArtworkUrl,
            kind: widget.kind,
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
      if (_ambientColor == null && detail.artworkUrl != null) {
        _extractAmbientColor(detail.artworkUrl);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _detail = OnlineCollectionDetail(
          browseId: widget.browseId,
          playlistId: widget.playlistId,
          kind: widget.kind,
          title: widget.initialTitle,
          artistName: widget.initialArtist ?? 'YouTube Music',
          artworkUrl: widget.initialArtworkUrl,
          year: widget.initialYear,
          isExplicit: widget.initialExplicit,
        );
        _loading = false;
      });
    }
  }

  Future<void> _playTracks(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = context.l10n;
    final ok = await widget.controller.playTracks(
      tracks,
      initialIndex: initialIndex,
      shuffle: shuffle,
      sourceName: _detail?.title ?? widget.initialTitle,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    }
  }

  Future<void> _saveAsPlaylist() async {
    final detail = _detail;
    if (detail == null || detail.tracks.isEmpty || _savedToLibrary) return;
    final isId = Localizations.localeOf(context).languageCode == 'id';
    await widget.controller.createPlaylist(
      detail.title,
      initial: detail.tracks,
    );
    if (!mounted) return;
    setState(() => _savedToLibrary = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isId
              ? '"${detail.title}" disimpan ke Pustaka (${detail.tracks.length} lagu)'
              : 'Saved "${detail.title}" to Library (${detail.tracks.length} songs)',
        ),
      ),
    );
  }

  Future<void> _copyLink() async {
    final l10n = context.l10n;
    final url =
        _detail?.shareUrl ??
        'https://music.youtube.com/browse/${widget.browseId}';
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${l10n.linkCopiedSnack} ($url)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final isAmoled = palette.uiStyle == NeodymUiStyle.amoledPureBlack;
    final accent = _ambientColor ?? palette.primary;
    final detail = _detail;
    final title = detail?.title ?? widget.initialTitle;
    final artistName = detail?.artistName ?? widget.initialArtist ?? '';
    final artworkUrl = detail?.artworkUrl ?? widget.initialArtworkUrl;
    final tracks = detail?.tracks ?? const <NeodymTrack>[];
    final isExplicit = detail?.isExplicit ?? widget.initialExplicit;
    final year = detail?.year ?? widget.initialYear;
    final totalDuration = tracks.fold(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );

    final eyebrow = switch (detail?.kind ?? widget.kind) {
      OnlineCatalogItemKind.single => isId ? 'SINGLE & EP' : 'SINGLE & EP',
      OnlineCatalogItemKind.playlist => 'PLAYLIST',
      _ => 'ALBUM',
    };

    final screenWidth = MediaQuery.sizeOf(context).width;
    final coverSize = math.min(screenWidth - 64.0, 240.0).clamp(160.0, 240.0);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 360,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        accent.withValues(
                          alpha: isAmoled ? 0.16 : (palette.isLight ? 0.24 : 0.42),
                        ),
                        accent.withValues(
                          alpha: isAmoled ? 0.05 : (palette.isLight ? 0.08 : 0.14),
                        ),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: _titleOpacity > 0.4
                      ? palette.surface.withValues(alpha: 0.94)
                      : Colors.transparent,
                  scrolledUnderElevation: 0,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  leading: IconButton(
                    tooltip: l10n.backTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: palette.textPrimary,
                    ),
                  ),
                  title: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: _titleOpacity,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: l10n.actionCopyLink,
                      onPressed: _copyLink,
                      icon: Icon(
                        Icons.link_rounded,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: NeodymArtwork(
                              id: title.hashCode.abs(),
                              artworkUrl: artworkUrl,
                              size: coverSize,
                              borderRadius: 20,
                              icon: Icons.album_rounded,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          eyebrow,
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4,
                                  height: 1.15,
                                ),
                              ),
                            ),
                            if (isExplicit) ...[
                              const SizedBox(width: 8),
                              const ExplicitBadge(size: 16),
                            ],
                          ],
                        ),
                        if (artistName.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => ArtistDetailScreen.open(
                              context,
                              controller: widget.controller,
                              artistName: artistName,
                              browseId: detail?.artistBrowseId,
                              initialAvatarUrl: artworkUrl,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    artistName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.primary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: palette.primary,
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (year != null && year.isNotEmpty) year,
                            if (tracks.isNotEmpty)
                              l10n.songCountLabel(tracks.length),
                            if (totalDuration.inSeconds > 0)
                              formatDuration(totalDuration),
                          ].join(' • '),
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.6,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            FilledButton.icon(
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () => _playTracks(tracks),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.primary,
                                foregroundColor: palette.onPrimary,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 11,
                                ),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 20),
                              label: Text(
                                l10n.playAll,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.4,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () => _playTracks(tracks, shuffle: true),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.textPrimary,
                                side: BorderSide(color: palette.borderSubtle),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 11,
                                ),
                              ),
                              icon: const Icon(Icons.shuffle_rounded, size: 18),
                              label: Text(
                                l10n.shuffle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.4,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: tracks.isEmpty || _savedToLibrary
                                  ? null
                                  : _saveAsPlaylist,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _savedToLibrary
                                    ? palette.primary
                                    : palette.textPrimary,
                                side: BorderSide(
                                  color: _savedToLibrary
                                      ? palette.primary.withValues(alpha: 0.6)
                                      : palette.borderSubtle,
                                ),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 11,
                                ),
                              ),
                              icon: Icon(
                                _savedToLibrary
                                    ? Icons.library_add_check_rounded
                                    : Icons.library_add_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _savedToLibrary
                                    ? (isId ? 'Tersimpan' : 'Saved')
                                    : (isId ? 'Simpan' : 'Save'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (_loading)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    sliver: SliverList.builder(
                      itemCount: 6,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: palette.surface.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 13,
                                    width: 170,
                                    decoration: BoxDecoration(
                                      color: palette.surface.withValues(
                                        alpha: 0.72,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    height: 10,
                                    width: 110,
                                    decoration: BoxDecoration(
                                      color: palette.surface.withValues(
                                        alpha: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (tracks.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.noSongsFoundTitle,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () =>
                                  _loadCollection(forceRefresh: true),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.primary,
                                foregroundColor: palette.onPrimary,
                                shape: const StadiumBorder(),
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(l10n.lyricsRetryButton),
                            ),
                          ],
                        ),
                      ),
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
                        controller: widget.controller,
                        onTap: () => _playTracks(tracks, initialIndex: index),
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 148)),
              ],
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: FloatingMiniPlayer(controller: widget.controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full list/grid screen opened when tapping the `→` arrow next to
/// `Top songs`, `Albums`, `Singles & EPs`, `Videos`, `Live performances`, or
/// `Playlists by <Artist>` on [ArtistDetailScreen].
class ArtistSectionMoreScreen extends StatefulWidget {
  const ArtistSectionMoreScreen.songs({
    super.key,
    required this.controller,
    required this.title,
    required this.artistName,
    this.browseId,
    this.params,
    this.initialSongs = const [],
  }) : sectionKind = null,
       initialItems = const [];

  const ArtistSectionMoreScreen.catalog({
    super.key,
    required this.controller,
    required this.title,
    required this.artistName,
    required OnlineArtistSectionKind this.sectionKind,
    this.browseId,
    this.params,
    this.initialItems = const [],
  }) : initialSongs = const [];

  final NeodymController controller;
  final String title;
  final String artistName;
  final String? browseId;
  final String? params;
  final OnlineArtistSectionKind? sectionKind;
  final List<NeodymTrack> initialSongs;
  final List<OnlineCatalogItem> initialItems;

  @override
  State<ArtistSectionMoreScreen> createState() =>
      _ArtistSectionMoreScreenState();
}

class _ArtistSectionMoreScreenState extends State<ArtistSectionMoreScreen> {
  late List<NeodymTrack> _songs;
  late List<OnlineCatalogItem> _items;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _songs = List<NeodymTrack>.from(widget.initialSongs);
    _items = List<OnlineCatalogItem>.from(widget.initialItems);
    _fetchMore();
  }

  Future<void> _fetchMore() async {
    if (widget.sectionKind == null) {
      if (widget.browseId == null && _songs.length >= 15) return;
      setState(() => _loading = true);
      final fetched = await widget.controller.onlineMusicService
          .fetchArtistAllSongs(
            browseId: widget.browseId,
            params: widget.params,
            artistName: widget.artistName,
          )
          .catchError((_) => const <NeodymTrack>[]);
      if (!mounted) return;
      setState(() {
        if (fetched.isNotEmpty) _songs = fetched;
        _loading = false;
      });
    } else if (widget.browseId != null && widget.browseId!.isNotEmpty) {
      setState(() => _loading = true);
      final fetched = await widget.controller.onlineMusicService
          .fetchArtistSectionItems(
            browseId: widget.browseId!,
            params: widget.params,
            artistName: widget.artistName,
            kind: widget.sectionKind!,
          )
          .catchError((_) => const <OnlineCatalogItem>[]);
      if (!mounted) return;
      setState(() {
        if (fetched.isNotEmpty) _items = fetched;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isSongs = widget.sectionKind == null;
    final isWidescreen =
        widget.sectionKind == OnlineArtistSectionKind.videos ||
        widget.sectionKind == OnlineArtistSectionKind.livePerformances;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: palette.surface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.backTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              widget.artistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 11.8,
              ),
            ),
          ],
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Stack(
          children: [
            if (_loading &&
                ((isSongs && _songs.isEmpty) || (!isSongs && _items.isEmpty)))
              Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: palette.primary,
                ),
              )
            else if (isSongs)
              ListView.builder(
                padding: const EdgeInsets.only(top: 6, bottom: 148),
                itemExtent: 72.0,
                itemCount: _songs.length,
                itemBuilder: (context, index) {
                  final track = _songs[index];
                  return TrackTile(
                    track: track,
                    controller: widget.controller,
                    onTap: () => widget.controller.playTracks(
                      _songs,
                      initialIndex: index,
                      sourceName: '${widget.artistName} • ${widget.title}',
                    ),
                  );
                },
              )
            else
              GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 148),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isWidescreen ? 1 : 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                  childAspectRatio: isWidescreen ? 1.55 : 0.74,
                ),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return GestureDetector(
                    onTap: () {
                      if (item.isArtist) {
                        ArtistDetailScreen.open(
                          context,
                          controller: widget.controller,
                          artistName: item.title,
                          browseId: item.id,
                          initialAvatarUrl: item.artworkUrl,
                        );
                      } else if (item.isCollection) {
                        OnlineCollectionScreen.open(
                          context,
                          controller: widget.controller,
                          item: item,
                        );
                      } else {
                        widget.controller.playOnlineCatalogItem(item);
                      }
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (item.artworkUrl != null &&
                                        item.artworkUrl!.startsWith('http'))
                                      Image.network(
                                        item.artworkUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          color: palette.surface,
                                          child: Icon(
                                            isWidescreen
                                                ? Icons.play_circle_outline_rounded
                                                : Icons.album_rounded,
                                            color: palette.textMuted,
                                            size: 36,
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        color: palette.surface,
                                        child: Icon(
                                          isWidescreen
                                              ? Icons.play_circle_outline_rounded
                                              : Icons.album_rounded,
                                          color: palette.textMuted,
                                          size: 36,
                                        ),
                                      ),
                                    Positioned(
                                      right: 8,
                                      bottom: 8,
                                      child: GestureDetector(
                                        onTap: () => widget.controller
                                            .playOnlineCatalogItem(item),
                                        child: Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: palette.primary.withValues(
                                              alpha: 0.92,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.play_arrow_rounded,
                                            color: palette.onPrimary,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (item.isExplicit) ...[
                              const ExplicitBadge(size: 13),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Text(
                                item.subtitle.isNotEmpty
                                    ? item.subtitle
                                    : (item.year ?? widget.artistName),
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
                  );
                },
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: FloatingMiniPlayer(controller: widget.controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
