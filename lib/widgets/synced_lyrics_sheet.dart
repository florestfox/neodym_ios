import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:neodym/l10n/app_localizations.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/lyrics_service.dart';
import 'package:neodym/services/lyrics_translation_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/song_options_sheet.dart';

/// Full-height Spotify-inspired Interactive Synced Lyrics modal sheet:
/// - Soft album-glow gradient background (zero BackdropFilter for 60/120fps)
/// - Isolated [RepaintBoundary] listening to `.distinct()` active line index
///   so UI only rebuilds when the active lyric line changes
/// - Smooth auto-scroll following playback + manual scroll pause with "Sync" pill
/// - Tap-to-seek on any timestamped lyric line
/// - "Share Lyrics" mode allowing 1–4 favorite lines to be sent straight to
///   [showShareSongCardDialog].
class SyncedLyricsSheet extends StatefulWidget {
  const SyncedLyricsSheet({
    super.key,
    required this.controller,
    required this.initialTrack,
  });

  final NeodymController controller;
  final NeodymTrack initialTrack;

  static Future<void> show(
    BuildContext context, {
    required NeodymController controller,
    required NeodymTrack track,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (_) => SyncedLyricsSheet(
        controller: controller,
        initialTrack: track,
      ),
    );
  }

  @override
  State<SyncedLyricsSheet> createState() => _SyncedLyricsSheetState();
}

class _SyncedLyricsSheetState extends State<SyncedLyricsSheet> {
  late NeodymTrack _track;
  Future<ParsedLyrics>? _lyricsFuture;

  bool _isSelectingForShare = false;
  final Set<int> _selectedIndices = <int>{};
  List<String>? _translatedLines;
  bool _isTranslating = false;
  String? _lastTranslationKey;

  @override
  void initState() {
    super.initState();
    _track = widget.initialTrack;
    _loadLyrics(forceRefresh: false);
  }

  void _loadLyrics({required bool forceRefresh}) {
    setState(() {
      _isSelectingForShare = false;
      _selectedIndices.clear();
      _translatedLines = null;
      _lastTranslationKey = null;
      _lyricsFuture = widget.controller.lyricsService.getLyricsForTrack(
        _track,
        forceRefresh: forceRefresh,
      );
    });
  }

  Future<void> _ensureTranslation(ParsedLyrics parsed) async {
    final prefs = widget.controller.playerPrefs;
    if (!prefs.aiLyricsTranslationEnabled || parsed.isEmpty) return;
    final key =
        '${_track.id}|${prefs.aiLyricsTargetLanguage}|${prefs.aiLyricsGeminiApiKey.isNotEmpty}';
    if (_lastTranslationKey == key || _isTranslating) return;
    _lastTranslationKey = key;
    if (mounted) setState(() => _isTranslating = true);
    final result = await LyricsTranslationService.instance.translateLines(
      parsed.allDisplayLines,
      targetLang: prefs.aiLyricsTargetLanguage,
      provider: prefs.aiProvider,
      apiKey: prefs.activeAiApiKey,
      geminiApiKey: prefs.aiLyricsGeminiApiKey,
      customModel: prefs.aiCustomModel,
      httpClient: widget.controller.onlineMusicService.httpClient,
    );
    if (!mounted) return;
    setState(() {
      _translatedLines = result;
      _isTranslating = false;
    });
  }

