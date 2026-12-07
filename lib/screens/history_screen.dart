import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_database.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/song_options_sheet.dart';
import 'package:neodym/widgets/track_tile.dart';

enum _HistoryFilter { all, local, online, liked }

/// Dedicated `Riwayat` (`History`) screen matching reference Video B (`00:07 - 00:13`):
/// - Inline Search toggle (`Icons.search_rounded`)
/// - Filter chips (`Semua` / `All`, `Lokal` / `Local`, `Online`, `Disukai` / `Liked`)
/// - Chronological date-grouped sections (`Hari ini`, `Kemarin`, `Minggu ini`,
///   `Minggu lalu`, `Bulan ini`, `Lebih lama`)
/// - Compact YT Music track rows with `[E]` badge, `Artist • Duration`, and `⋮` menu
/// - Floating Shuffle FAB docked above [FloatingMiniPlayer]
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;
  String _query = '';
  _HistoryFilter _filter = _HistoryFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _bucketForTimestamp(int timestampMs, bool isId, DateTime now) {
    final played = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final thisWeekStart = todayStart.subtract(const Duration(days: 6));
    final lastWeekStart = todayStart.subtract(const Duration(days: 13));
    final thisMonthStart = todayStart.subtract(const Duration(days: 30));

    if (!played.isBefore(todayStart)) {
      return isId ? 'Hari ini' : 'Today';
    }
    if (!played.isBefore(yesterdayStart)) {
      return isId ? 'Kemarin' : 'Yesterday';
    }
    if (!played.isBefore(thisWeekStart)) {
      return isId ? 'Minggu ini' : 'This week';
    }
    if (!played.isBefore(lastWeekStart)) {
      return isId ? 'Minggu lalu' : 'Last week';
    }
    if (!played.isBefore(thisMonthStart)) {
      return isId ? 'Bulan ini' : 'This month';
    }
    return isId ? 'Lebih lama' : 'Older';
  }

  Future<void> _playFiltered(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = context.l10n;
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final ok = await widget.controller.playTracks(
      tracks,
      initialIndex: initialIndex,
      shuffle: shuffle,
      sourceName: isId ? 'Riwayat' : 'History',
    );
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

    return Scaffold(
      appBar: AppBar(
        backgroundColor: palette.surface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.backTooltip,
          onPressed: () {
            if (_searching) {
              setState(() {
                _searching = false;
                _query = '';
                _searchController.clear();
              });
            } else {
              Navigator.of(context).pop();
            }
          },
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v.trim()),
                style: TextStyle(color: palette.textPrimary, fontSize: 15.5),
                decoration: InputDecoration(
                  hintText: isId
                      ? 'Cari di riwayat...'
                      : 'Search in history...',
                  hintStyle: TextStyle(color: palette.textMuted),
                  border: InputBorder.none,
                ),
              )
            : Text(
                isId ? 'Riwayat' : 'History',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
        actions: [
          IconButton(
            tooltip: _searching ? l10n.close : l10n.navSearch,
            onPressed: () {
              setState(() {
                if (_searching) {
                  _searching = false;
                  _query = '';
                  _searchController.clear();
                } else {
                  _searching = true;
                }
              });
            },
            icon: Icon(
              _searching ? Icons.close_rounded : Icons.search_rounded,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final allRecords = widget.controller.playHistoryEntries;
            final lowerQ = _query.toLowerCase();
            final filtered = allRecords.where((pair) {
              final track = pair.$1;
              if (_filter == _HistoryFilter.local && track.isOnline) {
                return false;
              }
              if (_filter == _HistoryFilter.online && !track.isOnline) {
                return false;
              }
              if (_filter == _HistoryFilter.liked &&
                  !widget.controller.isFavorite(track.id)) {
                return false;
              }
              if (lowerQ.isNotEmpty) {
                return track.title.toLowerCase().contains(lowerQ) ||
                    track.artist.toLowerCase().contains(lowerQ) ||
                    track.album.toLowerCase().contains(lowerQ);
              }
              return true;
            }).toList(growable: false);

            final allTracks = filtered
                .map((e) => e.$1)
                .toList(growable: false);

            // Group chronologically preserving newest-first order
            final now = DateTime.now();
            final grouped = <String, List<(NeodymTrack, PlayHistoryEntry, int)>>{};
            for (var i = 0; i < filtered.length; i++) {
              final pair = filtered[i];
              final label = _bucketForTimestamp(pair.$2.lastPlayedAtMs, isId, now);
              grouped.putIfAbsent(label, () => []).add((pair.$1, pair.$2, i));
            }

            final filters = <(_HistoryFilter, String)>[
              (_HistoryFilter.all, isId ? 'Semua' : 'All'),
              (_HistoryFilter.local, isId ? 'Lokal' : 'Local'),
              (_HistoryFilter.online, 'Online'),
              (_HistoryFilter.liked, isId ? 'Disukai' : 'Liked'),
            ];

            return Stack(
              children: [
                Column(
                  children: [
                    // Filter Chips Row (e.g. `Lokal` pill matching Video B)
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                        scrollDirection: Axis.horizontal,
                        itemCount: filters.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final item = filters[index];
                          final selected = _filter == item.$1;
                          return GestureDetector(
                            onTap: () => setState(() => _filter = item.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 170),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? palette.primary.withValues(alpha: 0.22)
                                    : palette.surface.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: selected
                                      ? palette.primary
                                      : palette.borderSubtle,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  item.$2,
                                  style: TextStyle(
                                    color: selected
                                        ? palette.primary
                                        : palette.textSecondary,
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
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.history_rounded,
                                      size: 46,
                                      color: palette.textMuted,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      isId
                                          ? 'Riwayat Mendengarkan Kosong'
                                          : 'Listening History Is Empty',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      widget.controller.playerPrefs
                                              .pauseListenHistory
                                          ? (isId
                                                ? 'Riwayat mendengarkan sedang dijeda di Pengaturan Privasi.'
                                                : 'Listening history is currently paused in Privacy settings.')
                                          : (isId
                                                ? 'Lagu yang Anda putar akan muncul di sini berdasarkan waktu.'
                                                : 'Songs you play will appear here grouped by date.'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 12.8,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.only(bottom: 168),
                              children: [
                                for (final section in grouped.entries) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      18,
                                      14,
                                      18,
                                      6,
                                    ),
                                    child: Text(
                                      section.key,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  for (final item in section.value)
                                    _HistoryTrackRow(
                                      track: item.$1,
                                      controller: widget.controller,
                                      onTap: () => _playFiltered(
                                        allTracks,
                                        initialIndex: item.$3,
                                      ),
                                    ),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),

                // Floating Shuffle FAB + Docked Floating Mini Player
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (allTracks.isNotEmpty)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                right: 16,
                                bottom: 10,
                              ),
                              child: Tooltip(
                                message: l10n.shuffleAll,
                                child: Material(
                                  color: Color.lerp(
                                    palette.surface,
                                    palette.primary,
                                    0.44,
                                  ),
                                  elevation: 6,
                                  shadowColor: palette.primary.withValues(
                                    alpha: 0.35,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => _playFiltered(
                                      allTracks,
                                      shuffle: true,
                                    ),
                                    child: SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: Icon(
                                        Icons.shuffle_rounded,
                                        color: palette.onPrimary,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        FloatingMiniPlayer(controller: widget.controller),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HistoryTrackRow extends StatelessWidget {
  const _HistoryTrackRow({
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
    final dur = track.duration.inSeconds > 0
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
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
                                '${track.artist}$dur',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12,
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

/// Listening Analytics / Stats Screen (`Statistik` / `Stats`) accessed from the
/// bar-chart icon next to History on the Home top bar (matching Video B `00:00`).
class ListeningStatsScreen extends StatelessWidget {
  const ListeningStatsScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';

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
        title: Text(
          isId ? 'Statistik' : 'Stats',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final records = controller.playHistoryEntries;
            final totalPlays = records.fold<int>(
              0,
              (sum, e) => sum + e.$2.playCount,
            );
            final estMinutes = records.fold<int>(
              0,
              (sum, e) {
                final secs = e.$1.duration.inSeconds > 0
                    ? e.$1.duration.inSeconds
                    : 210;
                return sum + (secs * e.$2.playCount) ~/ 60;
              },
            );

            // Aggregate top artists by play count
            final artistTotals = <String, (int plays, int songs, String? art)>{};
            for (final pair in records) {
              final name = ArtistDetailScreen.primaryArtistName(pair.$1.artist);
              if (name.isEmpty || name.toLowerCase() == 'unknown artist') {
                continue;
              }
              final prev = artistTotals[name];
              artistTotals[name] = prev == null
                  ? (pair.$2.playCount, 1, pair.$1.artworkUrl)
                  : (
                      prev.$1 + pair.$2.playCount,
                      prev.$2 + 1,
                      prev.$3 ?? pair.$1.artworkUrl,
                    );
            }
            final topArtists = artistTotals.entries.toList()
              ..sort((a, b) => b.value.$1.compareTo(a.value.$1));
            final topSongs = controller.mostPlayed.take(10).toList();

            return Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 148),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _StatSummaryCard(
                            icon: Icons.play_circle_filled_rounded,
                            value: '$totalPlays',
                            label: isId ? 'Total Putar' : 'Total Plays',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatSummaryCard(
                            icon: Icons.library_music_rounded,
                            value: '${records.length}',
                            label: isId ? 'Lagu Unik' : 'Unique Songs',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatSummaryCard(
                            icon: Icons.schedule_rounded,
                            value: '${estMinutes}m',
                            label: isId ? 'Durasi' : 'Minutes',
                          ),
                        ),
                      ],
                    ),
                    if (topArtists.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Text(
                        isId ? 'Artis Teratas' : 'Top Artists',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 158,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: topArtists.take(10).length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, idx) {
                            final entry = topArtists[idx];
                            return GestureDetector(
                              onTap: () => ArtistDetailScreen.open(
                                context,
                                controller: controller,
                                artistName: entry.key,
                                initialAvatarUrl: entry.value.$3,
                              ),
                              child: SizedBox(
                                width: 108,
                                child: Column(
                                  children: [
                                    NeodymArtwork(
                                      id: entry.key.hashCode.abs(),
                                      artworkUrl: entry.value.$3,
                                      size: 98,
                                      borderRadius: 49,
                                      icon: Icons.person_rounded,
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      entry.key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 12.6,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      isId
                                          ? '${entry.value.$1}x putar'
                                          : '${entry.value.$1} plays',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    if (topSongs.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        l10n.mostPlayed,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < topSongs.length; i++)
                        TrackTile(
                          track: topSongs[i],
                          controller: controller,
                          showPlayCount: true,
                          horizontalMargin: 0,
                          onTap: () => controller.playTracks(
                            topSongs,
                            initialIndex: i,
                            sourceName: l10n.mostPlayed,
                          ),
                        ),
                    ] else ...[
                      const SizedBox(height: 44),
                      Center(
                        child: Text(
                          isId
                              ? 'Putar beberapa lagu untuk melihat statistik mendengarkan Anda.'
                              : 'Play a few tracks to build your listening stats.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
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
            );
          },
        ),
      ),
    );
  }
}

class _StatSummaryCard extends StatelessWidget {
  const _StatSummaryCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Icon(icon, color: palette.primary, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
