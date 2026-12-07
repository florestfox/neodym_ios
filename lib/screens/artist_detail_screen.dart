import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/online_catalog_models.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/online_collection_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/song_options_sheet.dart';

/// Full YouTube Music-style Artist Profile Screen:
/// - Skeleton loading placeholder while fetching official YT Music channel data
/// - Pinned [SliverAppBar] with scroll-revealed title & Copy Channel Link icon
/// - Dynamic ambient color backdrop extracted from the artist's HD portrait
/// - Hero header: square rounded HD portrait, `ARTIS` / `ARTIST` label, bold
///   name, `Subscribe` / `Subscribed` pill, `((•)) Radio` pill, & `Shuffle` button
/// - Expandable `Tentang` / `About` section (subscribers, monthly audience,
///   `Tampilkan lebih banyak` / `Tampilkan lebih sedikit` bio + Wikipedia credit)
/// - `Top songs` (top 5 + `→` all songs)
/// - 7 horizontal carousels: `Albums`, `Singles & EPs`, `Videos` (16:9),
///   `Live performances` (16:9), `Featured on`, `Playlists by <Artist>`, and
///   `Fans might also like` (tappable similar artists)
/// - Docked [FloatingMiniPlayer]
class ArtistDetailScreen extends StatefulWidget {
  const ArtistDetailScreen({
    super.key,
    required this.controller,
    required this.artistName,
    this.browseId,
    this.initialAvatarUrl,
  });

  final NeodymController controller;
  final String artistName;
  final String? browseId;
  final String? initialAvatarUrl;