  void _toggleSelectLine(int index) {
    final l10n = context.l10n;
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else if (_selectedIndices.length >= 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.shareLyricsMaxReachedSnack),
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        _selectedIndices.add(index);
      }
    });
  }

  String _sourceLabel(AppLocalizations l10n, LyricsSource source) {
    return switch (source) {
      LyricsSource.localLrc => l10n.lyricsSourceLocalLrc,
      LyricsSource.cached => l10n.lyricsSourceCached,
      LyricsSource.lrclib => l10n.lyricsSourceLrclib,
      LyricsSource.embedded => l10n.lyricsSourceEmbedded,
      LyricsSource.none => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final view = View.of(context);
    final viewTop = view.padding.top / view.devicePixelRatio;
    final viewBottom = view.padding.bottom / view.devicePixelRatio;
    final topPad = math.max(MediaQuery.paddingOf(context).top, viewTop);
    final bottomPad = math.max(
      MediaQuery.paddingOf(context).bottom,
      viewBottom,
    );
    final screenHeight = MediaQuery.sizeOf(context).height;

    // Rich Spotify-style soft album-glow background gradient without GPU blur.
    final gradientTop = Color.lerp(
      palette.primary,
      const Color(0xFF0D111C),
      0.56,
    )!;
    final gradientMid = Color.lerp(
      palette.secondary,
      const Color(0xFF080B12),
      0.78,
    )!;
    const gradientBottom = Color(0xFF06080E);

    return StreamBuilder<NeodymTrack?>(
      stream: widget.controller.audioHandler.currentTrackStream,
      initialData: widget.controller.audioHandler.currentTrack ?? _track,
      builder: (context, trackSnap) {
        final activeTrack = trackSnap.data ?? _track;
        if (activeTrack.id != _track.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _track = activeTrack;
            _loadLyrics(forceRefresh: false);
          });
        }

        return Container(
          height: math.max(320.0, screenHeight - topPad - 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [gradientTop, gradientMid, gradientBottom],
              stops: const [0.0, 0.52, 1.0],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1,
              ),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(
              top: 14,
              bottom: bottomPad + 14,
            ),
            child: FutureBuilder<ParsedLyrics>(
              future: _lyricsFuture,
              builder: (context, snap) {
                final parsed = snap.data;
                final hasLyrics = parsed != null && !parsed.isEmpty;

                return Column(
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Top Track & Action Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          NeodymArtwork(
                            id: _track.id,
                            artworkUrl: _track.artworkUrl,
                            localArtworkPath: _track.localArtworkPath,
                            size: 44,
                            borderRadius: 11,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _track.title,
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
                                  _track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.72),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (hasLyrics) ...[
                            const SizedBox(width: 6),
                            ListenableBuilder(
                              listenable: widget.controller.playerPrefs,
                              builder: (context, _) {
                                final enabled = widget.controller.playerPrefs
                                    .aiLyricsTranslationEnabled;
                                if (enabled &&
                                    _translatedLines == null &&
                                    !_isTranslating) {
                                  WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => _ensureTranslation(parsed),
                                  );
                                }
                                return Tooltip(
                                  message:
                                      Localizations.localeOf(
                                                context,
                                              ).languageCode ==
                                              'id'
                                          ? 'Terjemahan lirik AI'
                                          : 'AI lyrics translation',
                                  child: LiquidGlassContainer(
                                    width: 38,
                                    height: 38,
                                    borderRadius: 19,
                                    highlighted: enabled,
                                    onTap: () async {
                                      final next = !enabled;
                                      await widget.controller.playerPrefs
                                          .setAiLyricsTranslationEnabled(next);
                                      if (next) {
                                        _lastTranslationKey = null;
                                        await _ensureTranslation(parsed);
                                      } else if (mounted) {
                                        setState(() {
                                          _translatedLines = null;
                                          _lastTranslationKey = null;
                                        });
                                      }
                                    },
                                    child: Center(
                                      child: _isTranslating
                                          ? const SizedBox(
                                              width: 15,
                                              height: 15,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Icon(
                                              Icons.translate_rounded,
                                              size: 17,
                                              color: enabled
                                                  ? palette.primary
                                                  : Colors.white,
                                            ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                            LiquidGlassContainer(
                              borderRadius: 18,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              highlighted: _isSelectingForShare,
                              onTap: () {
                                setState(() {
                                  _isSelectingForShare = !_isSelectingForShare;
                                  _selectedIndices.clear();
                                });
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _isSelectingForShare
                                        ? Icons.close_rounded
                                        : Icons.ios_share_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isSelectingForShare
                                        ? l10n.shareLyricsCancel
                                        : l10n.shareLyricsButton,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.8,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          LiquidGlassContainer(
                            width: 38,
                            height: 38,
                            borderRadius: 19,
                            onTap: () => Navigator.of(context).pop(),
                            child: const Center(
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Metadata / Mode Banner
                    if (hasLyrics)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                parsed.isSynced
                                    ? '${l10n.lyricsSyncedBadge} • ${_sourceLabel(l10n, parsed.source)}'
                                    : '${l10n.lyricsStaticBadge} • ${_sourceLabel(l10n, parsed.source)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _isSelectingForShare
                                    ? l10n.shareLyricsPrompt(
                                        _selectedIndices.length,
                                      )
                                    : (parsed.isSynced
                                          ? l10n.lyricsTapToSeekHint
                                          : ''),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 6),

                    // Body: Loading / Empty / Isolated Synced Lyrics Viewport
                    Expanded(
                      child: _buildBody(context, snap),
                    ),

                    // Share Lyrics Confirmation Footer (1–4 lines selected)
                    if (_isSelectingForShare && hasLyrics)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _selectedIndices.isEmpty
                                ? null
                                : () {
                                    final allLines = parsed.allDisplayLines;
                                    final sorted = _selectedIndices.toList()
                                      ..sort();
                                    final chosen = sorted
                                        .where((i) => i >= 0 && i < allLines.length)
                                        .map((i) => allLines[i])
                                        .toList();
                                    setState(() {
                                      _isSelectingForShare = false;
                                      _selectedIndices.clear();
                                    });
                                    showShareSongCardDialog(
                                      context,
                                      _track,
                                      selectedLyrics: chosen,
                                    );
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0B0F18),
                              disabledBackgroundColor:
                                  Colors.white.withValues(alpha: 0.18),
                              disabledForegroundColor:
                                  Colors.white.withValues(alpha: 0.45),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                            label: Text(
                              l10n.shareLyricsContinueButton(
                                _selectedIndices.length,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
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

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<ParsedLyrics> snap,
  ) {
    final l10n = context.l10n;

    if (snap.connectionState == ConnectionState.waiting) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Colors.white),
            const SizedBox(height: 14),
            Text(
              l10n.lyricsLoading,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final parsed = snap.data;
    if (parsed == null || parsed.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lyrics_outlined,
                size: 52,
                color: Colors.white.withValues(alpha: 0.42),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.lyricsEmptyTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.lyricsEmptySubtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.68),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => _loadLyrics(forceRefresh: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.lyricsRetryButton),
              ),
            ],
          ),
        ),
      );
    }

    return _IsolatedLyricsScroller(
      controller: widget.controller,
      lyrics: parsed,
      isSelectingForShare: _isSelectingForShare,
      selectedIndices: _selectedIndices,
      onSelectLine: _toggleSelectLine,
      translatedLines: widget.controller.playerPrefs.aiLyricsTranslationEnabled
          ? _translatedLines
          : null,
      bilingualMode: widget.controller.playerPrefs.aiLyricsBilingualMode,
    );
  }
}

/// Zero-Lag isolated lyrics scroller wrapped in [RepaintBoundary].
/// Listens ONLY to `.distinct()` changes of `activeLineIndex` rather than raw
/// position ticks, maintaining rock-solid 60fps/120fps frame pacing.
class _IsolatedLyricsScroller extends StatefulWidget {
  const _IsolatedLyricsScroller({
    required this.controller,
    required this.lyrics,
    required this.isSelectingForShare,
    required this.selectedIndices,
    required this.onSelectLine,
    this.translatedLines,
    this.bilingualMode = true,
  });

  final NeodymController controller;
  final ParsedLyrics lyrics;
  final bool isSelectingForShare;
  final Set<int> selectedIndices;
  final ValueChanged<int> onSelectLine;
  final List<String>? translatedLines;
  final bool bilingualMode;

  @override
  State<_IsolatedLyricsScroller> createState() =>
      _IsolatedLyricsScrollerState();
}

class _IsolatedLyricsScrollerState extends State<_IsolatedLyricsScroller> {
  final ScrollController _scrollController = ScrollController();
  late List<GlobalKey> _lineKeys;
  late Stream<int> _activeIndexStream;
  int _lastScrolledIndex = -1;
  DateTime? _manualScrollHoldUntil;
  bool _showResyncPill = false;

  @override
  void initState() {
    super.initState();
    _initForLyrics();
  }

  @override
  void didUpdateWidget(covariant _IsolatedLyricsScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lyrics != widget.lyrics) {
      _initForLyrics();
    }
  }

  void _initForLyrics() {
    final count = widget.lyrics.allDisplayLines.length;
    _lineKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
    _lastScrolledIndex = -1;
    _manualScrollHoldUntil = null;
    _showResyncPill = false;

    _activeIndexStream = widget.controller.audioHandler.positionDataStream
        .map((pos) => widget.lyrics.activeIndexAt(pos.position))
        .distinct();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToIndex(int index, {bool force = false}) {
    if (!mounted || !widget.lyrics.isSynced || widget.isSelectingForShare) {
      return;
    }
    if (index < 0 || index >= _lineKeys.length) return;

    if (!force && _manualScrollHoldUntil != null) {
      if (DateTime.now().isBefore(_manualScrollHoldUntil!)) {
        return;
      }
      _manualScrollHoldUntil = null;
      if (_showResyncPill) {
        setState(() => _showResyncPill = false);
      }
    }

    final keyContext = _lineKeys[index].currentContext;
    if (keyContext != null) {
      Scrollable.ensureVisible(
        keyContext,
        alignment: 0.34,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final handler = widget.controller.audioHandler;
    final lines = widget.lyrics.allDisplayLines;
    final isSynced = widget.lyrics.isSynced;

    return RepaintBoundary(
      child: StreamBuilder<int>(
        stream: _activeIndexStream,
        initialData: isSynced ? -1 : 0,
        builder: (context, snap) {
          final activeIdx = snap.data ?? -1;

          if (isSynced &&
              activeIdx >= 0 &&
              activeIdx != _lastScrolledIndex &&
              !widget.isSelectingForShare) {
            _lastScrolledIndex = activeIdx;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _scrollToIndex(activeIdx);
            });
          }

          return Stack(
            children: [
              NotificationListener<UserScrollNotification>(
                onNotification: (notification) {
                  if (isSynced && !widget.isSelectingForShare) {
                    _manualScrollHoldUntil = DateTime.now().add(
                      const Duration(seconds: 4),
                    );
                    if (!_showResyncPill) {
                      setState(() => _showResyncPill = true);
                    }
                  }
                  return false;
                },
                child: ListView.builder(
                  controller: _scrollController,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(10000),
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 140),
                  itemCount: lines.length,
                  itemBuilder: (context, index) {
                    final text = lines[index];
                    final isActive = isSynced && index == activeIdx;
                    final isSelected = widget.selectedIndices.contains(index);

                    final Color textColor;
                    if (widget.isSelectingForShare) {
                      textColor = isSelected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.48);
                    } else if (!isSynced) {
                      textColor = Colors.white.withValues(alpha: 0.88);
                    } else if (isActive) {
                      textColor = Colors.white;
                    } else {
                      textColor = Colors.white.withValues(alpha: 0.34);
                    }

                    return Padding(
                      key: _lineKeys[index],
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: widget.isSelectingForShare
                              ? () => widget.onSelectLine(index)
                              : (isSynced
                                    ? () {
                                        final target = widget
                                            .lyrics
                                            .syncedLines[index]
                                            .timestamp;
                                        _manualScrollHoldUntil = null;
                                        if (_showResyncPill) {
                                          setState(
                                            () => _showResyncPill = false,
                                          );
                                        }
                                        handler.seek(target);
                                        if (!handler.isPlaying) {
                                          handler.play();
                                        }
                                      }
                                    : null),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              border: isSelected
                                  ? Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.65,
                                      ),
                                      width: 1.2,
                                    )
                                  : null,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (widget.isSelectingForShare) ...[
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 20,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.38),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Builder(
                                    builder: (context) {
                                      final translated =
                                          (widget.translatedLines != null &&
                                              index <
                                                  widget
                                                      .translatedLines!
                                                      .length)
                                          ? widget.translatedLines![index]
                                                .trim()
                                          : '';
                                      final showOnlyTranslated =
                                          !widget.bilingualMode &&
                                          translated.isNotEmpty;
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          AnimatedDefaultTextStyle(
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: isActive ? 23.5 : 19.0,
                                              fontWeight: isActive
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              height: 1.34,
                                              letterSpacing: -0.2,
                                              shadows: isActive
                                                  ? [
                                                      Shadow(
                                                        color: palette.primary
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                        blurRadius: 16,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: Text(
                                              showOnlyTranslated
                                                  ? translated
                                                  : text,
                                            ),
                                          ),
                                          if (widget.bilingualMode &&
                                              translated.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              translated,
                                              style: TextStyle(
                                                color: isActive
                                                    ? palette.primary
                                                          .withValues(
                                                            alpha: 0.95,
                                                          )
                                                    : Colors.white.withValues(
                                                        alpha: 0.48,
                                                      ),
                                                fontSize: isActive
                                                    ? 15.0
                                                    : 13.5,
                                                fontWeight: FontWeight.w600,
                                                height: 1.32,
                                              ),
                                            ),
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Floating "Sync" pill when user manually scrolls away
              if (_showResyncPill &&
                  isSynced &&
                  activeIdx >= 0 &&
                  !widget.isSelectingForShare)
                Positioned(
                  right: 20,
                  bottom: 16,
                  child: FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        _manualScrollHoldUntil = null;
                        _showResyncPill = false;
                      });
                      _scrollToIndex(activeIdx, force: true);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0B0F18),
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    icon: const Icon(Icons.my_location_rounded, size: 16),
                    label: Text(
                      l10n.lyricsResyncButton,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
