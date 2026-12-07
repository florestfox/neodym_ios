import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:neodym/l10n/app_localizations.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/about_screen.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/screens/backup_restore_screen.dart';
import 'package:neodym/screens/collection_detail_screen.dart';
import 'package:neodym/screens/content_settings_screen.dart';
import 'package:neodym/screens/equalizer_screen.dart';
import 'package:neodym/screens/history_screen.dart';
import 'package:neodym/screens/import_playlist_screen.dart';
import 'package:neodym/screens/listen_together_screen.dart';
import 'package:neodym/screens/lyrics_translation_screen.dart';
import 'package:neodym/screens/neodym_ai_screen.dart';
import 'package:neodym/screens/online_collection_screen.dart';
import 'package:neodym/screens/player_audio_settings_screen.dart';
import 'package:neodym/screens/privacy_screen.dart';
import 'package:neodym/screens/storage_cache_screen.dart';
import 'package:neodym/screens/theme_appearance_screen.dart';
import 'package:neodym/services/display_mode_service.dart';
import 'package:neodym/services/dynamic_island_overlay_service.dart';
import 'package:neodym/services/library_service.dart';
import 'package:neodym/services/listen_together_service.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/storage_cache_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/services/unified_online_search_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/neodym_dynamic_island.dart';
import 'package:neodym/widgets/now_playing_sheet.dart';
import 'package:neodym/widgets/platform_logo.dart';
import 'package:neodym/widgets/song_options_sheet.dart';
import 'package:neodym/widgets/track_tile.dart';

/// Main Neodym workspace featuring:
/// - Clean spacing & 216px bottom clearance so Floating Mini-Player + Bottom Nav
///   never cover scrollable content
/// - Dynamic Home with Mood Chips (Relax, Feel Good, Energize, Commute, Focus),
///   Continue Listening (local & online), Quick Picks with Shuffle, & Smart Cards
/// - Unified Search (All / Online / Local) supporting YouTube Music (no login)
///   and public Spotify link import
/// - 4-Category Settings: Appearance & Performance, Audio & Hi-Res,
///   Storage & Cache, and About Neodym
class NeodymHomeScreen extends StatefulWidget {
  const NeodymHomeScreen({
    super.key,
    required this.controller,
    required this.displayModeService,
  });

  final NeodymController controller;
  final DisplayModeService displayModeService;

  @override
  State<NeodymHomeScreen> createState() => _NeodymHomeScreenState();
}

