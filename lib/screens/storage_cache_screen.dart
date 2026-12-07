import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/storage_cache_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/track_tile.dart';

/// "Storage & Cache" management screen:
/// - Enable Audio Cache toggle
/// - Max Audio Cache slider (500 MB – 5 GB)
/// - Max Image Cache slider (50 MB – 1 GB)
/// - Live usage indicator (Audio Cache, Image Cache, Offline Downloads)
/// - Clear Cache button
/// - Offline Downloads list for instant offline playback or cleanup
class StorageCacheScreen extends StatefulWidget {
  const StorageCacheScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  State<StorageCacheScreen> createState() => _StorageCacheScreenState();
}

class _StorageCacheScreenState extends State<StorageCacheScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.storageCacheService.refreshUsageStats();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final cache = widget.controller.storageCacheService;

    return Scaffold(
      backgroundColor: palette.backgroundMid,
      appBar: AppBar(
        backgroundColor: palette.surface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.backTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: palette.textPrimary,
            size: 20,
          ),
        ),
        title: Text(
          l10n.storageAndCacheTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.borderSubtle),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              cache,
              widget.controller,
              widget.controller.playerPrefs,
            ]),
            builder: (context, _) {
              final offlineTracks = widget.controller.offlineDownloads;
              final prefs = widget.controller.playerPrefs;
              final isId =
                  Localizations.localeOf(context).languageCode == 'id';

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
                children: [
                  // Current Storage Usage Overview Card
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(16),
                    highlighted: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.currentUsageHeading,
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _UsageMetricTile(
                                icon: Icons.audiotrack_rounded,
                                accent: palette.primary,
                                label: l10n.audioCacheUsageLabel,
                                value: StorageCacheService.formatBytes(
                                  cache.audioCacheBytes,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _UsageMetricTile(
                                icon: Icons.image_rounded,
                                accent: palette.secondary,
                                label: l10n.imageCacheUsageLabel,
                                value: StorageCacheService.formatBytes(
                                  cache.imageCacheBytes,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _UsageMetricTile(
                                icon: Icons.offline_pin_rounded,
                                accent: NeodymColors.mintGlow,
                                label: l10n.offlineDownloadsUsageLabel,
                                value: StorageCacheService.formatBytes(
                                  cache.offlineBytes,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await cache.clearAllCaches();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.cacheClearedSnack),
                                  ),
                                );
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.primary,
                              side: BorderSide(
                                color: palette.primary.withValues(alpha: 0.55),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(
                              Icons.cleaning_services_rounded,
                              size: 18,
                            ),
                            label: Text(
                              l10n.clearCacheButton,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Mobile Data Saver (Hemat Kuota Internet) Card
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.data_saver_on_rounded,
                              color: palette.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isId
                                    ? 'Mode Hemat Kuota Internet'
                                    : 'Mobile Data Saver',
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isId
                              ? 'Kompres thumbnail otomatis, cache sampul ke penyimpanan lokal, dan sesuaikan bitrate audio agar tidak boros kuota.'
                              : 'Auto-downsizes cover art, caches thumbnails to disk, and tunes streaming bitrate to conserve mobile data.',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in [
                              (
                                DataSaverMode.auto,
                                isId ? 'Otomatis (Seluler)' : 'Auto (Cellular)',
                              ),
                              (
                                DataSaverMode.on,
                                isId ? 'Selalu Hemat' : 'Always On',
                              ),
                              (
                                DataSaverMode.off,
                                isId ? 'Nonaktif' : 'Off',
                              ),
                            ])
                              ChoiceChip(
                                label: Text(entry.$2),
                                selected: prefs.dataSaverMode == entry.$1,
                                onSelected: (_) =>
                                    prefs.setDataSaverMode(entry.$1),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Cache Toggle & Limit Sliders
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.enableAudioCacheTitle,
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l10n.enableAudioCacheSubtitle,
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: cache.audioCacheEnabled,
                              onChanged: cache.setAudioCacheEnabled,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                l10n.maxAudioCacheLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              StorageCacheService.formatMbLimit(
                                cache.maxAudioCacheMb,
                              ),
                              style: TextStyle(
                                color: palette.primary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: cache.maxAudioCacheMb,
                          min: StorageCacheService.minAudioCacheMb,
                          max: StorageCacheService.maxAudioCacheMbLimit,
                          divisions: 18,
                          onChanged: cache.audioCacheEnabled
                              ? cache.setMaxAudioCacheMb
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                l10n.maxImageCacheLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              StorageCacheService.formatMbLimit(
                                cache.maxImageCacheMb,
                              ),
                              style: TextStyle(
                                color: palette.secondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: cache.maxImageCacheMb,
                          min: StorageCacheService.minImageCacheMb,
                          max: StorageCacheService.maxImageCacheMbLimit,
                          divisions: 19,
                          onChanged: cache.setMaxImageCacheMb,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.offlineDownloadsTitle.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.primary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.songCountLabel(offlineTracks.length),
                          style: TextStyle(
                            color: palette.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (offlineTracks.isEmpty)
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        children: [
                          Icon(
                            Icons.offline_pin_outlined,
                            size: 34,
                            color: palette.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.noOfflineDownloadsHint,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12.8,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < offlineTracks.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 0),
                        child: TrackTile(
                          track: offlineTracks[i],
                          controller: widget.controller,
                          horizontalMargin: 0,
                          onTap: () => widget.controller.playTracks(
                            offlineTracks,
                            initialIndex: i,
                          ),
                          trailingAction: IconButton(
                            tooltip: l10n.removeOfflineDownload,
                            onPressed: () => widget.controller
                                .removeOfflineDownload(offlineTracks[i]),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _UsageMetricTile extends StatelessWidget {
  const _UsageMetricTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: palette.backgroundMid.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(icon, color: accent, size: 18),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 10.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