  /// Extracts the primary artist name from composite credits (e.g.
  /// `"Lady Gaga dan Bruno Mars"` -> `"Lady Gaga"`).
  static String primaryArtistName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    if (cleaned.isEmpty) return 'YouTube Music';
    final parts = cleaned.split(
      RegExp(r'\s*(?:,|&|feat\.?|ft\.?|dan|and|x)\s*', caseSensitive: false),
    );
    final first = parts.first.trim();
    return first.length >= 2 ? first : cleaned;
  }

  /// Opens [ArtistDetailScreen] directly for [artistName] (and optional [browseId]).
  static Future<void> open(
    BuildContext context, {
    required NeodymController controller,
    required String artistName,
    String? browseId,
    String? initialAvatarUrl,
  }) {
    final targetName =
        (browseId != null && browseId.startsWith('UC'))
        ? artistName.trim()
        : primaryArtistName(artistName);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArtistDetailScreen(
          controller: controller,
          artistName: targetName,
          browseId: browseId,
          initialAvatarUrl: initialAvatarUrl,
        ),
      ),
    );
  }

  @override
  State<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends State<ArtistDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  OnlineArtistProfile? _profile;
  bool _loading = true;
  bool _aboutExpanded = false;
  bool _startingRadio = false;
  double _appBarTitleOpacity = 0.0;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadArtist();
    _extractAmbientColor(widget.initialAvatarUrl);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final next = ((_scrollController.offset - 220) / 80).clamp(0.0, 1.0);
    if ((next - _appBarTitleOpacity).abs() > 0.04) {
      setState(() => _appBarTitleOpacity = next);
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

  Future<void> _loadArtist({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = true);
    try {
      final profile = await widget.controller.onlineMusicService
          .fetchArtistProfile(
            browseId: widget.browseId,
            artistName: widget.artistName,
            fallbackAvatarUrl: widget.initialAvatarUrl,
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
      if (profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty) {
        _extractAmbientColor(profile.avatarUrl);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _profile = OnlineArtistProfile(
          browseId:
              widget.browseId ??
              SubscribedArtistRecord.fallbackIdForName(widget.artistName),
          name: widget.artistName,
          avatarUrl: widget.initialAvatarUrl,
        );
        _loading = false;
      });
    }
  }

  Future<void> _copyArtistLink() async {
    final l10n = context.l10n;
    final url =
        _profile?.shareUrl ??
        (widget.browseId != null && widget.browseId!.startsWith('UC')
            ? 'https://music.youtube.com/channel/${widget.browseId}'
            : 'https://music.youtube.com/search?q=${Uri.encodeQueryComponent(widget.artistName)}');
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text('${l10n.linkCopiedSnack} ($url)'),
      ),
    );
  }

  Future<void> _handleSubscribeToggle() async {
    final profile = _profile;
    final name = profile?.name ?? widget.artistName;
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final nowSub = await widget.controller.toggleSubscribeArtist(
      browseId: profile?.browseId ?? widget.browseId,
      name: name,
      avatarUrl: profile?.avatarUrl ?? widget.initialAvatarUrl,
      subscriberCountText: profile?.subscriberCountText,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          nowSub
              ? (isId ? 'Subscribe ke $name' : 'Subscribed to $name')
              : (isId ? 'Berhenti subscribe $name' : 'Unsubscribed from $name'),
        ),
      ),
    );
  }

  Future<void> _handleStartRadio() async {
    if (_startingRadio) return;
    final l10n = context.l10n;
    final profile = _profile;
    final name = profile?.name ?? widget.artistName;
    setState(() => _startingRadio = true);
    final count = await widget.controller.startArtistRadio(
      artistName: name,
      radioPlaylistId: profile?.radioPlaylistId,
      fallbackTracks: profile?.topSongs ?? const [],
    );
    if (!mounted) return;
    setState(() => _startingRadio = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? l10n.radioStartedBasedOnSnack(name, count)
              : l10n.radioUnavailableSnack,
        ),
      ),
    );
  }

  Future<void> _handleShuffleArtist() async {
    final profile = _profile;
    final songs = profile?.topSongs ?? const <NeodymTrack>[];
    if (songs.isEmpty) return;
    final l10n = context.l10n;
    final ok = await widget.controller.playTracks(
      songs,
      initialIndex: 0,
      shuffle: true,
      sourceName: profile?.name ?? widget.artistName,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    }
  }

  Future<void> _playSongFromTop(int index) async {
    final songs = _profile?.topSongs ?? const <NeodymTrack>[];
    if (songs.isEmpty) return;
    final l10n = context.l10n;
    final ok = await widget.controller.playTracks(
      songs,
      initialIndex: index,
      sourceName: _profile?.name ?? widget.artistName,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    }
  }

  Future<void> _quickPlayCatalogItem(OnlineCatalogItem item) async {
    final l10n = context.l10n;
    final ok = await widget.controller.playOnlineCatalogItem(item);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final isAmoled = palette.uiStyle == NeodymUiStyle.amoledPureBlack;
    final accent = _ambientColor ?? palette.primary;
    final profile = _profile;
    final displayName = profile?.name ?? widget.artistName;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final heroArtSize = math.min(screenWidth - 40.0, 310.0).clamp(180.0, 310.0);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Stack(
          children: [
            // Dynamic ambient hero gradient extracted from artist portrait
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 430,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 420),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        accent.withValues(
                          alpha: isAmoled ? 0.16 : (palette.isLight ? 0.24 : 0.44),
                        ),
                        accent.withValues(
                          alpha: isAmoled ? 0.05 : (palette.isLight ? 0.09 : 0.16),
                        ),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.56, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([
                widget.controller,
                widget.controller.playerPrefs,
              ]),
              builder: (context, _) {
                final isSubscribed = widget.controller.isArtistSubscribed(
                  browseId: profile?.browseId ?? widget.browseId,
                  name: displayName,
                );

                return CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverAppBar(
                      pinned: true,
                      backgroundColor: _appBarTitleOpacity > 0.35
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
                        opacity: _appBarTitleOpacity,
                        child: Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      actions: [
                        IconButton(
                          tooltip: l10n.actionCopyLink,
                          onPressed: _copyArtistLink,
                          icon: Icon(
                            Icons.link_rounded,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    if (_loading)
                      SliverToBoxAdapter(
                        child: _ArtistSkeletonBody(
                          heroArtSize: heroArtSize,
                          palette: palette,
                        ),
                      )
                    else ...[
                      // 1. Hero Artist Portrait, Eyebrow, Bold Title, & Action Pills
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.36,
                                        ),
                                        blurRadius: 28,
                                        offset: const Offset(0, 12),
                                      ),
                                    ],
                                  ),
                                  child: NeodymArtwork(
                                    id: displayName.hashCode.abs(),
                                    artworkUrl:
                                        profile?.avatarUrl ??
                                        widget.initialAvatarUrl,
                                    size: heroArtSize,
                                    borderRadius: 20,
                                    icon: Icons.person_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                isId ? 'ARTIS' : 'ARTIST',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.5,
                                  height: 1.12,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _handleSubscribeToggle,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isSubscribed
                                          ? palette.surface.withValues(
                                              alpha: 0.92,
                                            )
                                          : palette.primary,
                                      foregroundColor: isSubscribed
                                          ? palette.textPrimary
                                          : palette.onPrimary,
                                      side: isSubscribed
                                          ? BorderSide(
                                              color: palette.primary.withValues(
                                                alpha: 0.6,
                                              ),
                                            )
                                          : BorderSide.none,
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 11,
                                      ),
                                    ),
                                    icon: Icon(
                                      isSubscribed
                                          ? Icons.check_rounded
                                          : Icons.person_add_alt_1_rounded,
                                      size: 17,
                                    ),
                                    label: Text(
                                      isSubscribed
                                          ? (isId ? 'Disubscribe' : 'Subscribed')
                                          : 'Subscribe',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _startingRadio
                                        ? null
                                        : _handleStartRadio,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: palette.textPrimary,
                                      side: BorderSide(
                                        color: palette.borderSubtle,
                                      ),
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 11,
                                      ),
                                    ),
                                    icon: _startingRadio
                                        ? SizedBox(
                                            width: 15,
                                            height: 15,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: palette.primary,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.sensors_rounded,
                                            size: 18,
                                          ),
                                    label: const Text(
                                      'Radio',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Tooltip(
                                    message: l10n.shuffle,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(22),
                                      onTap: _handleShuffleArtist,
                                      child: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: palette.borderSubtle,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.shuffle_rounded,
                                          color: palette.textPrimary,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 2. Tentang / About Section (Subscribers, Monthly Audience, Expandable Bio)
                      if (profile != null &&
                          profile.hasAboutContent &&
                          widget.controller.playerPrefs.showArtistDescription)
                        SliverToBoxAdapter(
                          child: _buildAboutSection(profile, palette, isId),
                        ),

                      // 3. Top Songs Section (Top 5 + → See All)
                      if (profile != null && profile.topSongs.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _buildTopSongsSection(profile, palette),
                        ),

                      // 4. All Discography & Related Carousels (Albums, Singles & EPs,
                      //    Videos 16:9, Live performances 16:9, Featured on,
                      //    Playlists by <Artist>, Fans might also like)
                      if (profile != null)
                        for (final section in profile.sections)
                          SliverToBoxAdapter(
                            child: _buildCarouselSection(
                              section,
                              profile.name,
                              palette,
                            ),
                          ),

                      const SliverToBoxAdapter(child: SizedBox(height: 156)),
                    ],
                  ],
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

  Widget _buildAboutSection(
    OnlineArtistProfile profile,
    NeodymPalette palette,
    bool isId,
  ) {
    final desc = profile.description?.trim() ?? '';
    final attribution = profile.descriptionAttribution?.trim() ?? '';
    final canExpand = desc.length > 140 || attribution.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isId ? 'Tentang' : 'About',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (profile.subscriberCountText != null &&
              profile.subscriberCountText!.isNotEmpty)
            Text(
              profile.subscriberCountText!,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13.2,
                fontWeight: FontWeight.w600,
              ),
            ),
          if (profile.monthlyAudienceText != null &&
              profile.monthlyAudienceText!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              profile.monthlyAudienceText!,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13.2,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 10),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    desc,
                    maxLines: _aboutExpanded ? null : 3,
                    overflow: _aboutExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13.2,
                      height: 1.48,
                    ),
                  ),
                  if (_aboutExpanded && attribution.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      attribution,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11.8,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (canExpand)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: GestureDetector(
                  onTap: () =>
                      setState(() => _aboutExpanded = !_aboutExpanded),
                  child: Text(
                    _aboutExpanded
                        ? (isId ? 'Tampilkan lebih sedikit' : 'Show less')
                        : (isId ? 'Tampilkan lebih banyak' : 'Show more'),
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 13.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopSongsSection(
    OnlineArtistProfile profile,
    NeodymPalette palette,
  ) {
    final visible = profile.topSongs.take(5).toList(growable: false);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 10, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Top songs',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 19.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Top songs',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ArtistSectionMoreScreen.songs(
                          controller: widget.controller,
                          title: 'Top songs',
                          artistName: profile.name,
                          browseId: profile.songsBrowseId,
                          params: profile.songsParams,
                          initialSongs: profile.topSongs,
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.arrow_forward_rounded,
                    color: palette.primary,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < visible.length; i++)
            _ArtistTopSongRow(
              track: visible[i],
              controller: widget.controller,
              onTap: () => _playSongFromTop(i),
            ),
        ],
      ),
    );
  }

  Widget _buildCarouselSection(
    OnlineArtistSection section,
    String artistName,
    NeodymPalette palette,
  ) {
    final isWidescreen = section.isWidescreen;
    final isSimilarArtists =
        section.kind == OnlineArtistSectionKind.similarArtists;
    final listHeight = isWidescreen ? 168.0 : (isSimilarArtists ? 178.0 : 210.0);

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    section.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (section.hasMore && !isSimilarArtists)
                  IconButton(
                    tooltip: section.title,
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ArtistSectionMoreScreen.catalog(
                            controller: widget.controller,
                            title: section.title,
                            artistName: artistName,
                            sectionKind: section.kind,
                            browseId: section.moreBrowseId,
                            params: section.moreParams,
                            initialItems: section.items,
                          ),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.arrow_forward_rounded,
                      color: palette.primary,
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: listHeight,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              scrollDirection: Axis.horizontal,
              itemCount: section.items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = section.items[index];
                if (isSimilarArtists || item.isArtist) {
                  return _SimilarArtistCard(
                    item: item,
                    onTap: () => ArtistDetailScreen.open(
                      context,
                      controller: widget.controller,
                      artistName: item.title,
                      browseId: item.id,
                      initialAvatarUrl: item.artworkUrl,
                    ),
                  );
                }
                if (isWidescreen) {
                  return _WidescreenVideoCard(
                    item: item,
                    onTap: () => _quickPlayCatalogItem(item),
                  );
                }
                return _CatalogSquareCard(
                  item: item,
                  onTapCard: () {
                    if (item.isCollection) {
                      OnlineCollectionScreen.open(
                        context,
                        controller: widget.controller,
                        item: item,
                      );
                    } else {
                      _quickPlayCatalogItem(item);
                    }
                  },
                  onTapPlay: () => _quickPlayCatalogItem(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtistSkeletonBody extends StatelessWidget {
  const _ArtistSkeletonBody({
    required this.heroArtSize,
    required this.palette,
  });

  final double heroArtSize;
  final NeodymPalette palette;

  @override
  Widget build(BuildContext context) {
    final shimmer = palette.surface.withValues(alpha: 0.72);
    final soft = palette.surface.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 140),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: heroArtSize,
              height: heroArtSize,
              decoration: BoxDecoration(
                color: shimmer,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: 56,
            height: 11,
            decoration: BoxDecoration(
              color: soft,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: 190,
            height: 26,
            decoration: BoxDecoration(
              color: shimmer,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 112,
                height: 40,
                decoration: BoxDecoration(
                  color: shimmer,
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 96,
                height: 40,
                decoration: BoxDecoration(
                  color: soft,
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: soft,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          for (var i = 0; i < 4; i++) ...[
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: shimmer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 170,
                        height: 13,
                        decoration: BoxDecoration(
                          color: shimmer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: 110,
                        height: 10,
                        decoration: BoxDecoration(
                          color: soft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _ArtistTopSongRow extends StatelessWidget {
  const _ArtistTopSongRow({
    required this.track,
    required this.controller,
    required this.onTap,
  });

  final NeodymTrack track;
  final NeodymController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final durationLabel = track.duration.inSeconds > 0
        ? ' • ${formatDuration(track.duration)}'
        : '';

    return StreamBuilder<NeodymTrack?>(
      stream: controller.audioHandler.currentTrackStream,
      initialData: controller.audioHandler.currentTrack,
      builder: (context, snap) {
        final isActive = snap.data?.id == track.id;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
              child: Row(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      NeodymArtwork(
                        id: track.id,
                        artworkUrl: track.artworkUrl,
                        localArtworkPath: track.localArtworkPath,
                        size: 48,
                        borderRadius: 10,
                      ),
                      if (isActive)
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: Colors.black.withValues(alpha: 0.55),
                          ),
                          child: Icon(
                            Icons.graphic_eq_rounded,
                            color: palette.primary,
                            size: 22,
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
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (track.isExplicit) ...[
                              const ExplicitBadge(size: 13),
                              const SizedBox(width: 5),
                            ],
                            Expanded(
                              child: Text(
                                '${track.artist}$durationLabel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.songOptionsTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        SongOptionsSheet.show(context, controller, track),
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: palette.textMuted,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CatalogSquareCard extends StatelessWidget {
  const _CatalogSquareCard({
    required this.item,
    required this.onTapCard,
    required this.onTapPlay,
  });

  final OnlineCatalogItem item;
  final VoidCallback onTapCard;
  final VoidCallback onTapPlay;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final sub = item.subtitle.isNotEmpty
        ? item.subtitle
        : (item.year ?? (item.kind == OnlineCatalogItemKind.playlist ? 'Playlist' : ''));

    return GestureDetector(
      onTap: onTapCard,
      child: SizedBox(
        width: 148,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                NeodymArtwork(
                  id: item.id.hashCode.abs(),
                  artworkUrl: item.artworkUrl,
                  size: 148,
                  borderRadius: 14,
                  icon: item.kind == OnlineCatalogItemKind.playlist
                      ? Icons.queue_music_rounded
                      : Icons.album_rounded,
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: GestureDetector(
                    onTap: onTapPlay,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.primary.withValues(alpha: 0.92),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ],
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 3),
            Row(
              children: [
                if (item.isExplicit) ...[
                  const ExplicitBadge(size: 13),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    sub,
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
    );
  }
}

class _WidescreenVideoCard extends StatelessWidget {
  const _WidescreenVideoCard({
    required this.item,
    required this.onTap,
  });

  final OnlineCatalogItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 196,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 196,
                height: 110,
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
                            Icons.play_circle_outline_rounded,
                            color: palette.textMuted,
                            size: 32,
                          ),
                        ),
                      )
                    else
                      Container(
                        color: palette.surface,
                        child: Icon(
                          Icons.play_circle_outline_rounded,
                          color: palette.textMuted,
                          size: 32,
                        ),
                      ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.62),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.subtitle.isNotEmpty
                  ? item.subtitle
                  : (item.artistName ?? ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 11.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SimilarArtistCard extends StatelessWidget {
  const _SimilarArtistCard({
    required this.item,
    required this.onTap,
  });

  final OnlineCatalogItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NeodymArtwork(
              id: item.id.hashCode.abs(),
              artworkUrl: item.artworkUrl,
              size: 132,
              borderRadius: 16,
              icon: Icons.person_rounded,
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.2,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (item.subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                item.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11.2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