class _NeodymHomeScreenState extends State<NeodymHomeScreen>
    with SingleTickerProviderStateMixin {
  static const double _kScrollBottomPadding = 216.0;
  static const _formats = <String?>[null, 'FLAC', 'WAV', 'ALAC', 'MP3', 'M4A'];

  late final TabController _libraryTabController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  int _navIndex = 0;
  final Set<int> _visitedTabs = <int>{0};

  @override
  void initState() {
    super.initState();
    _libraryTabController = TabController(length: 6, vsync: this);
    DynamicIslandOverlayService.instance?.permissionPromptNotifier.addListener(
      _onOverlayPermissionPrompt,
    );
  }

  @override
  void dispose() {
    DynamicIslandOverlayService.instance?.permissionPromptNotifier
        .removeListener(_onOverlayPermissionPrompt);
    _libraryTabController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onOverlayPermissionPrompt() {
    final svc = DynamicIslandOverlayService.instance;
    if (svc == null || !svc.permissionPromptNotifier.value || !mounted) return;
    svc.dismissPrompt();
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 7),
        content: Text(l10n.overlayPermBody),
        action: SnackBarAction(
          label: l10n.overlayPermAllowButton,
          textColor: palette.primary,
          onPressed: svc.requestPermission,
        ),
      ),
    );
  }

  String _localizedMoodLabel(AppLocalizations l10n, NeodymMood mood) {
    final isId = Localizations.localeOf(context).languageCode == 'id';
    return switch (mood) {
      NeodymMood.all => l10n.moodAll,
      NeodymMood.feelGood => l10n.moodFeelGood,
      NeodymMood.relax => l10n.moodRelax,
      NeodymMood.sad => isId ? 'Sedih' : 'Sad',
      NeodymMood.romance => isId ? 'Romantis' : 'Romance',
      NeodymMood.energize => l10n.moodEnergize,
      NeodymMood.commute => l10n.moodCommute,
      NeodymMood.party => isId ? 'Pesta' : 'Party',
      NeodymMood.focus => l10n.moodFocus,
      NeodymMood.workout => isId ? 'Olahraga' : 'Workout',
      NeodymMood.sleep => isId ? 'Tidur' : 'Sleep',
    };
  }

  String _localizedPlaylistName(AppLocalizations l10n, NeodymPlaylist playlist) {
    return switch (playlist.id) {
      'smart_liked' => l10n.likedSongs,
      'smart_recent' => l10n.continueListening,
      'smart_added' => l10n.recentlyAdded,
      'smart_most_played' => l10n.mostPlayed,
      'smart_offline' => l10n.offlineDownloadsTitle,
      _ => playlist.name,
    };
  }

  Future<void> _playWithFeedback(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
    String? sourceName,
  }) async {
    final l10n = context.l10n;
    final ok = await widget.controller.playTracks(
      tracks,
      initialIndex: initialIndex,
      shuffle: shuffle,
      sourceName: sourceName,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    } else if (widget.controller.lastPlaybackUsedPreviewFallback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(l10n.streamPreviewFallbackSnack),
        ),
      );
    }
  }

  Future<void> _playSearchTrackWithFeedback(NeodymTrack track) async {
    final l10n = context.l10n;
    final ok = await widget.controller.playSearchTrackWithAutoMix(track);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.streamFailedSnack)),
      );
    } else if (widget.controller.lastPlaybackUsedPreviewFallback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(l10n.streamPreviewFallbackSnack),
        ),
      );
    }
  }

  void _openGenreMixSheet(String title, String query) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GenreMixBottomSheet(
        title: title,
        query: query,
        controller: widget.controller,
        onPlayTrack: _playSearchTrackWithFeedback,
        onPlayAll: (tracks, {bool shuffle = false}) => _playWithFeedback(
          tracks,
          initialIndex: 0,
          shuffle: shuffle,
          sourceName: title,
        ),
      ),
    );
  }

  void _openAllMoodsGenresDirectory() {
    final isId = Localizations.localeOf(context).languageCode == 'id';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AllMoodsGenresDirectorySheet(
        isId: isId,
        onSelect: (title, query) {
          Navigator.of(context).pop();
          _openGenreMixSheet(title, query);
        },
      ),
    );
  }

  void _shuffleHomePool() {
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final seen = <int>{};
    final pool = <NeodymTrack>[];
    for (final t in [
      ...widget.controller.pinnedSpeedDialTracks,
      ...widget.controller.continueListening,
      ...widget.controller.quickPicks,
      ...widget.controller.trendingReleases,
      for (final shelf in widget.controller.homeExtraShelves) ...shelf.tracks,
    ]) {
      if (seen.add(t.id)) pool.add(t);
    }
    if (pool.isEmpty) return;
    _playWithFeedback(
      pool,
      shuffle: true,
      sourceName: isId ? 'Panggilan cepat' : 'Speed dial',
    );
  }

  Future<void> _handleSearchSubmit(String rawQuery) async {
    final l10n = context.l10n;
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return;

    final isSpotify = OnlineMusicService.isSpotifyLink(trimmed);
    final isExternalLink =
        isSpotify ||
        OnlineMusicService.isAppleMusicLink(trimmed) ||
        UnifiedOnlineSearchService.isSoundCloudLink(trimmed) ||
        UnifiedOnlineSearchService.isDeezerLink(trimmed);
    if (isExternalLink) {
      widget.controller.setSearchTabMode(SearchTabMode.online);
    }

    if (widget.controller.searchTabMode == SearchTabMode.device &&
        !isExternalLink) {
      widget.controller.setSearchQuery(trimmed);
      unawaited(widget.controller.recordSearchQueryIfAllowed(trimmed));
      return;
    }

    final count = await widget.controller.submitOnlineSearch(trimmed);
    if (!mounted) return;
    if (isSpotify) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? l10n.spotifyImportedSnack(count)
                : l10n.spotifyNotFoundSnack,
          ),
        ),
      );
    }
  }

  void _openPlaylist(String playlistId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionDetailScreen.playlist(
          controller: widget.controller,
          playlistId: playlistId,
        ),
      ),
    );
  }

  void _openThemeScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ThemeAppearanceScreen(),
      ),
    );
  }

  void _openEqualizerScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EqualizerScreen(controller: widget.controller),
      ),
    );
  }

  void _openStorageScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StorageCacheScreen(controller: widget.controller),
      ),
    );
  }

  void _openAboutScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AboutNeodymScreen(),
      ),
    );
  }

  void _openListenTogetherScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListenTogetherScreen(controller: widget.controller),
      ),
    );
  }

  void _openPlayerAudioScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PlayerAudioSettingsScreen(controller: widget.controller),
      ),
    );
  }

  void _openContentScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContentSettingsScreen(controller: widget.controller),
      ),
    );
  }

  void _openBackupRestoreScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BackupRestoreScreen(controller: widget.controller),
      ),
    );
  }

  void _openImportPlaylistScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImportPlaylistScreen(controller: widget.controller),
      ),
    );
  }

  void _openHistoryScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(controller: widget.controller),
      ),
    );
  }

  void _openStatsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListeningStatsScreen(controller: widget.controller),
      ),
    );
  }

  void _openPrivacyScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrivacyScreen(controller: widget.controller),
      ),
    );
  }

  void _openLyricsTranslationScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LyricsTranslationScreen(controller: widget.controller),
      ),
    );
  }

  void _openAndroidAutoScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            AndroidAutoSettingsScreen(controller: widget.controller),
      ),
    );
  }

  Future<void> _openSupportedLinks() async {
    final launched = await widget.controller.playerPrefs
        .openSupportedLinksSystemSettings();
    if (!launched && mounted) {
      await showSupportedLinksSheet(context);
    }
  }

  void _openArtist(
    String artistName, {
    String? browseId,
    String? avatarUrl,
  }) {
    ArtistDetailScreen.open(
      context,
      controller: widget.controller,
      artistName: artistName,
      browseId: browseId,
      initialAvatarUrl: avatarUrl,
    );
  }

  void _openNeodymAiScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NeodymAiScreen(controller: widget.controller),
      ),
    );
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
    final palette = NeodymThemeScope.paletteOf(context);
    _visitedTabs.add(_navIndex);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Stack(
          children: [
            // Full-width YouTube Music-style ambient top color wash (matches active thumbnail)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 320,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        palette.primary.withValues(
                          alpha: palette.uiStyle == NeodymUiStyle.amoledPureBlack
                              ? 0.10
                              : (palette.isLight ? 0.20 : 0.30),
                        ),
                        palette.secondary.withValues(
                          alpha: palette.uiStyle == NeodymUiStyle.amoledPureBlack
                              ? 0.04
                              : (palette.isLight ? 0.08 : 0.12),
                        ),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.48, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  return Column(
                    children: [
                      _DynamicIslandTopClearance(controller: widget.controller),
                      _buildHeader(context),
                      RepaintBoundary(
                        child: ValueListenableBuilder<bool>(
                          valueListenable:
                              widget.controller.isResolvingStreamNotifier,
                          builder: (context, resolving, _) {
                            if (!resolving) return const SizedBox.shrink();
                            return LinearProgressIndicator(
                              minHeight: 2,
                              color: palette.primary,
                              backgroundColor: Colors.transparent,
                            );
                          },
                        ),
                      ),
                      Expanded(
                        child: IndexedStack(
                          index: _navIndex,
                          children: [
                            _LazyKeepAliveTab(
                              visited: _visitedTabs.contains(0),
                              active: _navIndex == 0,
                              builder: (_) => _buildHomeTab(),
                            ),
                            _LazyKeepAliveTab(
                              visited: _visitedTabs.contains(1),
                              active: _navIndex == 1,
                              builder: (_) => _buildSearchTab(),
                            ),
                            _LazyKeepAliveTab(
                              visited: _visitedTabs.contains(2),
                              active: _navIndex == 2,
                              builder: (_) => _buildLibraryTab(),
                            ),
                            _LazyKeepAliveTab(
                              visited: _visitedTabs.contains(3),
                              active: _navIndex == 3,
                              builder: (_) => _buildSettingsTab(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Interactive Top Dynamic Island Player Capsule (On/Off via Settings)
            NeodymDynamicIsland(
              controller: widget.controller,
              onNavigateToArtist: () {
                final active = widget.controller.audioHandler.currentTrack;
                if (active != null) {
                  _openArtist(active.artist, avatarUrl: active.artworkUrl);
                } else {
                  _searchController.text = widget.controller.searchQuery;
                  setState(() => _navIndex = 1);
                }
              },
            ),

            // Floating Quick-Shuffle FAB (Home) + Floating Mini-Player + Floating Bottom Nav
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        final showFab = _navIndex == 0;
                        if (!showFab) return const SizedBox.shrink();
                        final style = palette.uiStyle;
                        final fabRadius = palette.geometry.fabRadius.clamp(
                          4.0,
                          24.0,
                        );
                        final isAmoled = style == NeodymUiStyle.amoledPureBlack;
                        final isGlass = style == NeodymUiStyle.liquidGlass;
                        final isMinimal =
                            style == NeodymUiStyle.cleanMinimalist;
                        final fabBorderRadius = BorderRadius.circular(
                          isGlass ? 24.0 : fabRadius,
                        );
                        final fgColor = isAmoled
                            ? palette.primary
                            : (isMinimal
                                  ? palette.backgroundMid
                                  : palette.onPrimary);
                        final useGradient =
                            !isAmoled &&
                            !isMinimal &&
                            (isGlass || style == NeodymUiStyle.ytMusicModern);
                        final solidBg = isAmoled
                            ? Colors.black
                            : (isMinimal
                                  ? palette.textPrimary
                                  : Color.lerp(
                                      palette.surface,
                                      palette.primary,
                                      0.86,
                                    )!);

                        return Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              right: 16,
                              bottom: 10,
                            ),
                            child: Tooltip(
                              message: 'Neodym AI',
                              child: Material(
                                color: Colors.transparent,
                                elevation: isMinimal ? 0 : (isGlass ? 8 : 6),
                                shadowColor: palette.primary.withValues(
                                  alpha: isAmoled ? 0.45 : 0.36,
                                ),
                                borderRadius: fabBorderRadius,
                                child: Ink(
                                  decoration: BoxDecoration(
                                    color: useGradient ? null : solidBg,
                                    gradient: useGradient
                                        ? LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              palette.primary,
                                              Color.lerp(
                                                palette.primary,
                                                palette.secondary,
                                                0.48,
                                              )!,
                                            ],
                                          )
                                        : null,
                                    borderRadius: fabBorderRadius,
                                    border: isAmoled
                                        ? Border.all(
                                            color: palette.primary,
                                            width: 1.4,
                                          )
                                        : (isGlass
                                              ? Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.32),
                                                  width: 1.0,
                                                )
                                              : null),
                                  ),
                                  child: InkWell(
                                    borderRadius: fabBorderRadius,
                                    onTap: _openNeodymAiScreen,
                                    child: Container(
                                      height: 46,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.auto_awesome_rounded,
                                            color: fgColor,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'AI',
                                            style: TextStyle(
                                              color: fgColor,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    FloatingMiniPlayer(
                      controller: widget.controller,
                      hasBottomNavBelow: true,
                      bottomMargin:
                          palette.uiStyle == NeodymUiStyle.ytMusicModern
                          ? 0
                          : 8,
                      onNavigateToArtist: () {
                        final active =
                            widget.controller.audioHandler.currentTrack;
                        if (active != null) {
                          _openArtist(
                            active.artist,
                            avatarUrl: active.artworkUrl,
                          );
                        } else {
                          _searchController.text =
                              widget.controller.searchQuery;
                          setState(() => _navIndex = 1);
                        }
                      },
                    ),
                    _buildLiquidGlassBottomNav(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isLiquidGlass = palette.uiStyle == NeodymUiStyle.liquidGlass;
    final totalSongs = widget.controller.allSongs.length;
    final hiResCount = widget.controller.hiResTrackCount;
    final subtitleText = widget.controller.hasPermission
        ? l10n.libraryStatsSubtitle(totalSongs, hiResCount)
        : (isLiquidGlass
              ? l10n.liquidGlassEngineSubtitle
              : '${palette.uiStyle.label} • Hi-Res Audio');

    final isId = Localizations.localeOf(context).languageCode == 'id';
    final style = palette.uiStyle;
    final logoRadius = switch (style) {
      NeodymUiStyle.ytMusicModern => 10.0,
      NeodymUiStyle.liquidGlass => 14.0,
      NeodymUiStyle.amoledPureBlack => 8.0,
      NeodymUiStyle.materialTonal => 17.0,
      NeodymUiStyle.cleanMinimalist => 4.0,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 6),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(logoRadius),
              border: Border.all(
                color: style == NeodymUiStyle.amoledPureBlack
                    ? palette.primary
                    : palette.borderSubtle,
                width: style == NeodymUiStyle.amoledPureBlack ? 1.3 : 0.9,
              ),
              boxShadow: isLiquidGlass
                  ? [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: 0.32),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/neodym.png',
              width: 34,
              height: 34,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => Icon(
                Icons.graphic_eq_rounded,
                color: palette.primary,
                size: 19,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLiquidGlass)
                  ShaderMask(
                    shaderCallback: (bounds) =>
                        palette.primaryGradient.createShader(bounds),
                    child: const Text(
                      'NEODYM',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.2,
                      ),
                    ),
                  )
                else
                  Text(
                    'NEODYM',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 18.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.6,
                    ),
                  ),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isId ? 'Riwayat' : 'History',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 34),
            visualDensity: VisualDensity.compact,
            onPressed: _openHistoryScreen,
            icon: Icon(
              Icons.history_rounded,
              color: palette.textSecondary,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: isId ? 'Statistik' : 'Stats',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 34),
            visualDensity: VisualDensity.compact,
            onPressed: _openStatsScreen,
            icon: Icon(
              Icons.bar_chart_rounded,
              color: palette.textSecondary,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: l10n.listenTogetherTitle,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 34),
            visualDensity: VisualDensity.compact,
            onPressed: _openListenTogetherScreen,
            icon: Icon(
              Icons.group_rounded,
              color: widget.controller.listenTogetherService.isConnected
                  ? palette.primary
                  : palette.textPrimary,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: l10n.tooltipEqualizerDirect,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 34),
            visualDensity: VisualDensity.compact,
            onPressed: _openEqualizerScreen,
            icon: Icon(
              Icons.equalizer_rounded,
              color: palette.textPrimary,
              size: 20,
            ),
          ),
          if (widget.controller.hasPermission)
            IconButton(
              tooltip: l10n.tooltipRescanAudio,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 34),
              visualDensity: VisualDensity.compact,
              onPressed: widget.controller.isScanning
                  ? null
                  : widget.controller.scanLibrary,
              icon: Icon(
                Icons.refresh_rounded,
                color: palette.primary,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  // ---- TAB 0: DYNAMIC HOME (ONLINE YOUTUBE MUSIC MODE vs OFFLINE DEVICE MODE) ----

  Widget _buildHomeTab() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isOnline = widget.controller.isOnline;

    return RefreshIndicator(
      color: palette.primary,
      backgroundColor: palette.surface,
      onRefresh: () async {
        if (widget.controller.hasPermission) {
          await widget.controller.scanLibrary();
        }
        if (widget.controller.isOnline) {
          await widget.controller.selectMood(
            widget.controller.selectedMood,
            forceRefresh: true,
          );
        }
      },
      child: isOnline
          ? _buildOnlineHomeList(context, l10n, palette)
          : _buildOfflineHomeList(context, l10n, palette),
    );
  }

  Widget _buildOnlineHomeList(
    BuildContext context,
    AppLocalizations l10n,
    NeodymPalette palette,
  ) {
    final continueTracks = widget.controller.continueListening;
    final pinnedSpeedDial = widget.controller.pinnedSpeedDialTracks;
    final picks = widget.controller.quickPicks;
    final trending = widget.controller.trendingReleases;
    final extraShelves = widget.controller.homeExtraShelves;
    final isLiquidGlass = palette.uiStyle == NeodymUiStyle.liquidGlass;
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final screenWidth = MediaQuery.sizeOf(context).width;
    final quickPickColWidth = (screenWidth - 44).clamp(256.0, 344.0);

    // Build personalized Speed Dial pool (up to 26 items across 3 paginated 3x3
    // grids + Dice tile), mixing Tracks & circular Artist tiles (matching video)
    // and prioritizing subscribed/pinned/recent/liked items.
    final speedDialTracks = <NeodymTrack>[];
    final speedSeen = <int>{};
    void addSpeedDial(Iterable<NeodymTrack> list) {
      for (final t in list) {
        if (speedSeen.add(t.id)) {
          speedDialTracks.add(t);
          if (speedDialTracks.length >= 24) break;
        }
      }
    }

    addSpeedDial(pinnedSpeedDial);
    addSpeedDial(continueTracks);
    addSpeedDial(widget.controller.likedSongs);
    if (extraShelves.isNotEmpty) {
      for (final shelf in extraShelves) {
        addSpeedDial(shelf.tracks.take(4));
      }
    }
    if (picks.length >= 8) {
      addSpeedDial(picks.skip(6));
    }

    // Collect up to 3 distinct Artist entries (Subscribed first, then top artists)
    final speedDialArtists = <_SpeedDialEntry>[];
    final seenArtistNames = <String>{};
    for (final sub in widget.controller.subscribedArtists) {
      final key = sub.name.trim().toLowerCase();
      if (key.length < 2 || !seenArtistNames.add(key)) continue;
      speedDialArtists.add(
        _SpeedDialEntry.artist(
          artistName: sub.name,
          artistBrowseId: sub.browseId.startsWith('UC') ? sub.browseId : null,
          avatarUrl: sub.avatarUrl,
        ),
      );
      if (speedDialArtists.length >= 3) break;
    }
    if (speedDialArtists.length < 3) {
      for (final shelf in extraShelves) {
        if (shelf.kind != HomeShelfKind.similarArtist) continue;
        final key = shelf.title.trim().toLowerCase();
        if (key.length < 2 || !seenArtistNames.add(key)) continue;
        speedDialArtists.add(
          _SpeedDialEntry.artist(
            artistName: shelf.title,
            artistBrowseId: shelf.artistBrowseId,
            avatarUrl: shelf.avatarUrl ?? shelf.tracks.firstOrNull?.artworkUrl,
          ),
        );
        if (speedDialArtists.length >= 3) break;
      }
    }
    if (speedDialArtists.length < 2) {
      for (final t in [...continueTracks, ...widget.controller.likedSongs, ...picks]) {
        final primary = ArtistDetailScreen.primaryArtistName(t.artist);
        final key = primary.toLowerCase();
        if (key.length < 2 ||
            key == 'youtube music' ||
            key == 'unknown artist' ||
            key == 'neodym online' ||
            !seenArtistNames.add(key)) {
          continue;
        }
        speedDialArtists.add(
          _SpeedDialEntry.artist(
            artistName: primary,
            avatarUrl: t.artworkUrl,
          ),
        );
        if (speedDialArtists.length >= 2) break;
      }
    }

    // Interleave circular Artist tiles naturally into page 0 (slots 3, 6, etc.)
    // Only render Speed Dial when the user has personalized tracks or subscribed artists
    final speedDialEntries = <_SpeedDialEntry>[];
    if (speedDialTracks.isNotEmpty ||
        widget.controller.subscribedArtists.isNotEmpty) {
      var trackIdx = 0;
      var artistIdx = 0;
      while (speedDialEntries.length < 26 &&
          (trackIdx < speedDialTracks.length ||
              artistIdx < speedDialArtists.length)) {
        final pos = speedDialEntries.length;
        final insertArtistHere =
            artistIdx < speedDialArtists.length &&
            (pos == 3 ||
                pos == 6 ||
                (pos == 4 && trackIdx >= speedDialTracks.length));
        if (insertArtistHere) {
          speedDialEntries.add(speedDialArtists[artistIdx++]);
        } else if (trackIdx < speedDialTracks.length) {
          speedDialEntries.add(_SpeedDialEntry.track(speedDialTracks[trackIdx++]));
        } else if (artistIdx < speedDialArtists.length) {
          speedDialEntries.add(speedDialArtists[artistIdx++]);
        }
      }
    }

    final quickPickColumns = _chunkIntoFourRowColumns(picks);
    final trendingColumns = _chunkIntoFourRowColumns(trending);

    final preGenreShelves = extraShelves
        .where(
          (s) => s.id == 'new_releases' || s.id == 'vibe_cozy',
        )
        .toList(growable: false);
    final postGenreShelves = extraShelves
        .where(
          (s) => s.id != 'new_releases' && s.id != 'vibe_cozy',
        )
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, _kScrollBottomPadding + 42),
      children: [
        // 1. Expanded Mood & Vibe Chips Row (All, Feel Good, Relax, Sad, Romance,
        //    Energize, Commute, Party, Focus, Workout, Sleep)
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: NeodymMood.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final mood = NeodymMood.values[index];
              final selected = widget.controller.selectedMood == mood;
              final style = palette.uiStyle;
              final isAmoled = style == NeodymUiStyle.amoledPureBlack;
              final isTonal = style == NeodymUiStyle.materialTonal;
              final isMinimal = style == NeodymUiStyle.cleanMinimalist;
              final chipRadius = palette.geometry.chipRadius;
              return GestureDetector(
                onTap: () => widget.controller.selectMood(mood),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    gradient: selected && isLiquidGlass
                        ? palette.primaryGradient
                        : null,
                    color: selected
                        ? (isLiquidGlass
                              ? null
                              : (isAmoled
                                    ? Colors.black
                                    : (isTonal
                                          ? palette.primary.withValues(
                                              alpha: 0.28,
                                            )
                                          : palette.textPrimary)))
                        : (isAmoled
                              ? Colors.black
                              : palette.surface.withValues(
                                  alpha: isLiquidGlass ? 0.70 : 0.88,
                                )),
                    borderRadius: BorderRadius.circular(chipRadius),
                    border: isTonal && !selected
                        ? null
                        : Border.all(
                            color: selected
                                ? (isAmoled
                                      ? palette.primary
                                      : (isTonal
                                            ? palette.primary.withValues(
                                                alpha: 0.65,
                                              )
                                            : Colors.transparent))
                                : palette.borderSubtle,
                            width: isAmoled || isMinimal ? 1.2 : 0.9,
                          ),
                  ),
                  child: Center(
                    child: Text(
                      _localizedMoodLabel(l10n, mood),
                      style: TextStyle(
                        color: selected
                            ? (isLiquidGlass
                                  ? palette.onPrimary
                                  : (isAmoled || isTonal
                                        ? palette.primary
                                        : palette.backgroundMid))
                            : palette.textPrimary,
                        fontSize: 12.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // 2. Panggilan Cepat / Speed Dial (3x3 Paginated Grid: Tracks + Artists + Random Dice)
        if (speedDialEntries.isNotEmpty) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              isId ? 'Panggilan cepat' : 'Speed dial',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.25,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _SpeedDialPaginatedShelf(
            entries: speedDialEntries,
            controller: widget.controller,
            onTapTrack: (track, index) => _playSearchTrackWithFeedback(track),
            onTapArtist: (name, browseId, avatarUrl) => _openArtist(
              name,
              browseId: browseId,
              avatarUrl: avatarUrl,
            ),
            onTapDice: _shuffleHomePool,
          ),
        ],

        // 3. Lanjut Dengarkan / Continue Listening (2-row horizontal grid like video)
        if (continueTracks.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionHeader(
            title: l10n.continueListening,
            actionLabel: l10n.seeAll,
            onAction: _openHistoryScreen,
          ),
          const SizedBox(height: 10),
          if (continueTracks.length >= 4 && !isLiquidGlass)
            _TwoRowHorizontalCards(
              tracks: continueTracks.take(12).toList(growable: false),
              playHistoryEntries: widget.controller.playHistoryEntries,
              onTapTrack: (index) => _playWithFeedback(
                continueTracks,
                initialIndex: index,
                sourceName: l10n.continueListening,
              ),
              onTapArtist: (name, avatarUrl) =>
                  _openArtist(name, avatarUrl: avatarUrl),
            )
          else
            SizedBox(
              height: isLiquidGlass ? 164 : 192,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: continueTracks.take(10).length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final track = continueTracks[index];
                  return _ContinueListeningCard(
                    track: track,
                    onTap: () => _playWithFeedback(
                      continueTracks,
                      initialIndex: index,
                      sourceName: l10n.continueListening,
                    ),
                  );
                },
              ),
            ),
        ],

        // 4. Quick Picks / Song Mixes (4-Row Horizontal Swipeable Columns + Play All)
        const SizedBox(height: 22),
        _SectionHeader(
          title: widget.controller.selectedMood == NeodymMood.all
              ? l10n.quickPicks
              : '${l10n.quickPicks} • ${_localizedMoodLabel(l10n, widget.controller.selectedMood)}',
          actionLabel: picks.isNotEmpty ? l10n.playAll : null,
          actionIcon: Icons.play_arrow_rounded,
          onAction: picks.isNotEmpty
              ? () => _playWithFeedback(
                    picks,
                    initialIndex: 0,
                    sourceName: l10n.quickPicks,
                  )
              : null,
        ),
        const SizedBox(height: 8),
        if (widget.controller.isLoadingMood && picks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 30),
            child: Column(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: palette.primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.loadingMoodPicks,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          )
        else if (picks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: _buildEmptyState(
              icon: Icons.music_note_rounded,
              title: l10n.quickPicks,
              subtitle: l10n.searchOnlineIdleSubtitle,
              action: FilledButton.icon(
                onPressed: () => widget.controller.selectMood(
                  widget.controller.selectedMood,
                  forceRefresh: true,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.primary,
                  foregroundColor: palette.onPrimary,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.lyricsRetryButton),
              ),
            ),
          )
        else
          _buildFourRowCarousel(
            columns: quickPickColumns,
            allTracks: picks,
            colWidth: quickPickColWidth,
            sourceName: l10n.quickPicks,
          ),

        // 5. Trending & New Releases (4-Row Swipeable Columns like "Trending songs for you")
        if (trending.isNotEmpty) ...[
          const SizedBox(height: 22),
          _SectionHeader(
            title: l10n.trendingNewReleases,
            actionLabel: l10n.playAll,
            actionIcon: Icons.play_arrow_rounded,
            onAction: () => _playWithFeedback(
              trending,
              initialIndex: 0,
              sourceName: l10n.trendingNewReleases,
            ),
          ),
          const SizedBox(height: 8),
          if (trending.length >= 4)
            _buildFourRowCarousel(
              columns: trendingColumns,
              allTracks: trending,
              colWidth: quickPickColWidth,
              sourceName: l10n.trendingNewReleases,
            )
          else
            SizedBox(
              height: 214,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: trending.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final track = trending[index];
                  return _TrendingReleaseCard(
                    track: track,
                    onTap: () => _playWithFeedback(
                      trending,
                      initialIndex: index,
                      sourceName: l10n.trendingNewReleases,
                    ),
                  );
                },
              ),
            ),
        ],

        // 6. New Releases & Contextual Vibe Shelf ("New releases", "Rain + Feels")
        for (final shelf in preGenreShelves)
          _buildDiscoveryShelfWidget(
            context: context,
            shelf: shelf,
            l10n: l10n,
            palette: palette,
            colWidth: quickPickColWidth,
          ),

        // 7. Mood dan Genre — 4-Row Horizontally Scrollable 36-Genre Pill Carousel
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isId ? 'Mood dan Genre' : 'Moods & Genres',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              IconButton(
                tooltip: isId ? 'Semua Mood & Genre' : 'All Moods & Genres',
                visualDensity: VisualDensity.compact,
                onPressed: _openAllMoodsGenresDirectory,
                icon: Icon(
                  Icons.arrow_forward_rounded,
                  color: palette.textPrimary,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
        _MoodGenreCarousel(
          onSelectGenre: _openGenreMixSheet,
        ),

        // 8. Rich Extended Discovery Shelves (Trending Community Collage Playlists,
        //    SERUPA DENGAN <Artist>, Today's Dangdut / Top Hits, All Time Hits, Covers & Remixes)
        for (final shelf in postGenreShelves)
          _buildDiscoveryShelfWidget(
            context: context,
            shelf: shelf,
            l10n: l10n,
            palette: palette,
            colWidth: quickPickColWidth,
          ),
      ],
    );
  }

  List<List<NeodymTrack>> _chunkIntoFourRowColumns(List<NeodymTrack> tracks) {
    final columns = <List<NeodymTrack>>[];
    for (var i = 0; i < tracks.length; i += 4) {
      columns.add(tracks.sublist(i, (i + 4).clamp(0, tracks.length)));
    }
    return columns;
  }

  Widget _buildFourRowCarousel({
    required List<List<NeodymTrack>> columns,
    required List<NeodymTrack> allTracks,
    required double colWidth,
    required String sourceName,
  }) {
    final rowCount = columns.isEmpty ? 0 : columns.first.length.clamp(1, 4);
    final height = rowCount * 68.0 + 4.0;
    return SizedBox(
      height: height,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: columns.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, colIdx) {
          final columnTracks = columns[colIdx];
          return SizedBox(
            width: colWidth,
            child: Column(
              children: [
                for (var rowIdx = 0; rowIdx < columnTracks.length; rowIdx++)
                  _YtmQuickPickRow(
                    track: columnTracks[rowIdx],
                    controller: widget.controller,
                    onTap: () => _playWithFeedback(
                      allTracks,
                      initialIndex: colIdx * 4 + rowIdx,
                      sourceName: sourceName,
                    ),
                    onOpenArtist: () => _openArtist(
                      columnTracks[rowIdx].artist,
                      avatarUrl: columnTracks[rowIdx].artworkUrl,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDiscoveryShelfWidget({
    required BuildContext context,
    required HomeDiscoveryShelf shelf,
    required AppLocalizations l10n,
    required NeodymPalette palette,
    required double colWidth,
  }) {
    if (!shelf.hasContent) return const SizedBox.shrink();

    switch (shelf.kind) {
      case HomeShelfKind.newReleases:
        final items = shelf.catalogItems;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      shelf.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: shelf.title,
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      if (items.isNotEmpty) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ArtistSectionMoreScreen.catalog(
                              controller: widget.controller,
                              title: shelf.title,
                              artistName: 'YouTube Music',
                              sectionKind: OnlineArtistSectionKind.albums,
                              initialItems: items,
                            ),
                          ),
                        );
                      } else {
                        _openGenreMixSheet(
                          shelf.title,
                          'new release music hits audio',
                        );
                      }
                    },
                    icon: Icon(
                      Icons.arrow_forward_rounded,
                      color: palette.primary,
                      size: 21,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 214,
              child: items.isNotEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _HomeCatalogReleaseCard(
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
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: shelf.tracks.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final track = shelf.tracks[index];
                        return _TrendingReleaseCard(
                          track: track,
                          onTap: () => _playWithFeedback(
                            shelf.tracks,
                            initialIndex: index,
                            sourceName: shelf.title,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

      case HomeShelfKind.fourRowList:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            _SectionHeader(
              title: shelf.title,
              actionLabel: l10n.playAll,
              actionIcon: Icons.play_arrow_rounded,
              onAction: () => _playWithFeedback(
                shelf.tracks,
                initialIndex: 0,
                sourceName: shelf.title,
              ),
            ),
            const SizedBox(height: 8),
            _buildFourRowCarousel(
              columns: _chunkIntoFourRowColumns(shelf.tracks),
              allTracks: shelf.tracks,
              colWidth: colWidth,
              sourceName: shelf.title,
            ),
          ],
        );

      case HomeShelfKind.collagePlaylists:
        final communityItems = shelf.catalogItems;
        final bundles = <List<NeodymTrack>>[];
        for (var i = 0; i < shelf.tracks.length; i += 4) {
          final slice = shelf.tracks.sublist(
            i,
            (i + 4).clamp(0, shelf.tracks.length),
          );
          if (slice.isNotEmpty) bundles.add(slice);
        }
        final isId = Localizations.localeOf(context).languageCode == 'id';
        final bundleNames = isId
            ? const [
                'Mix Best Indonesia',
                'Galau & Indie Malam',
                'Obat Ngantuk Hits',
                'Top Viral Pilihan',
              ]
            : const [
                'Best Mix Favorites',
                'Late Night Vibes',
                'Energy Boost Mix',
                'Top Viral Picks',
              ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            _SectionHeader(title: shelf.title),
            const SizedBox(height: 10),
            SizedBox(
              height: 214,
              child: communityItems.isNotEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: communityItems.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, idx) {
                        final item = communityItems[idx];
                        return _HomeCatalogReleaseCard(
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
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: bundles.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, idx) {
                        final tracks = bundles[idx];
                        final label = idx < bundleNames.length
                            ? bundleNames[idx]
                            : tracks.first.title;
                        return _PlaylistCollageCard(
                          title: label,
                          subtitle: tracks
                              .map((t) => t.artist)
                              .take(2)
                              .join(', '),
                          tracks: tracks,
                          onTap: () => _playWithFeedback(
                            tracks,
                            initialIndex: 0,
                            sourceName: label,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

      case HomeShelfKind.similarArtist:
        final firstTrack = shelf.tracks.firstOrNull;
        final avatarUrl = shelf.avatarUrl ?? firstTrack?.artworkUrl;
        void openThisArtist() => _openArtist(
          shelf.title,
          browseId: shelf.artistBrowseId,
          avatarUrl: avatarUrl,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: openThisArtist,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 10, 10),
                  child: Row(
                    children: [
                      NeodymArtwork(
                        id: firstTrack?.id ?? shelf.title.hashCode.abs(),
                        artworkUrl: avatarUrl,
                        localArtworkPath: firstTrack?.localArtworkPath,
                        size: 40,
                        borderRadius: 20,
                        icon: Icons.person_rounded,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (shelf.eyebrow != null &&
                                shelf.eyebrow!.isNotEmpty)
                              Text(
                                shelf.eyebrow!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textMuted,
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            Text(
                              shelf.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: shelf.title,
                        visualDensity: VisualDensity.compact,
                        onPressed: openThisArtist,
                        icon: Icon(
                          Icons.arrow_forward_rounded,
                          color: palette.primary,
                          size: 21,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 214,
              child: shelf.catalogItems.isNotEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: shelf.catalogItems.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = shelf.catalogItems[index];
                        return _HomeCatalogReleaseCard(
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
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: shelf.tracks.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final track = shelf.tracks[index];
                        return _TrendingReleaseCard(
                          track: track,
                          onTap: () => _playWithFeedback(
                            shelf.tracks,
                            initialIndex: index,
                            sourceName: shelf.title,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

      case HomeShelfKind.similarTrack:
        final firstTrack = shelf.tracks.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openGenreMixSheet(
                  shelf.title,
                  '${shelf.title} similar songs mix audio',
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 10, 10),
                  child: Row(
                    children: [
                      NeodymArtwork(
                        id: firstTrack?.id ?? shelf.title.hashCode.abs(),
                        artworkUrl: shelf.avatarUrl ?? firstTrack?.artworkUrl,
                        localArtworkPath: firstTrack?.localArtworkPath,
                        size: 40,
                        borderRadius: 10,
                        icon: Icons.music_note_rounded,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (shelf.eyebrow != null &&
                                shelf.eyebrow!.isNotEmpty)
                              Text(
                                shelf.eyebrow!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textMuted,
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            Text(
                              shelf.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: shelf.title,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openGenreMixSheet(
                          shelf.title,
                          '${shelf.title} similar songs mix audio',
                        ),
                        icon: Icon(
                          Icons.arrow_forward_rounded,
                          color: palette.primary,
                          size: 21,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 214,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: shelf.tracks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final track = shelf.tracks[index];
                  return _TrendingReleaseCard(
                    track: track,
                    onTap: () => _playWithFeedback(
                      shelf.tracks,
                      initialIndex: index,
                      sourceName: shelf.title,
                    ),
                  );
                },
              ),
            ),
          ],
        );

      case HomeShelfKind.squareCards:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (shelf.eyebrow != null && shelf.eyebrow!.isNotEmpty)
                    Text(
                      shelf.eyebrow!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 10.6,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    shelf.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 18.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 214,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: shelf.tracks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final track = shelf.tracks[index];
                  return _TrendingReleaseCard(
                    track: track,
                    onTap: () => _playWithFeedback(
                      shelf.tracks,
                      initialIndex: index,
                      sourceName: shelf.title,
                    ),
                  );
                },
              ),
            ),
          ],
        );
    }
  }

  Widget _buildOfflineHomeList(
    BuildContext context,
    AppLocalizations l10n,
    NeodymPalette palette,
  ) {
    final liked = widget.controller.localLikedSongs;
    final added = widget.controller.recentlyAdded;
    final most = widget.controller.localMostPlayed;
    final deviceSongs = widget.controller.allSongs;

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, _kScrollBottomPadding),
      children: [
        // Offline Status Pill Banner
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: LiquidGlassContainer(
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            borderColor: palette.primary.withValues(alpha: 0.45),
            child: Row(
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  size: 17,
                  color: palette.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    l10n.offlineBannerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (!widget.controller.hasPermission)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _buildCompactPermissionBanner(),
          ),

        // Offline Local Smart Shortcut Cards: Liked Songs, Recently Added, Most Played
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.smartListsHeading,
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 11.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.7,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SmartShortcutCard(
                      icon: Icons.favorite_rounded,
                      accent: NeodymColors.plasmaMagenta,
                      title: l10n.likedSongs,
                      countLabel: l10n.songCountLabel(liked.length),
                      onTap: () => _openPlaylist('smart_liked'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SmartShortcutCard(
                      icon: Icons.auto_awesome_rounded,
                      accent: NeodymColors.mintGlow,
                      title: l10n.recentlyAdded,
                      countLabel: l10n.songCountLabel(added.length),
                      onTap: () => _openPlaylist('smart_added'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SmartShortcutCard(
                      icon: Icons.local_fire_department_rounded,
                      accent: NeodymColors.hiResGold,
                      title: l10n.mostPlayed,
                      countLabel: l10n.songCountLabel(most.length),
                      onTap: () => _openPlaylist('smart_most_played'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        _SectionHeader(
          title: l10n.deviceSongsHeading,
          actionLabel: deviceSongs.isNotEmpty ? l10n.seeAll : null,
          onAction: deviceSongs.isNotEmpty
              ? () => setState(() => _navIndex = 2)
              : null,
        ),
        const SizedBox(height: 6),
        if (deviceSongs.isEmpty)
          _buildEmptyState(
            icon: Icons.library_music_outlined,
            title: l10n.emptyLibraryTitle,
            subtitle: l10n.emptyLibrarySubtitle,
          )
        else
          for (var i = 0; i < deviceSongs.take(25).length; i++)
            TrackTile(
              track: deviceSongs[i],
              controller: widget.controller,
              onTap: () => _playWithFeedback(
                deviceSongs,
                initialIndex: i,
                sourceName: l10n.deviceSongsHeading,
              ),
            ),
      ],
    );
  }

  // ---- TAB 1: DEDICATED SEARCH (STRICT ONLINE vs DEVICE / LOCAL TOGGLE) ----

  Widget _buildSearchTab() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final mode = widget.controller.searchTabMode;
    final isOnlineMode = mode == SearchTabMode.online;
    final hiResOnly = widget.controller.hiResOnly;
    final rawSearch = widget.controller.searchQuery;
    final isSpotifyQuery = OnlineMusicService.isSpotifyLink(rawSearch);
    final MusicPlatformBrand? detectedLinkBrand = isSpotifyQuery
        ? MusicPlatformBrand.spotify
        : OnlineMusicService.isAppleMusicLink(rawSearch)
        ? MusicPlatformBrand.appleMusic
        : UnifiedOnlineSearchService.isDeezerLink(rawSearch)
        ? MusicPlatformBrand.deezer
        : UnifiedOnlineSearchService.isSoundCloudLink(rawSearch)
        ? MusicPlatformBrand.soundCloud
        : (rawSearch.contains('music.youtube.com') ||
              rawSearch.contains('youtu.be/') ||
              rawSearch.contains('youtube.com/watch'))
        ? MusicPlatformBrand.youtubeMusic
        : null;

    return Column(
      children: [
        // Adaptive Search Input Bar matching active UI Style geometry
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: LiquidGlassContainer(
            borderRadius: palette.geometry.searchBarRadius,
            adaptRadiusToStyle: false,
            padding: const EdgeInsets.fromLTRB(14, 2, 6, 2),
            child: Row(
              children: [
                if (detectedLinkBrand != null)
                  MusicPlatformLogo(brand: detectedLinkBrand, size: 20)
                else
                  Icon(
                    Icons.search_rounded,
                    color: palette.primary,
                    size: 20,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    textInputAction: TextInputAction.search,
                    onChanged: widget.controller.setSearchQuery,
                    onSubmitted: _handleSearchSubmit,
                    style: TextStyle(color: palette.textPrimary, fontSize: 13.8),
                    decoration: InputDecoration(
                      hintText: isOnlineMode
                          ? l10n.searchOnlineHint
                          : l10n.searchDeviceHint,
                      hintStyle: TextStyle(
                        color: palette.textMuted,
                        fontSize: 13,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                if (widget.controller.searchQuery.isNotEmpty) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _searchController.clear();
                      widget.controller.setSearchQuery('');
                    },
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: palette.textMuted,
                    ),
                  ),
                  if (isOnlineMode || isSpotifyQuery)
                    FilledButton(
                      onPressed: widget.controller.isSearchingOnline
                          ? null
                          : () => _handleSearchSubmit(_searchController.text),
                      style: FilledButton.styleFrom(
                        backgroundColor: isSpotifyQuery
                            ? const Color(0xFF1DB954)
                            : palette.primary,
                        foregroundColor: palette.onPrimary,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        isSpotifyQuery
                            ? l10n.spotifyImportAction
                            : l10n.searchOnlineAction,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),

        // Strict 2-Option Segmented Toggle: Online (default) vs Device / Local
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              for (final entry in [
                (
                  SearchTabMode.online,
                  l10n.searchTabOnline,
                  Icons.public_rounded,
                ),
                (
                  SearchTabMode.device,
                  l10n.searchTabDevice,
                  Icons.smartphone_rounded,
                ),
              ]) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => widget.controller.setSearchTabMode(entry.$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: mode == entry.$1 &&
                                palette.uiStyle == NeodymUiStyle.liquidGlass
                            ? palette.primaryGradient
                            : null,
                        color: mode == entry.$1
                            ? (palette.uiStyle == NeodymUiStyle.liquidGlass
                                  ? null
                                  : (palette.uiStyle ==
                                            NeodymUiStyle.amoledPureBlack
                                        ? Colors.black
                                        : (palette.uiStyle ==
                                                  NeodymUiStyle.materialTonal
                                              ? palette.primary.withValues(
                                                  alpha: 0.28,
                                                )
                                              : palette.textPrimary)))
                            : (palette.uiStyle == NeodymUiStyle.amoledPureBlack
                                  ? Colors.black
                                  : palette.surface.withValues(alpha: 0.78)),
                        borderRadius: BorderRadius.circular(
                          palette.geometry.chipRadius,
                        ),
                        border:
                            palette.uiStyle == NeodymUiStyle.materialTonal &&
                                mode != entry.$1
                            ? null
                            : Border.all(
                                color: mode == entry.$1
                                    ? (palette.uiStyle ==
                                              NeodymUiStyle.amoledPureBlack
                                          ? palette.primary
                                          : Colors.transparent)
                                    : palette.borderSubtle,
                                width:
                                    palette.uiStyle ==
                                            NeodymUiStyle.amoledPureBlack ||
                                        palette.uiStyle ==
                                            NeodymUiStyle.cleanMinimalist
                                    ? 1.2
                                    : 0.9,
                              ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            entry.$3,
                            size: 15,
                            color: mode == entry.$1
                                ? (palette.uiStyle == NeodymUiStyle.liquidGlass
                                      ? palette.onPrimary
                                      : (palette.uiStyle ==
                                                    NeodymUiStyle
                                                        .amoledPureBlack ||
                                                palette.uiStyle ==
                                                    NeodymUiStyle.materialTonal
                                            ? palette.primary
                                            : palette.backgroundMid))
                                : palette.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              entry.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: mode == entry.$1
                                    ? (palette.uiStyle ==
                                              NeodymUiStyle.liquidGlass
                                          ? palette.onPrimary
                                          : (palette.uiStyle ==
                                                        NeodymUiStyle
                                                            .amoledPureBlack ||
                                                    palette.uiStyle ==
                                                        NeodymUiStyle
                                                            .materialTonal
                                                ? palette.primary
                                                : palette.backgroundMid))
                                    : palette.textSecondary,
                                fontSize: 12.8,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (entry.$1 == SearchTabMode.online) const SizedBox(width: 8),
              ],
            ],
          ),
        ),

        // 5-Platform Filter Chips when Online mode is selected;
        // Local quality/codec chips when Device mode is selected.
        if (isOnlineMode) ...[
          _buildOnlinePlatformFilterRow(l10n, palette),
          const SizedBox(height: 8),
        ] else ...[
          _buildLocalQualityFilterRow(l10n, palette, hiResOnly),
          const SizedBox(height: 8),
        ],

        // Recent Search History Strip (persisted in SQLite unless paused in Privacy)
        if (widget.controller.searchQuery.trim().isEmpty &&
            widget.controller.searchHistory.isNotEmpty) ...[
          SizedBox(
            height: 36,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: widget.controller.searchHistory.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final query = widget.controller.searchHistory[index];
                return Container(
                  decoration: BoxDecoration(
                    color: palette.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(18),
                        ),
                        onTap: () {
                          _searchController.text = query;
                          _handleSearchSubmit(query);
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_rounded,
                                size: 14,
                                color: palette.textMuted,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                query,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(18),
                        ),
                        onTap: () =>
                            widget.controller.removeSearchHistoryQuery(query),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(3, 6, 8, 6),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],

        Expanded(
          child: isOnlineMode
              ? _buildOnlineSearchResultsBody(l10n, palette)
              : _buildDeviceTrackListBody(
                  l10n: l10n,
                  palette: palette,
                  songs: widget.controller.deviceSearchTracks,
                  showArtistCard: true,
                ),
        ),
      ],
    );
  }

  Widget _buildOnlinePlatformFilterRow(
    AppLocalizations l10n,
    NeodymPalette palette,
  ) {
    final active = widget.controller.selectedOnlinePlatform;
    final platforms =
        <(OnlineSearchPlatform, MusicPlatformBrand, String, Color)>[
          (
            OnlineSearchPlatform.all,
            MusicPlatformBrand.all,
            l10n.platformAll,
            palette.primary,
          ),
          (
            OnlineSearchPlatform.youtubeMusic,
            MusicPlatformBrand.youtubeMusic,
            l10n.platformYtMusic,
            const Color(0xFFFF0033),
          ),
          (
            OnlineSearchPlatform.spotify,
            MusicPlatformBrand.spotify,
            l10n.platformSpotify,
            const Color(0xFF1ED760),
          ),
          (
            OnlineSearchPlatform.appleMusic,
            MusicPlatformBrand.appleMusic,
            l10n.platformAppleMusic,
            const Color(0xFFFA2D48),
          ),
          (
            OnlineSearchPlatform.deezer,
            MusicPlatformBrand.deezer,
            l10n.platformDeezer,
            const Color(0xFFA238FF),
          ),
          (
            OnlineSearchPlatform.soundCloud,
            MusicPlatformBrand.soundCloud,
            l10n.platformSoundCloud,
            const Color(0xFFFF5500),
          ),
        ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: platforms.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, idx) {
          final item = platforms[idx];
          final selected = active == item.$1;
          final brand = item.$2;
          final accent = item.$4;
          return GestureDetector(
            onTap: () => widget.controller.setOnlineSearchPlatform(item.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: selected
                    ? accent.withValues(alpha: 0.22)
                    : palette.surface.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(
                  palette.geometry.chipRadius,
                ),
                border: Border.all(
                  color: selected
                      ? accent.withValues(alpha: 0.85)
                      : palette.borderSubtle,
                  width: selected ? 1.15 : 0.9,
                ),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MusicPlatformLogo(
                      brand: brand,
                      size: 16,
                      fallbackAccent: accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.$3,
                      style: TextStyle(
                        color: selected
                            ? palette.textPrimary
                            : palette.textSecondary,
                        fontSize: 11.8,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildOnlineSearchResultsBody(
    AppLocalizations l10n,
    NeodymPalette palette,
  ) {
    final songs = widget.controller.onlineSearchTracks;
    final query = widget.controller.searchQuery.trim();

    if (widget.controller.isSearchingOnline) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(strokeWidth: 2.8, color: palette.primary),
            const SizedBox(height: 14),
            Text(
              l10n.searchingOnlineLabel,
              style: TextStyle(color: palette.textSecondary, fontSize: 13.5),
            ),
          ],
        ),
      );
    }

    if (!widget.controller.isOnline && songs.isEmpty) {
      return _buildEmptyState(
        icon: Icons.wifi_off_rounded,
        title: l10n.offlineBannerText,
        subtitle: l10n.streamFailedSnack,
      );
    }

    if (songs.isEmpty) {
      return _buildEmptyState(
        icon: query.isEmpty ? Icons.public_rounded : Icons.music_off_rounded,
        title: query.isEmpty
            ? l10n.searchOnlineIdleTitle
            : l10n.noSongsFoundTitle,
        subtitle: l10n.searchOnlineIdleSubtitle,
        action: query.isNotEmpty
            ? FilledButton.icon(
                onPressed: () => widget.controller.submitOnlineSearch(query),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.primary,
                  foregroundColor: palette.onPrimary,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.lyricsRetryButton),
              )
            : null,
      );
    }

    return _buildDeviceTrackListBody(
      l10n: l10n,
      palette: palette,
      songs: songs,
      showArtistCard: query.isNotEmpty,
      isOnlineList: true,
    );
  }

  // ---- TAB 2: STRICT DEVICE LIBRARY (SONGS, ALBUMS, FOLDERS, PLAYLISTS, DOWNLOADED) ----

  Widget _buildLibraryTab() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final hiResOnly = widget.controller.hiResOnly;

    return Column(
      children: [
        if (!widget.controller.hasPermission)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: _buildCompactPermissionBanner(),
          ),

        // Hi-Res / Lossless & Codec Filter Bar (Strictly Device Files)
        _buildLocalQualityFilterRow(l10n, palette, hiResOnly),
        const SizedBox(height: 10),

        // 6 Scrollable Sub-Tabs: Songs / Albums / Folders / Playlists / Offline / Artists
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LiquidGlassContainer(
            height: 42,
            borderRadius: palette.geometry.chipRadius.clamp(4.0, 22.0),
            adaptRadiusToStyle: false,
            padding: const EdgeInsets.all(4),
            child: TabBar(
              controller: _libraryTabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                gradient: palette.uiStyle == NeodymUiStyle.liquidGlass
                    ? palette.primaryGradient
                    : null,
                color: palette.uiStyle == NeodymUiStyle.liquidGlass
                    ? null
                    : (palette.uiStyle == NeodymUiStyle.amoledPureBlack
                          ? Colors.black
                          : (palette.uiStyle == NeodymUiStyle.materialTonal
                                ? palette.primary.withValues(alpha: 0.28)
                                : palette.textPrimary)),
                border: palette.uiStyle == NeodymUiStyle.amoledPureBlack
                    ? Border.all(color: palette.primary, width: 1.1)
                    : null,
                borderRadius: BorderRadius.circular(
                  (palette.geometry.chipRadius - 3).clamp(2.0, 18.0),
                ),
              ),
              labelColor: palette.uiStyle == NeodymUiStyle.liquidGlass
                  ? palette.onPrimary
                  : (palette.uiStyle == NeodymUiStyle.amoledPureBlack ||
                            palette.uiStyle == NeodymUiStyle.materialTonal
                        ? palette.primary
                        : palette.backgroundMid),
              unselectedLabelColor: palette.textSecondary,
              labelPadding: const EdgeInsets.symmetric(horizontal: 14),
              labelStyle: const TextStyle(
                fontSize: 12.6,
                fontWeight: FontWeight.w800,
              ),
              tabs: [
                Tab(text: l10n.tabSongs),
                Tab(text: l10n.tabAlbums),
                Tab(text: l10n.tabFolders),
                Tab(text: l10n.tabPlaylists),
                Tab(text: l10n.tabOffline),
                Tab(
                  text: Localizations.localeOf(context).languageCode == 'id'
                      ? 'Artis'
                      : 'Artists',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        Expanded(
          child: TabBarView(
            controller: _libraryTabController,
            children: [
              _buildDeviceTrackListBody(
                l10n: l10n,
                palette: palette,
                songs: widget.controller.libraryDeviceSongs,
                showArtistCard: false,
              ),
              _buildAlbumsSubTab(),
              _buildFoldersSubTab(),
              _buildPlaylistsTab(),
              _buildDownloadedOfflineSubTab(),
              _buildArtistsSubTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLocalQualityFilterRow(
    AppLocalizations l10n,
    NeodymPalette palette,
    bool hiResOnly,
  ) {
    return SizedBox(
      height: 34,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          GestureDetector(
            onTap: () => widget.controller.setHiResOnly(!hiResOnly),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                gradient: hiResOnly
                    ? const LinearGradient(
                        colors: [
                          NeodymColors.hiResGold,
                          Color(0xFFFF9F1C),
                        ],
                      )
                    : null,
                color: hiResOnly
                    ? null
                    : NeodymColors.hiResGold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: NeodymColors.hiResGold.withValues(
                    alpha: hiResOnly ? 0.9 : 0.45,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 13,
                    color: hiResOnly
                        ? NeodymColors.voidBlack
                        : NeodymColors.hiResGold,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    l10n.filterHiResLossless,
                    style: TextStyle(
                      color: hiResOnly
                          ? NeodymColors.voidBlack
                          : NeodymColors.hiResGold,
                      fontSize: 11.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          for (final fmt in _formats) ...[
            GestureDetector(
              onTap: () => widget.controller.setSelectedFormat(fmt),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: widget.controller.selectedFormat == fmt
                      ? palette.primary.withValues(alpha: 0.2)
                      : palette.surface.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: widget.controller.selectedFormat == fmt
                        ? palette.primary
                        : palette.borderSubtle,
                  ),
                ),
                child: Center(
                  child: Text(
                    fmt ?? l10n.filterAll,
                    style: TextStyle(
                      color: widget.controller.selectedFormat == fmt
                          ? palette.primary
                          : palette.textSecondary,
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
          ],
        ],
      ),
    );
  }

  Widget _buildDownloadedOfflineSubTab() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final offline = widget.controller.offlineDownloads;

    if (offline.isEmpty) {
      return _buildEmptyState(
        icon: Icons.offline_pin_outlined,
        title: l10n.offlineDownloadsTitle,
        subtitle: l10n.noOfflineDownloadsHint,
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.songCountLabel(offline.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlassContainer(
                borderRadius: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                onTap: () => _playWithFeedback(
                  offline,
                  shuffle: true,
                  sourceName: l10n.offlineDownloadsTitle,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shuffle_rounded,
                      size: 15,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.shuffleAll,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: _kScrollBottomPadding),
            itemExtent: 72.0,
            itemCount: offline.length,
            itemBuilder: (context, index) {
              final track = offline[index];
              return TrackTile(
                track: track,
                controller: widget.controller,
                onTap: () => _playWithFeedback(
                  offline,
                  initialIndex: index,
                  sourceName: l10n.offlineDownloadsTitle,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDeviceTrackListBody({
    required AppLocalizations l10n,
    required NeodymPalette palette,
    required List<NeodymTrack> songs,
    required bool showArtistCard,
    bool isOnlineList = false,
  }) {
    if (songs.isEmpty) {
      return _buildEmptyState(
        icon: Icons.music_off_rounded,
        title: l10n.noSongsFoundTitle,
        subtitle: !isOnlineList && widget.controller.hiResOnly
            ? l10n.noHiResFoundSubtitle
            : l10n.noSongsFoundSubtitle,
      );
    }

    return Column(
      children: [
        if (showArtistCard)
          ListenableBuilder(
            listenable: widget.controller.playerPrefs,
            builder: (context, _) {
              final query = widget.controller.searchQuery.trim().toLowerCase();
              if (query.isEmpty ||
                  !widget.controller.playerPrefs.showArtistDescription) {
                return const SizedBox.shrink();
              }

              // Online Search: prioritize official YouTube Music Artist matches
              final onlineArtists = isOnlineList
                  ? widget.controller.onlineArtistSearchResults
                  : const <OnlineCatalogItem>[];
              if (onlineArtists.isNotEmpty) {
                final topArtist = onlineArtists.first;
                final isId =
                    Localizations.localeOf(context).languageCode == 'id';
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: LiquidGlassContainer(
                    borderRadius: 18,
                    padding: const EdgeInsets.all(12),
                    highlighted: true,
                    onTap: () => _openArtist(
                      topArtist.title,
                      browseId: topArtist.id,
                      avatarUrl: topArtist.artworkUrl,
                    ),
                    child: Row(
                      children: [
                        NeodymArtwork(
                          id: topArtist.id.hashCode.abs(),
                          artworkUrl: topArtist.artworkUrl,
                          size: 48,
                          borderRadius: 24,
                          icon: Icons.person_rounded,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isId ? 'ARTIS' : 'ARTIST',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.3,
                                ),
                              ),
                              Text(
                                topArtist.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (topArtist.subtitle.isNotEmpty)
                                Text(
                                  topArtist.subtitle,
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
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.primary,
                        ),
                      ],
                    ),
                  ),
                );
              }

              final artistTracks = songs
                  .where(
                    (t) =>
                        t.artist.trim().isNotEmpty &&
                        t.artist.toLowerCase().contains(query),
                  )
                  .toList(growable: false);
              if (artistTracks.isEmpty) return const SizedBox.shrink();

              final lead = artistTracks.first;
              final albumCount = artistTracks
                  .map((t) => t.album.trim())
                  .where((a) => a.isNotEmpty)
                  .toSet()
                  .length;
              final hasHiRes = artistTracks.any((t) => t.isHiRes);
              final metaParts = <String>[
                l10n.songCountLabel(artistTracks.length),
                if (albumCount > 0) '$albumCount ${l10n.tabAlbums}',
                if (hasHiRes) 'Hi-Res',
              ];

              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: LiquidGlassContainer(
                  borderRadius: 18,
                  padding: const EdgeInsets.all(12),
                  highlighted: true,
                  onTap: () => _openArtist(
                    lead.artist,
                    avatarUrl: lead.artworkUrl,
                  ),
                  child: Row(
                    children: [
                      NeodymArtwork(
                        id: lead.id,
                        artworkUrl: lead.artworkUrl,
                        localArtworkPath: lead.localArtworkPath,
                        size: 46,
                        borderRadius: 23,
                        icon: Icons.person_rounded,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lead.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              metaParts.join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _playWithFeedback(
                          artistTracks,
                          sourceName: lead.artist,
                        ),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: palette.primaryGradient,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: palette.onPrimary,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.songCountLabel(songs.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlassContainer(
                borderRadius: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                onTap: () => _playWithFeedback(
                  songs,
                  shuffle: true,
                  sourceName: isOnlineList
                      ? l10n.searchTabOnline
                      : l10n.tabSongs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shuffle_rounded,
                      size: 15,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.shuffleAll,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (isOnlineList &&
                  widget.controller.searchQuery.trim().isNotEmpty &&
                  notification.metrics.pixels >=
                      notification.metrics.maxScrollExtent - 320) {
                widget.controller.loadMoreOnlineSearch();
              }
              return false;
            },
            child: RefreshIndicator(
              color: palette.primary,
              onRefresh: isOnlineList
                  ? () async {
                      final q = widget.controller.searchQuery.trim();
                      if (q.isNotEmpty) {
                        await widget.controller.submitOnlineSearch(q);
                      } else {
                        await widget.controller.selectMood(
                          widget.controller.selectedMood,
                          forceRefresh: true,
                        );
                      }
                    }
                  : widget.controller.scanLibrary,
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: _kScrollBottomPadding),
                itemExtent: 72.0,
                itemCount: songs.length +
                    (isOnlineList && widget.controller.isLoadingMoreSearch
                        ? 1
                        : 0),
                itemBuilder: (context, index) {
                  if (index >= songs.length) {
                    return Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: palette.primary,
                        ),
                      ),
                    );
                  }
                  final track = songs[index];
                  final useSearchAutoMix =
                      isOnlineList &&
                      widget.controller.searchQuery.trim().isNotEmpty;
                  return TrackTile(
                    track: track,
                    controller: widget.controller,
                    onTap: () => useSearchAutoMix
                        ? _playSearchTrackWithFeedback(track)
                        : _playWithFeedback(
                            songs,
                            initialIndex: index,
                            sourceName: isOnlineList
                                ? l10n.searchTabOnline
                                : l10n.tabSongs,
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildArtistsSubTab() {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final subscribed = widget.controller.subscribedArtists;

    // Also group local device artists
    final localCounts = <String, (NeodymTrack, int)>{};
    for (final s in widget.controller.libraryDeviceSongs) {
      final name = s.artist.trim();
      if (name.isEmpty || name.toLowerCase() == 'unknown artist') continue;
      final prev = localCounts[name];
      localCounts[name] = prev == null ? (s, 1) : (prev.$1, prev.$2 + 1);
    }
    final localArtists = localCounts.entries.toList()
      ..sort((a, b) => b.value.$2.compareTo(a.value.$2));

    if (subscribed.isEmpty && localArtists.isEmpty) {
      return _buildEmptyState(
        icon: Icons.person_search_rounded,
        title: isId ? 'Belum Ada Artis' : 'No Artists Yet',
        subtitle: isId
            ? 'Tekan Subscribe pada halaman artis favoritmu agar muncul di sini dan Panggilan cepat.'
            : 'Tap Subscribe on any artist page to follow them here and in Speed dial.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, _kScrollBottomPadding),
      children: [
        if (subscribed.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Text(
              isId ? 'ARTIS DISUBSCRIBE' : 'SUBSCRIBED ARTISTS',
              style: TextStyle(
                color: palette.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ),
          for (final artist in subscribed)
            LiquidGlassContainer(
              margin: const EdgeInsets.only(bottom: 10),
              borderRadius: 18,
              padding: const EdgeInsets.all(11),
              onTap: () => _openArtist(
                artist.name,
                browseId: artist.browseId.startsWith('UC')
                    ? artist.browseId
                    : null,
                avatarUrl: artist.avatarUrl,
              ),
              child: Row(
                children: [
                  NeodymArtwork(
                    id: artist.browseId.hashCode.abs(),
                    artworkUrl: artist.avatarUrl,
                    size: 48,
                    borderRadius: 24,
                    icon: Icons.person_rounded,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          artist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (artist.subscriberCountText != null &&
                            artist.subscriberCountText!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            artist.subscriberCountText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: palette.textMuted),
                ],
              ),
            ),
        ],
        if (localArtists.isNotEmpty) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(4, subscribed.isNotEmpty ? 12 : 2, 4, 8),
            child: Text(
              isId ? 'ARTIS PERANGKAT' : 'DEVICE ARTISTS',
              style: TextStyle(
                color: palette.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ),
          for (final entry in localArtists)
            LiquidGlassContainer(
              margin: const EdgeInsets.only(bottom: 10),
              borderRadius: 18,
              padding: const EdgeInsets.all(11),
              onTap: () => _openArtist(
                entry.key,
                avatarUrl: entry.value.$1.artworkUrl,
              ),
              child: Row(
                children: [
                  NeodymArtwork(
                    id: entry.value.$1.id,
                    artworkUrl: entry.value.$1.artworkUrl,
                    localArtworkPath: entry.value.$1.localArtworkPath,
                    size: 46,
                    borderRadius: 23,
                    icon: Icons.person_rounded,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.songCountLabel(entry.value.$2),
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: palette.textMuted),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildAlbumsSubTab() {
    final l10n = context.l10n;
    final albums = widget.controller.libraryDeviceAlbums;
    if (albums.isEmpty) {
      return _buildEmptyState(
        icon: Icons.album_outlined,
        title: l10n.noAlbumsTitle,
        subtitle: l10n.noAlbumsSubtitle,
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, _kScrollBottomPadding),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.77,
      ),
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return _AlbumCard(
          album: album,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CollectionDetailScreen.album(
                  controller: widget.controller,
                  album: album,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFoldersSubTab() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final folders = widget.controller.libraryDeviceFolders;
    if (folders.isEmpty) {
      return _buildEmptyState(
        icon: Icons.folder_off_rounded,
        title: l10n.noFoldersTitle,
        subtitle: l10n.noFoldersSubtitle,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, _kScrollBottomPadding),
      itemCount: folders.length,
      itemBuilder: (context, index) {
        final folder = folders[index];
        return LiquidGlassContainer(
          margin: const EdgeInsets.only(bottom: 10),
          borderRadius: 18,
          padding: const EdgeInsets.all(12),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CollectionDetailScreen.folder(
                  controller: widget.controller,
                  folder: folder,
                ),
              ),
            );
          },
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: palette.primary.withValues(alpha: 0.14),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: Icon(
                  Icons.folder_rounded,
                  color: palette.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      folder.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${l10n.songCountLabel(folder.tracks.length)}${folder.hiResCount > 0 ? l10n.folderHiResSuffix(folder.hiResCount) : ""}',
                      style: TextStyle(
                        color: folder.hiResCount > 0
                            ? NeodymColors.hiResGold
                            : palette.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.textMuted),
            ],
          ),
        );
      },
    );
  }

  // ---- TAB 2: PLAYLISTS (UNLIMITED + DRAG-AND-DROP) ----

  Widget _buildPlaylistsTab() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final playlists = widget.controller.allPlaylists;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, _kScrollBottomPadding),
      children: [
        LiquidGlassContainer(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          highlighted: true,
          onTap: () => showCreatePlaylistDialog(context, widget.controller),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: palette.primaryGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.add_rounded,
                  color: palette.onPrimary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.createNewPlaylist,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.createPlaylistSubtitle,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.primary),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LiquidGlassContainer(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          onTap: _openImportPlaylistScreen,
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF1DB954).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF1DB954).withValues(alpha: 0.5),
                  ),
                ),
                child: const Icon(
                  Icons.cloud_download_rounded,
                  color: Color(0xFF1DB954),
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.importPlaylistBannerTitle,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.importPlaylistBannerSubtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.8,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.textMuted),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final playlist in playlists)
          _PlaylistCard(
            playlist: playlist,
            displayName: _localizedPlaylistName(l10n, playlist),
            onTap: () => _openPlaylist(playlist.id),
            onDelete: playlist.canReorder
                ? () => widget.controller.deleteCustomPlaylist(playlist.id)
                : null,
          ),
      ],
    );
  }

  // ---- TAB 3: CLEAN 4-CATEGORY SETTINGS ----

  Widget _buildSettingsTab() {
    final l10n = context.l10n;
    final themeController = NeodymThemeScope.of(context);
    final cache = widget.controller.storageCacheService;
    final settings = themeController.settings;
    final palette = themeController.palette;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, _kScrollBottomPadding),
      children: [
        // 1. APPEARANCE & PERFORMANCE
        _SettingsCategoryHeader(title: l10n.settingsCatAppearancePerf),

        _SettingsMenuTile(
          icon: Icons.palette_rounded,
          accent: palette.secondary,
          title: l10n.themeAndAppearanceTitle,
          subtitle:
              '${settings.uiStyle.label} • ${settings.activeColorLabel}${settings.customWallpaperPath != null && settings.customWallpaperPath!.isNotEmpty ? ' • Wallpaper' : ''}',
          onTap: _openThemeScreen,
        ),
        const SizedBox(height: 10),

        // Dynamic Island Player Toggle (Default ON)
        LiquidGlassContainer(
          borderRadius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          highlighted: settings.dynamicIslandEnabled,
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: palette.primary.withValues(alpha: 0.15),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: Icon(
                  Icons.blur_circular_rounded,
                  color: palette.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.dynamicIslandTitle,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.dynamicIslandSubtitle,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.8,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: settings.dynamicIslandEnabled,
                onChanged: themeController.setDynamicIslandEnabled,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Glass Blur Effect Toggle (shown only in Liquid Glass style to avoid UI conflict)
        if (settings.uiStyle == NeodymUiStyle.liquidGlass) ...[
          LiquidGlassContainer(
            borderRadius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    color: palette.primary.withValues(alpha: 0.15),
                    border: Border.all(
                      color: palette.primary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(
                    Icons.blur_on_rounded,
                    color: palette.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.glassBlurEffectTitle,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.glassBlurEffectSubtitle,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11.8,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: settings.glassBlurEnabled,
                  onChanged: themeController.setGlassBlurEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // High Refresh Rate (120fps) Toggle
        ListenableBuilder(
          listenable: widget.displayModeService,
          builder: (context, _) {
            final dm = widget.displayModeService;
            final isHigh = dm.highRefreshRateEnabled;
            return LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              highlighted: isHigh,
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      color: palette.primary.withValues(alpha: 0.16),
                      border: Border.all(
                        color: palette.primary.withValues(alpha: 0.42),
                      ),
                    ),
                    child: Icon(
                      Icons.speed_rounded,
                      color: palette.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.highRefreshRateTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: (isHigh
                                        ? NeodymColors.mintGlow
                                        : palette.textMuted)
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: (isHigh
                                          ? NeodymColors.mintGlow
                                          : palette.textMuted)
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                dm.statusLabel,
                                style: TextStyle(
                                  color: isHigh
                                      ? NeodymColors.mintGlow
                                      : palette.textSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isHigh
                                    ? l10n.ultraSmoothAnimations
                                    : l10n.powerSavingMode,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textMuted,
                                  fontSize: 11.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isHigh,
                    onChanged: dm.setHighRefreshRateEnabled,
                  ),
                ],
              ),
            );
          },
        ),

        // 2. AUDIO & HI-RES (PLAYER & AUDIO)
        const SizedBox(height: 22),
        _SettingsCategoryHeader(title: l10n.settingsCatAudioHiRes),
        _SettingsMenuTile(
          icon: Icons.graphic_eq_rounded,
          accent: palette.primary,
          title: l10n.playerAndAudioTitle,
          subtitle: l10n.playerAndAudioSubtitle,
          onTap: _openPlayerAudioScreen,
        ),
        const SizedBox(height: 10),
        LiquidGlassContainer(
          borderRadius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          highlighted: settings.hiResDirectMode,
          borderColor: settings.hiResDirectMode
              ? NeodymColors.hiResGold.withValues(alpha: 0.7)
              : null,
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: NeodymColors.hiResGold.withValues(alpha: 0.16),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: NeodymColors.hiResGold,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.hiResDirectOutputMode,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      settings.hiResDirectMode
                          ? l10n.hiResDirectActiveShort
                          : l10n.hiResDirectInactiveShort,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.8,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: settings.hiResDirectMode,
                onChanged: themeController.setHiResDirectMode,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SettingsMenuTile(
          icon: Icons.equalizer_rounded,
          accent: palette.primary,
          title: l10n.equalizerAndEffectsTitle,
          subtitle: settings.hiResDirectMode
              ? l10n.equalizerLockedSubtitle
              : l10n.equalizerActiveSubtitle(settings.eqPreset.label),
          onTap: _openEqualizerScreen,
        ),

        // 3. CONTENT & REGIONAL + AI LYRICS + SOCIAL SYNC
        const SizedBox(height: 22),
        _SettingsCategoryHeader(title: l10n.settingsCatSocial),
        _SettingsMenuTile(
          icon: Icons.public_rounded,
          accent: palette.primary,
          title: l10n.contentSettingsTitle,
          subtitle: l10n.contentSettingsSubtitle,
          onTap: _openContentScreen,
        ),
        const SizedBox(height: 10),
        ListenableBuilder(
          listenable: widget.controller.playerPrefs,
          builder: (context, _) {
            final isId = Localizations.localeOf(context).languageCode == 'id';
            final prefs = widget.controller.playerPrefs;
            return _SettingsMenuTile(
              icon: Icons.translate_rounded,
              accent: palette.secondary,
              title: isId ? 'Terjemahan lirik AI' : 'AI lyrics translation',
              subtitle: prefs.aiLyricsTranslationEnabled
                  ? (isId
                        ? 'Aktif • Bahasa target (${prefs.aiLyricsTargetLanguage.toUpperCase()})'
                        : 'Enabled • Target (${prefs.aiLyricsTargetLanguage.toUpperCase()})')
                  : (isId
                        ? 'Terjemahkan lirik tersinkronisasi secara real-time'
                        : 'Translate synced lyrics live while playing'),
              onTap: _openLyricsTranslationScreen,
            );
          },
        ),
        const SizedBox(height: 10),
        ListenableBuilder(
          listenable: widget.controller.listenTogetherService,
          builder: (context, _) {
            final lt = widget.controller.listenTogetherService;
            final ltSub = lt.status == ListenTogetherStatus.connected
                ? '${l10n.ltStatusConnected} • ${lt.sessionCode}'
                : l10n.listenTogetherMenuSubtitle;
            return _SettingsMenuTile(
              icon: Icons.groups_rounded,
              accent: palette.secondary,
              title: l10n.listenTogetherTitle,
              subtitle: ltSub,
              onTap: _openListenTogetherScreen,
            );
          },
        ),

        // 4. ANDROID AUTO
        const SizedBox(height: 22),
        const _SettingsCategoryHeader(title: 'ANDROID AUTO'),
        _SettingsMenuTile(
          icon: Icons.directions_car_filled_rounded,
          accent: palette.primary,
          title: 'Android Auto',
          subtitle: Localizations.localeOf(context).languageCode == 'id'
              ? 'Atur tampilan antrean & navigasi di layar mobil'
              : 'Configure car display queues & quick browsing',
          onTap: _openAndroidAutoScreen,
        ),

        // 5. PRIVACY & SECURITY
        const SizedBox(height: 22),
        _SettingsCategoryHeader(
          title: Localizations.localeOf(context).languageCode == 'id'
              ? 'PRIVASI & KEAMANAN'
              : 'PRIVACY & SECURITY',
        ),
        ListenableBuilder(
          listenable: widget.controller.playerPrefs,
          builder: (context, _) {
            final isId = Localizations.localeOf(context).languageCode == 'id';
            final prefs = widget.controller.playerPrefs;
            final flags = <String>[
              if (prefs.pauseListenHistory)
                (isId ? 'Riwayat dijeda' : 'History paused'),
              if (prefs.disableScreenshots)
                (isId ? 'Tangkapan layar dikunci' : 'Screenshots blocked'),
            ];
            return _SettingsMenuTile(
              icon: Icons.shield_outlined,
              accent: NeodymColors.mintGlow,
              title: isId ? 'Privasi' : 'Privacy',
              subtitle: flags.isNotEmpty
                  ? flags.join(' • ')
                  : (isId
                        ? 'Riwayat mendengarkan, pencarian & tangkapan layar'
                        : 'Listening history, search history & screenshots'),
              onTap: _openPrivacyScreen,
            );
          },
        ),

        // 6. STORAGE, CACHE & BACKUP
        const SizedBox(height: 22),
        _SettingsCategoryHeader(title: l10n.settingsCatStorageCache),
        _SettingsMenuTile(
          icon: Icons.storage_rounded,
          accent: NeodymColors.mintGlow,
          title: l10n.storageAndCacheTitle,
          subtitle: l10n.storageCacheSummary(
            StorageCacheService.formatBytes(cache.totalCacheBytes),
            widget.controller.offlineDownloads.length,
          ),
          onTap: _openStorageScreen,
        ),
        const SizedBox(height: 10),
        _SettingsMenuTile(
          icon: Icons.backup_rounded,
          accent: palette.primary,
          title: l10n.backupAndRestoreTitle,
          subtitle: l10n.backupAndRestoreSubtitle,
          onTap: _openBackupRestoreScreen,
        ),

        // 7. ABOUT NEODYM & SUPPORTED LINKS
        const SizedBox(height: 22),
        _SettingsCategoryHeader(title: l10n.settingsCatAboutNeodym),
        _SettingsMenuTile(
          icon: Icons.add_link_rounded,
          accent: palette.secondary,
          title: Localizations.localeOf(context).languageCode == 'id'
              ? 'Buka link yang didukung'
              : 'Open supported links',
          subtitle: Localizations.localeOf(context).languageCode == 'id'
              ? 'YouTube Music, Spotify, Apple Music, Deezer & SoundCloud'
              : 'YouTube Music, Spotify, Apple Music, Deezer & SoundCloud',
          onTap: _openSupportedLinks,
        ),
        const SizedBox(height: 10),
        _SettingsMenuTile(
          icon: Icons.info_outline_rounded,
          accent: palette.primary,
          title: l10n.aboutNeodymTitle,
          subtitle: l10n.aboutCreatedByShort(
            AboutNeodymScreen.fallbackVersion,
            AboutNeodymScreen.creatorName,
          ),
          onTap: _openAboutScreen,
        ),
      ],
    );
  }

  // ---- 5-MODE POLYMORPHIC BOTTOM NAVIGATION BAR ----

  Widget _buildLiquidGlassBottomNav() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final style = palette.uiStyle;
    final items = [
      (Icons.home_rounded, l10n.navHome),
      (Icons.search_rounded, l10n.navSearch),
      (Icons.library_music_rounded, l10n.navLibrary),
      (Icons.tune_rounded, l10n.navSettings),
    ];

    switch (style) {
      // 1. NEODYM STUDIO: Full-width docked edge-to-edge console with glowing top indicator bar
      case NeodymUiStyle.ytMusicModern:
        return Container(
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(
              top: BorderSide(color: palette.borderSubtle, width: 0.9),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _navIndex = i),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 7, top: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            height: 3,
                            width: _navIndex == i ? 24 : 0,
                            margin: const EdgeInsets.only(bottom: 5),
                            decoration: BoxDecoration(
                              color: palette.primary,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Icon(
                            items[i].$1,
                            size: 21,
                            color: _navIndex == i
                                ? palette.primary
                                : palette.textSecondary,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _navIndex == i
                                  ? palette.primary
                                  : palette.textSecondary,
                              fontSize: 10.4,
                              fontWeight: _navIndex == i
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

      // 2. LIQUID GLASS: Floating Stadium Capsule Pill (999px) with gradient active capsule
      case NeodymUiStyle.liquidGlass:
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: LiquidGlassContainer(
            borderRadius: 999,
            adaptRadiusToStyle: false,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            enableBlur: true,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _navIndex = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          gradient: _navIndex == i
                              ? palette.primaryGradient
                              : null,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              items[i].$1,
                              size: 20,
                              color: _navIndex == i
                                  ? palette.onPrimary
                                  : palette.textSecondary,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[i].$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _navIndex == i
                                    ? palette.onPrimary
                                    : palette.textSecondary,
                                fontSize: 10.4,
                                fontWeight: _navIndex == i
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

      // 3. AMOLED PURE BLACK: Pitch-black floating Neon HUD Dock with crisp neon-framed active tab
      case NeodymUiStyle.amoledPureBlack:
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: palette.primary.withValues(alpha: 0.72),
                width: 1.3,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.primary.withValues(alpha: 0.16),
                  blurRadius: 14,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _navIndex = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: _navIndex == i
                              ? palette.primary.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _navIndex == i
                                ? palette.primary
                                : Colors.transparent,
                            width: 1.1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              items[i].$1,
                              size: 20,
                              color: _navIndex == i
                                  ? palette.primary
                                  : palette.textMuted,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[i].$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _navIndex == i
                                    ? palette.primary
                                    : palette.textMuted,
                                fontSize: 10.2,
                                letterSpacing: 0.4,
                                fontWeight: _navIndex == i
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

      // 4. MATERIAL TONAL: Docked M3 Tonal Navigation Sheet with classic M3 icon-pill indicator
      case NeodymUiStyle.materialTonal:
        return Container(
          decoration: BoxDecoration(
            color: Color.lerp(palette.surface, palette.primary, 0.14),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _navIndex = i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: _navIndex == i ? 54 : 32,
                          height: 26,
                          decoration: BoxDecoration(
                            color: _navIndex == i
                                ? palette.primary.withValues(alpha: 0.28)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Center(
                            child: Icon(
                              items[i].$1,
                              size: 20,
                              color: _navIndex == i
                                  ? palette.primary
                                  : palette.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _navIndex == i
                                ? palette.textPrimary
                                : palette.textSecondary,
                            fontSize: 10.5,
                            fontWeight: _navIndex == i
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );

      // 5. CLEAN MINIMALIST: Flat architectural bar with crisp 1.2px top rule & solid bottom underline
      case NeodymUiStyle.cleanMinimalist:
        return Container(
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(
              top: BorderSide(color: palette.borderSubtle, width: 1.2),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _navIndex = i),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 7, bottom: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            items[i].$1,
                            size: 20,
                            color: _navIndex == i
                                ? palette.textPrimary
                                : palette.textMuted,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _navIndex == i
                                  ? palette.textPrimary
                                  : palette.textMuted,
                              fontSize: 10.2,
                              fontWeight: _navIndex == i
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 2.5,
                            width: _navIndex == i ? 28 : 0,
                            color: palette.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
    }
  }

  Widget _buildCompactPermissionBanner() {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final permanentlyDenied =
        widget.controller.permissionState ==
        AudioPermissionState.permanentlyDenied;

    return LiquidGlassContainer(
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      highlighted: true,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: palette.primaryGradient,
            ),
            child: Icon(
              Icons.library_music_rounded,
              color: palette.onPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.permissionTitle,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.allowAudioAccess,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11.8,
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: permanentlyDenied
                ? widget.controller.openSettings
                : widget.controller.requestPermissionAndScan,
            style: FilledButton.styleFrom(
              backgroundColor: palette.primary,
              foregroundColor: palette.onPrimary,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              permanentlyDenied ? l10n.open : l10n.allowAudioAccess.split(' ').first,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiquidGlassContainer(
              width: 64,
              height: 64,
              borderRadius: 32,
              child: Center(
                child: Icon(icon, size: 28, color: palette.primary),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12.8,
                height: 1.5,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action,
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsCategoryHeader extends StatelessWidget {
  const _SettingsCategoryHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          color: palette.primary,
          fontSize: 11.2,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.7,
        ),
      ),
    );
  }
}

class _ContinueListeningCard extends StatelessWidget {
  const _ContinueListeningCard({
    required this.track,
    required this.onTap,
  });

  final NeodymTrack track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final isLiquidGlass = palette.uiStyle == NeodymUiStyle.liquidGlass;

    if (!isLiquidGlass) {
      return GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 132,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NeodymArtwork(
                id: track.id,
                artworkUrl: track.artworkUrl,
                localArtworkPath: track.localArtworkPath,
                size: 132,
                borderRadius: palette.geometry.artworkRadius,
              ),
              const SizedBox(height: 8),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                track.artist,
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

    return LiquidGlassContainer(
      width: 132,
      borderRadius: 18,
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: NeodymArtwork(
              id: track.id,
              artworkUrl: track.artworkUrl,
              localArtworkPath: track.localArtworkPath,
              size: 92,
              borderRadius: 14,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 12.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// YouTube Music-style 3-column square cover Speed Dial tile.
class _SpeedDialSquareTile extends StatelessWidget {
  const _SpeedDialSquareTile({
    required this.track,
    required this.isActive,
    required this.onTap,
  });

  final NeodymTrack track;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = constraints.biggest.shortestSide;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NeodymArtwork(
                        id: track.id,
                        artworkUrl: track.artworkUrl,
                        localArtworkPath: track.localArtworkPath,
                        size: side,
                        borderRadius: 14,
                      ),
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isActive
                                ? palette.primary.withValues(alpha: 0.9)
                                : Colors.black.withValues(alpha: 0.65),
                          ),
                          child: Icon(
                            isActive
                                ? Icons.graphic_eq_rounded
                                : Icons.play_arrow_rounded,
                            color: isActive ? palette.onPrimary : Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              if (isActive) ...[
                Icon(
                  Icons.play_arrow_rounded,
                  size: 13,
                  color: palette.primary,
                ),
                const SizedBox(width: 2),
              ],
              Expanded(
                child: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isActive ? palette.primary : palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Circular Artist tile inside Speed Dial (`Panggilan cepat`) matching Video 2
/// (`Billie Eilish`, `The Weeknd >`) that navigates directly to Artist Profile.
class _SpeedDialArtistTile extends StatelessWidget {
  const _SpeedDialArtistTile({
    required this.name,
    this.avatarUrl,
    required this.onTap,
  });

  final String name;
  final String? avatarUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = constraints.biggest.shortestSide;
                return Center(
                  child: NeodymArtwork(
                    id: name.hashCode.abs(),
                    artworkUrl: avatarUrl,
                    size: side,
                    borderRadius: side / 2,
                    icon: Icons.person_rounded,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 14,
                color: palette.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmartShortcutCard extends StatelessWidget {
  const _SmartShortcutCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.countLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String countLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 18,
      padding: const EdgeInsets.all(11),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: accent.withValues(alpha: 0.18),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            countLabel,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 10.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final isLiquidGlass = palette.uiStyle == NeodymUiStyle.liquidGlass;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            isLiquidGlass
                ? TextButton.icon(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: palette.primary,
                    ),
                    icon: actionIcon != null
                        ? Icon(actionIcon, size: 15)
                        : const SizedBox.shrink(),
                    label: Text(
                      actionLabel!,
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : OutlinedButton(
                    onPressed: onAction,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: palette.textPrimary,
                      side: BorderSide(color: palette.borderSubtle, width: 1),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      actionLabel!,
                      style: const TextStyle(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
        ],
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  const _SettingsMenuTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: accent.withValues(alpha: 0.16),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          Icon(Icons.chevron_right_rounded, color: palette.textMuted),
        ],
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({
    required this.album,
    required this.onTap,
  });

  final NeodymAlbum album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 22,
      padding: const EdgeInsets.all(11),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = constraints.biggest.shortestSide;
                return Stack(
                  children: [
                    Center(
                      child: NeodymArtwork(
                        id: album.artworkSongId,
                        size: side,
                        borderRadius: 16,
                        icon: Icons.album_rounded,
                      ),
                    ),
                    if (album.hasHiRes)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: NeodymColors.hiResGold.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                          child: const Text(
                            'HI-RES',
                            style: TextStyle(
                              color: NeodymColors.hiResGold,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 9),
          Text(
            album.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13.8,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            album.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            l10n.trackCountLabel(album.tracks.length),
            style: TextStyle(
              color: palette.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({
    required this.playlist,
    required this.displayName,
    required this.onTap,
    this.onDelete,
  });

  final NeodymPlaylist playlist;
  final String displayName;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isLiked = playlist.id == 'smart_liked';

    final typeLabel = playlist.isSmart
        ? l10n.smartListLabel
        : (playlist.isSystem
              ? l10n.devicePlaylistLabel
              : l10n.dragAndDropLabel);

    return LiquidGlassContainer(
      margin: const EdgeInsets.only(bottom: 10),
      borderRadius: 20,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          if (playlist.coverSongId != null)
            NeodymArtwork(
              id: playlist.coverSongId!,
              artworkUrl: playlist.coverArtworkUrl,
              size: 52,
              borderRadius: 14,
              icon: Icons.queue_music_rounded,
            )
          else
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: isLiked
                    ? const LinearGradient(
                        colors: [
                          NeodymColors.plasmaMagenta,
                          NeodymColors.electricViolet,
                        ],
                      )
                    : palette.primaryGradient,
              ),
              child: Icon(
                isLiked ? Icons.favorite_rounded : Icons.queue_music_rounded,
                color: Colors.white,
                size: 25,
              ),
            ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${l10n.songCountLabel(playlist.tracks.length)} • $typeLabel',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: l10n.deletePlaylistTooltip,
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: palette.textMuted,
              ),
            ),
          Icon(Icons.chevron_right_rounded, color: palette.textMuted),
        ],
      ),
    );
  }
}

/// Reserves top vertical space for the floating [NeodymDynamicIsland] capsule
/// only when Dynamic Island is enabled AND a track is currently loaded,
/// ensuring the Home header never collides with the pill on compact screens.
class _DynamicIslandTopClearance extends StatelessWidget {
  const _DynamicIslandTopClearance({required this.controller});

  final NeodymController controller;

  @override
  Widget build(BuildContext context) {
    final themeController = NeodymThemeScope.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: themeController.dynamicIslandNotifier,
      builder: (context, enabled, _) {
        if (!enabled) return const SizedBox.shrink();
        return StreamBuilder<NeodymTrack?>(
          stream: controller.audioHandler.currentTrackStream,
          initialData: controller.audioHandler.currentTrack,
          builder: (context, snap) {
            final hasTrack = snap.data != null;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: hasTrack ? 42.0 : 0.0,
            );
          },
        );
      },
    );
  }
}

/// Compact YouTube Music-style single row inside the 4-rows-per-column
/// horizontal Quick Picks carousel (48x48 cover, title, artist, and `⋮` menu).
class _YtmQuickPickRow extends StatelessWidget {
  const _YtmQuickPickRow({
    required this.track,
    required this.controller,
    required this.onTap,
    this.onOpenArtist,
  });

  final NeodymTrack track;
  final NeodymController controller;
  final VoidCallback onTap;
  final VoidCallback? onOpenArtist;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isLiquidGlass = palette.uiStyle == NeodymUiStyle.liquidGlass;

    return StreamBuilder<NeodymTrack?>(
      stream: controller.audioHandler.currentTrackStream,
      initialData: controller.audioHandler.currentTrack,
      builder: (context, snapshot) {
        final isActive = snapshot.data?.id == track.id;
        return SizedBox(
          height: 68,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                decoration: BoxDecoration(
                  color: isActive
                      ? palette.primary.withValues(alpha: 0.11)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: !isLiquidGlass && !isActive
                      ? Border(
                          bottom: BorderSide(
                            color: palette.borderSubtle.withValues(alpha: 0.45),
                            width: 0.5,
                          ),
                        )
                      : null,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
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
                          borderRadius: palette.geometry.artworkRadius.clamp(
                            3.0,
                            14.0,
                          ),
                        ),
                        if (isActive)
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                palette.geometry.artworkRadius.clamp(3.0, 14.0),
                              ),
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
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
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
                              fontSize: 13.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              if (track.isExplicit) ...[
                                const ExplicitBadge(size: 13),
                                const SizedBox(width: 5),
                              ],
                              Expanded(
                                child: Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 11.8,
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
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 34,
                        height: 36,
                      ),
                      onPressed: () => SongOptionsSheet.show(
                        context,
                        controller,
                        track,
                        onNavigateToArtist: onOpenArtist,
                      ),
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 19,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Large square YouTube Music-style card for Trending & New Releases shelf.
class _TrendingReleaseCard extends StatelessWidget {
  const _TrendingReleaseCard({
    required this.track,
    required this.onTap,
  });

  final NeodymTrack track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                NeodymArtwork(
                  id: track.id,
                  artworkUrl: track.artworkUrl,
                  localArtworkPath: track.localArtworkPath,
                  size: 150,
                  borderRadius: palette.geometry.artworkRadius,
                  showGlow: false,
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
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
              ],
            ),
            const SizedBox(height: 8),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                if (track.isExplicit) ...[
                  const ExplicitBadge(size: 13),
                  const SizedBox(width: 4),
                ],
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
    );
  }
}

/// Square Album/Single/Playlist card for Home `New releases` & `SERUPA DENGAN`
/// shelves with `[E]` badge, circular `▶` quick-play button, and tap-to-open
/// [OnlineCollectionScreen].
class _HomeCatalogReleaseCard extends StatelessWidget {
  const _HomeCatalogReleaseCard({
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
        : (item.artistName ?? item.year ?? '');
    return GestureDetector(
      onTap: onTapCard,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                NeodymArtwork(
                  id: item.id.hashCode.abs(),
                  artworkUrl: item.artworkUrl,
                  size: 150,
                  borderRadius: palette.geometry.artworkRadius,
                  showGlow: false,
                  icon: Icons.album_rounded,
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
                fontSize: 13.4,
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
                    sub,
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
    );
  }
}

/// Canonical 36-item Moods & Genres catalog matching YouTube Music / Metrolist.
const List<(String, String)> kNeodymMoodGenresCatalog = <(String, String)>[
  ('Chill', 'chill lofi acoustic pop hits audio'),
  ('Commute', 'night drive commute chill synth pop audio'),
  ('Energize', 'energize workout electronic upbeat hits audio'),
  ('Feel good', 'feel good happy upbeat pop indie hits audio'),
  ('Focus', 'deep focus instrumental study piano music audio'),
  ('Gaming', 'gaming phonk edm bass trap mix audio'),
  ('Party', 'party dance club top hits music audio'),
  ('Romance', 'romantic love ballad acoustic songs audio'),
  ('Sad', 'sad emotional heartbreak songs playlist audio'),
  ('Sleep', 'calm sleep ambient piano rain music audio'),
  ('Workout', 'workout gym motivation hip hop edm audio'),
  ('African', 'afrobeats african pop top hits audio'),
  ('Arabic', 'arabic pop hits modern classics audio'),
  ('Blues', 'classic modern blues guitar soul audio'),
  ('Bollywood & Indian', 'bollywood indian top hits music audio'),
  ('Classical', 'classical orchestra piano masterpieces audio'),
  ('Country & Americana', 'country americana acoustic top hits audio'),
  ('Dance & electronic', 'dance electronic house edm hits audio'),
  ('Dangdut', 'dangdut koplo pop jawa terbaru hits audio'),
  ('Decades', '80s 90s 2000s greatest hits classics audio'),
  ('Family', 'family friendly disney acoustic songs audio'),
  ('Folk & acoustic', 'indie folk acoustic guitar chill songs audio'),
  ('Hip-hop', 'hip hop rap top viral hits audio'),
  ('Indie & alternative', 'indie alternative rock pop hits audio'),
  ('Indonesian Pop', 'pop indonesia terbaru viral hits audio'),
  ('Indonesian rock', 'rock indonesia band legendaris hits audio'),
  ('J-Pop', 'jpop anime city pop top hits audio'),
  ('Jazz', 'smooth jazz cafe instrumental lounge audio'),
  ('K-Pop', 'kpop top viral hits new releases audio'),
  ('Latin', 'latin reggaeton pop top hits audio'),
  ('Mandopop & cantopop', 'mandopop cantopop classic top hits audio'),
  ('Metal', 'heavy metal rock hits classics audio'),
  ('Pop', 'global top pop hits viral songs audio'),
  ('R&B & soul', 'rnb soul chill late night hits audio'),
  ('Reggae & caribbean', 'reggae caribbean chill roots hits audio'),
  ('Rock', 'classic modern rock anthems hits audio'),
  ('Soundtracks & musicals', 'movie soundtracks epic scores ost audio'),
  ('Thai', 'thai pop indie chill hits audio'),
];

/// Mixed item inside the 3x3 Speed Dial (`Panggilan cepat`) grid: either a
/// playable [NeodymTrack] or a circular clickable Artist shortcut.
class _SpeedDialEntry {
  const _SpeedDialEntry.track(NeodymTrack this.track)
    : artistName = null,
      artistBrowseId = null,
      avatarUrl = null;

  const _SpeedDialEntry.artist({
    required String this.artistName,
    this.artistBrowseId,
    this.avatarUrl,
  }) : track = null;

  final NeodymTrack? track;
  final String? artistName;
  final String? artistBrowseId;
  final String? avatarUrl;

  bool get isArtist => artistName != null;
}

/// Paginated 3x3 Speed Dial (`Panggilan cepat`) shelf with mixed Track + Artist
/// tiles, interactive 5-pip Random Dice tile in slot #9 (page 1 bottom-right),
/// and animated dot indicator.
class _SpeedDialPaginatedShelf extends StatefulWidget {
  const _SpeedDialPaginatedShelf({
    required this.entries,
    required this.controller,
    required this.onTapTrack,
    required this.onTapArtist,
    required this.onTapDice,
  });

  final List<_SpeedDialEntry> entries;
  final NeodymController controller;
  final void Function(NeodymTrack track, int index) onTapTrack;
  final void Function(String name, String? browseId, String? avatarUrl)
  onTapArtist;
  final VoidCallback onTapDice;

  @override
  State<_SpeedDialPaginatedShelf> createState() =>
      _SpeedDialPaginatedShelfState();
}

class _SpeedDialPaginatedShelfState extends State<_SpeedDialPaginatedShelf> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final entries = widget.entries;
    if (entries.isEmpty) return const SizedBox.shrink();

    // Page 0 holds up to 8 entries + Dice tile; Pages 1 & 2 hold up to 9 each
    final pages = <List<_SpeedDialEntry?>>[];
    final p0 = <_SpeedDialEntry?>[...entries.take(8), null]; // null => Dice tile
    pages.add(p0);
    if (entries.length > 8) {
      pages.add(entries.skip(8).take(9).cast<_SpeedDialEntry?>().toList());
    }
    if (entries.length > 17) {
      pages.add(entries.skip(17).take(9).cast<_SpeedDialEntry?>().toList());
    }

    return StreamBuilder<NeodymTrack?>(
      stream: widget.controller.audioHandler.currentTrackStream,
      initialData: widget.controller.audioHandler.currentTrack,
      builder: (context, activeSnap) {
        final activeId = activeSnap.data?.id;
        return LayoutBuilder(
          builder: (context, constraints) {
            final tileSide = ((constraints.maxWidth - 32 - 20) / 3).clamp(
              70.0,
              112.0,
            );
            final rowsOnFirstPage = (p0.length / 3).ceil().clamp(1, 3);
            final rowHeight = tileSide + 24.0;
            final gridHeight =
                rowsOnFirstPage * rowHeight + (rowsOnFirstPage - 1) * 10.0 + 4.0;

            return Column(
              children: [
                SizedBox(
                  height: gridHeight,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: pages.length,
                    onPageChanged: (idx) => setState(() => _currentPage = idx),
                    itemBuilder: (context, pageIdx) {
                      final items = pages[pageIdx];
                      final baseOffset = pageIdx == 0
                          ? 0
                          : (8 + (pageIdx - 1) * 9);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                mainAxisExtent: rowHeight,
                              ),
                          itemCount: items.length,
                          itemBuilder: (context, i) {
                            final item = items[i];
                            if (item == null) {
                              return _SpeedDialDiceTile(
                                size: tileSide,
                                onTap: widget.onTapDice,
                              );
                            }
                            if (item.isArtist) {
                              return _SpeedDialArtistTile(
                                name: item.artistName!,
                                avatarUrl: item.avatarUrl,
                                onTap: () => widget.onTapArtist(
                                  item.artistName!,
                                  item.artistBrowseId,
                                  item.avatarUrl,
                                ),
                              );
                            }
                            final track = item.track!;
                            return _SpeedDialSquareTile(
                              track: track,
                              isActive: activeId == track.id,
                              onTap: () =>
                                  widget.onTapTrack(track, baseOffset + i),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
                if (pages.length > 1) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: _currentPage == i ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: _currentPage == i
                                ? palette.primary
                                : palette.textMuted.withValues(alpha: 0.4),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

/// Iconic 5-pip Random Dice tile docked in Speed Dial slot #9 (bottom-right).
class _SpeedDialDiceTile extends StatelessWidget {
  const _SpeedDialDiceTile({
    required this.size,
    required this.onTap,
  });

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final bg = Color.lerp(palette.surface, palette.primary, 0.34)!;
    final pipColor = palette.primary.computeLuminance() > 0.35
        ? palette.primary
        : Colors.white;

    Widget pip() => Container(
      width: (size * 0.13).clamp(8.0, 14.0),
      height: (size * 0.13).clamp(8.0, 14.0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: pipColor,
      ),
    );

    return Tooltip(
      message: isId ? 'Putar Acak' : 'Random Mix',
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.4),
                  ),
                ),
                padding: EdgeInsets.all((size * 0.18).clamp(12.0, 20.0)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [pip(), pip()],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [pip()],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [pip(), pip()],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              isId ? 'Acak' : 'Shuffle',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Entry inside `_TwoRowHorizontalCards` (`Lanjut dengarkan`): either a recently
/// played track card or a circular Artist Summary card (`Bruno Mars • 3 lagu`).
class _ContinueCardEntry {
  const _ContinueCardEntry.track({
    required this.track,
    required this.trackIndex,
  }) : artistName = null,
       artistSongCount = 0,
       artistAvatarUrl = null;

  const _ContinueCardEntry.artist({
    required this.artistName,
    required this.artistSongCount,
    this.artistAvatarUrl,
  }) : track = null,
       trackIndex = -1;

  final NeodymTrack? track;
  final int trackIndex;
  final String? artistName;
  final int artistSongCount;
  final String? artistAvatarUrl;

  bool get isArtist => artistName != null;
}

/// 2-row horizontal Continue Listening (`Lanjut dengarkan`) carousel matching video,
/// interleaving Artist Summary Cards (`Bruno Mars • 3 lagu`, `The Weeknd • 44 lagu`)
/// alongside recently played tracks.
class _TwoRowHorizontalCards extends StatelessWidget {
  const _TwoRowHorizontalCards({
    required this.tracks,
    required this.onTapTrack,
    this.playHistoryEntries = const [],
    this.onTapArtist,
  });

  final List<NeodymTrack> tracks;
  final List<(NeodymTrack, PlayHistoryEntry)> playHistoryEntries;
  final ValueChanged<int> onTapTrack;
  final void Function(String artistName, String? avatarUrl)? onTapArtist;

  static String _fmtDur(Duration d) {
    final mins = d.inMinutes;
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  List<_ContinueCardEntry> _buildEntries() {
    final artistCounts = <String, (int count, String? art)>{};
    final sourceTracks = playHistoryEntries.isNotEmpty
        ? playHistoryEntries.map((e) => e.$1)
        : tracks;
    for (final t in sourceTracks) {
      final primary = ArtistDetailScreen.primaryArtistName(t.artist);
      if (primary.isEmpty || primary.toLowerCase() == 'unknown artist') {
        continue;
      }
      final prev = artistCounts[primary];
      artistCounts[primary] = prev == null
          ? (1, t.artworkUrl)
          : (prev.$1 + 1, prev.$2 ?? t.artworkUrl);
    }

    final topArtists = artistCounts.entries
        .where((e) => e.value.$1 >= 2)
        .toList()
      ..sort((a, b) => b.value.$1.compareTo(a.value.$1));

    final entries = <_ContinueCardEntry>[];
    var artistIdx = 0;
    for (var i = 0; i < tracks.length; i++) {
      entries.add(_ContinueCardEntry.track(track: tracks[i], trackIndex: i));
      if (artistIdx < topArtists.length &&
          artistIdx < 3 &&
          (i == 1 || i == 4 || i == 7)) {
        final a = topArtists[artistIdx++];
        entries.add(
          _ContinueCardEntry.artist(
            artistName: a.key,
            artistSongCount: a.value.$1,
            artistAvatarUrl: a.value.$2,
          ),
        );
      }
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final entries = _buildEntries();
    final colCount = (entries.length / 2).ceil();
    return SizedBox(
      height: 368,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: colCount,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, colIdx) {
          final topIdx = colIdx * 2;
          final botIdx = topIdx + 1;
          Widget card(int idx) {
            final entry = entries[idx];
            if (entry.isArtist) {
              final countLabel = isId
                  ? '${entry.artistSongCount} lagu'
                  : '${entry.artistSongCount} songs';
              return GestureDetector(
                onTap: () => onTapArtist?.call(
                  entry.artistName!,
                  entry.artistAvatarUrl,
                ),
                child: SizedBox(
                  width: 132,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      NeodymArtwork(
                        id: entry.artistName!.hashCode.abs(),
                        artworkUrl: entry.artistAvatarUrl,
                        size: 132,
                        borderRadius: 66,
                        icon: Icons.person_rounded,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.artistName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 12.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        countLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11.2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            final t = entry.track!;
            final sub = t.duration.inSeconds > 0
                ? '${t.artist} • ${_fmtDur(t.duration)}'
                : t.artist;
            return GestureDetector(
              onTap: () => onTapTrack(entry.trackIndex),
              child: SizedBox(
                width: 132,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NeodymArtwork(
                      id: t.id,
                      artworkUrl: t.artworkUrl,
                      localArtworkPath: t.localArtworkPath,
                      size: 132,
                      borderRadius: palette.geometry.artworkRadius,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.2,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              card(topIdx),
              const SizedBox(height: 12),
              if (botIdx < entries.length)
                card(botIdx)
              else
                const SizedBox(width: 132, height: 174),
            ],
          );
        },
      ),
    );
  }
}

/// 2x2 Album Collage Square Card for `Trending community playlists`.
class _PlaylistCollageCard extends StatelessWidget {
  const _PlaylistCollageCard({
    required this.title,
    required this.subtitle,
    required this.tracks,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final List<NeodymTrack> tracks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    NeodymTrack trackAt(int i) => tracks[i % tracks.length];

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 150,
                height: 150,
                child: Column(
                  children: [
                    Row(
                      children: [
                        NeodymArtwork(
                          id: trackAt(0).id,
                          artworkUrl: trackAt(0).artworkUrl,
                          localArtworkPath: trackAt(0).localArtworkPath,
                          size: 75,
                          borderRadius: 0,
                        ),
                        NeodymArtwork(
                          id: trackAt(1).id,
                          artworkUrl: trackAt(1).artworkUrl,
                          localArtworkPath: trackAt(1).localArtworkPath,
                          size: 75,
                          borderRadius: 0,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        NeodymArtwork(
                          id: trackAt(2).id,
                          artworkUrl: trackAt(2).artworkUrl,
                          localArtworkPath: trackAt(2).localArtworkPath,
                          size: 75,
                          borderRadius: 0,
                        ),
                        NeodymArtwork(
                          id: trackAt(3).id,
                          artworkUrl: trackAt(3).artworkUrl,
                          localArtworkPath: trackAt(3).localArtworkPath,
                          size: 75,
                          borderRadius: 0,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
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

/// 4-row horizontally scrollable 36-item Mood & Genre pill carousel matching video.
class _MoodGenreCarousel extends StatelessWidget {
  const _MoodGenreCarousel({
    required this.onSelectGenre,
  });

  final void Function(String title, String query) onSelectGenre;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final columns = <List<(String, String)>>[];
    for (var i = 0; i < kNeodymMoodGenresCatalog.length; i += 4) {
      columns.add(
        kNeodymMoodGenresCatalog.sublist(
          i,
          (i + 4).clamp(0, kNeodymMoodGenresCatalog.length),
        ),
      );
    }

    return SizedBox(
      height: 204,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: columns.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, colIdx) {
          final items = columns[colIdx];
          return SizedBox(
            width: 170,
            child: Column(
              children: [
                for (var r = 0; r < items.length; r++) ...[
                  SizedBox(
                    height: 44,
                    width: double.infinity,
                    child: LiquidGlassContainer(
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      onTap: () => onSelectGenre(items[r].$1, items[r].$2),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          items[r].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (r < items.length - 1) const SizedBox(height: 8),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Full directory modal sheet listing all 36 Moods & Genres when tapping `→`.
class _AllMoodsGenresDirectorySheet extends StatelessWidget {
  const _AllMoodsGenresDirectorySheet({
    required this.isId,
    required this.onSelect,
  });

  final bool isId;
  final void Function(String title, String query) onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.78,
      decoration: BoxDecoration(
        color: palette.backgroundMid,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: palette.textMuted.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isId ? 'Mood dan Genre' : 'Moods & Genres',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 3.1,
              ),
              itemCount: kNeodymMoodGenresCatalog.length,
              itemBuilder: (context, index) {
                final item = kNeodymMoodGenresCatalog[index];
                return LiquidGlassContainer(
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onTap: () => onSelect(item.$1, item.$2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Genre / Similar Artist Mix bottom sheet that loads playable
/// online songs immediately with Play All, Shuffle, and 1-tap AutoMix playback.
class _GenreMixBottomSheet extends StatefulWidget {
  const _GenreMixBottomSheet({
    required this.title,
    required this.query,
    required this.controller,
    required this.onPlayTrack,
    required this.onPlayAll,
  });

  final String title;
  final String query;
  final NeodymController controller;
  final Future<void> Function(NeodymTrack track) onPlayTrack;
  final Future<void> Function(List<NeodymTrack> tracks, {bool shuffle})
  onPlayAll;

  @override
  State<_GenreMixBottomSheet> createState() => _GenreMixBottomSheetState();
}

class _GenreMixBottomSheetState extends State<_GenreMixBottomSheet> {
  List<NeodymTrack> _tracks = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await widget.controller.onlineRepository.searchOnlineOnly(
        widget.query,
        limit: 40,
      );
      if (!mounted) return;
      setState(() {
        _tracks = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.80,
      decoration: BoxDecoration(
        color: palette.backgroundMid,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: palette.textMuted.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!_loading)
                        Text(
                          l10n.songCountLabel(_tracks.length),
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                if (_tracks.isNotEmpty) ...[
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onPlayAll(_tracks, shuffle: false);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.primary,
                      foregroundColor: palette.onPrimary,
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(l10n.playAll),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: l10n.shuffleAll,
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onPlayAll(_tracks, shuffle: true);
                    },
                    icon: Icon(Icons.shuffle_rounded, color: palette.primary),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: palette.primary,
                    ),
                  )
                : _tracks.isEmpty
                ? Center(
                    child: Text(
                      l10n.noSongsFoundTitle,
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemExtent: 72.0,
                    itemCount: _tracks.length,
                    itemBuilder: (context, index) {
                      final track = _tracks[index];
                      return TrackTile(
                        track: track,
                        controller: widget.controller,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onPlayTrack(track);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Defers building unvisited bottom-nav tabs until first tap and freezes
/// offscreen tabs inside a [RepaintBoundary] so background state notifications
/// never waste CPU/RAM rebuilding 3,000+ lines of hidden tab widgets.
class _LazyKeepAliveTab extends StatefulWidget {
  const _LazyKeepAliveTab({
    required this.visited,
    required this.active,
    required this.builder,
  });

  final bool visited;
  final bool active;
  final WidgetBuilder builder;

  @override
  State<_LazyKeepAliveTab> createState() => _LazyKeepAliveTabState();
}

class _LazyKeepAliveTabState extends State<_LazyKeepAliveTab> {
  Widget? _cached;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Invalidate cache if theme or locale InheritedWidgets change.
    _cached = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visited) return const SizedBox.shrink();
    if (widget.active || _cached == null) {
      _cached = RepaintBoundary(child: widget.builder(context));
    }
    return _cached!;
  }
}
