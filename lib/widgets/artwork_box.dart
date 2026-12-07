import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/network_image_cache_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/platform_logo.dart';
import 'package:on_audio_query/on_audio_query.dart';

/// Displays embedded local artwork on Android/iOS OR cached network artwork
/// for online YouTube Music / Spotify tracks with a futuristic placeholder fallback.
class NeodymArtwork extends StatelessWidget {
  const NeodymArtwork({
    super.key,
    required this.id,
    this.artworkUrl,
    this.localArtworkPath,
    this.type = ArtworkType.AUDIO,
    this.size = 52,
    this.artworkSize = 120,
    this.artworkQuality = FilterQuality.low,
    this.borderRadius = 14,
    this.showGlow = false,
    this.icon = Icons.graphic_eq_rounded,
  });

  final int id;
  final String? artworkUrl;
  final String? localArtworkPath;
  final ArtworkType type;
  final double size;
  final int artworkSize;
  final FilterQuality artworkQuality;
  final double borderRadius;
  final bool showGlow;
  final IconData icon;

  bool get _hasLocalFileArtwork =>
      !kIsWeb &&
      localArtworkPath != null &&
      localArtworkPath!.isNotEmpty &&
      File(localArtworkPath!).existsSync();

  bool get _hasNetworkArtwork =>
      artworkUrl != null &&
      artworkUrl!.isNotEmpty &&
      (artworkUrl!.startsWith('http://') || artworkUrl!.startsWith('https://'));

  bool get _canQueryNativeArtwork =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS) && id > 0;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final fallback = _ArtworkPlaceholder(
      size: size,
      borderRadius: borderRadius,
      icon: icon,
    );

    final cacheDim = (size * 2).round().clamp(64, 512);
    Widget child;
    if (_hasLocalFileArtwork) {
      child = Image.file(
        File(localArtworkPath!),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: cacheDim,
        cacheHeight: cacheDim,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (_hasNetworkArtwork) {
      final imgCache = NetworkImageCacheService.instance;
      final optimizedUrl = NetworkImageCacheService.optimizeArtworkUrl(
        artworkUrl!,
        targetPx: cacheDim,
        dataSaver: imgCache.isDataSaverActive,
      );
      if (imgCache.isDiskCacheActive) {
        child = _CachedNetworkArtworkImage(
          optimizedUrl: optimizedUrl,
          size: size,
          cacheDim: cacheDim,
          fallback: fallback,
        );
      } else {
        child = Image.network(
          optimizedUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: cacheDim,
          cacheHeight: cacheDim,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => fallback,
          loadingBuilder: (context, imgChild, loadingProgress) {
            if (loadingProgress == null) return imgChild;
            return fallback;
          },
        );
      }
    } else if (_canQueryNativeArtwork) {
      child = QueryArtworkWidget(
        id: id,
        type: type,
        size: artworkSize,
        artworkWidth: size,
        artworkHeight: size,
        artworkFit: BoxFit.cover,
        artworkBorder: BorderRadius.circular(borderRadius),
        artworkQuality: artworkQuality,
        keepOldArtwork: true,
        nullArtworkWidget: fallback,
      );
    } else {
      child = fallback;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: showGlow
              ? palette.primary.withValues(alpha: 0.7)
              : palette.borderSubtle,
          width: showGlow ? 1.4 : 1,
        ),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: palette.primary.withValues(alpha: 0.28),
                  blurRadius: 18,
                  spreadRadius: -2,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 1).clamp(0, 100)),
        child: child,
      ),
    );
  }
}

class _CachedNetworkArtworkImage extends StatefulWidget {
  const _CachedNetworkArtworkImage({
    required this.optimizedUrl,
    required this.size,
    required this.cacheDim,
    required this.fallback,
  });

  final String optimizedUrl;
  final double size;
  final int cacheDim;
  final Widget fallback;

  @override
  State<_CachedNetworkArtworkImage> createState() =>
      _CachedNetworkArtworkImageState();
}

class _CachedNetworkArtworkImageState
    extends State<_CachedNetworkArtworkImage> {
  File? _diskFile;
  bool _downloadFailed = false;

  @override
  void initState() {
    super.initState();
    _resolveDiskCache();
  }

  @override
  void didUpdateWidget(covariant _CachedNetworkArtworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.optimizedUrl != widget.optimizedUrl) {
      _diskFile = null;
      _downloadFailed = false;
      _resolveDiskCache();
    }
  }

  void _resolveDiskCache() {
    final existing = NetworkImageCacheService.instance.getCachedFileSync(
      widget.optimizedUrl,
    );
    if (existing != null) {
      _diskFile = existing;
      return;
    }
    final targetUrl = widget.optimizedUrl;
    NetworkImageCacheService.instance
        .getOrDownloadFile(targetUrl, targetPx: widget.cacheDim)
        .then((file) {
          if (!mounted || widget.optimizedUrl != targetUrl) return;
          setState(() {
            if (file != null) {
              _diskFile = file;
            } else {
              _downloadFailed = true;
            }
          });
        });
  }

  @override
  Widget build(BuildContext context) {
    final file = _diskFile;
    if (file != null) {
      return Image.file(
        file,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        cacheWidth: widget.cacheDim,
        cacheHeight: widget.cacheDim,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }
    if (_downloadFailed) {
      return Image.network(
        widget.optimizedUrl,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        cacheWidth: widget.cacheDim,
        cacheHeight: widget.cacheDim,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => widget.fallback,
        loadingBuilder: (context, imgChild, loadingProgress) {
          if (loadingProgress == null) return imgChild;
          return widget.fallback;
        },
      );
    }
    return widget.fallback;
  }
}

class _ArtworkPlaceholder extends StatelessWidget {
  const _ArtworkPlaceholder({
    required this.size,
    required this.borderRadius,
    required this.icon,
  });

  final double size;
  final double borderRadius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          colors: palette.isLight
              ? [
                  palette.primary.withValues(alpha: 0.2),
                  Colors.white.withValues(alpha: 0.9),
                  palette.secondary.withValues(alpha: 0.22),
                ]
              : [
                  Color.lerp(palette.surface, palette.primary, 0.22)!,
                  palette.surface,
                  Color.lerp(palette.surface, palette.secondary, 0.24)!,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.58,
            height: size * 0.58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  palette.primary.withValues(alpha: 0.26),
                  palette.secondary.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Icon(
            icon,
            size: size * 0.42,
            color: palette.primary,
          ),
        ],
      ),
    );
  }
}

/// Luminous badge showing `HI-RES`, `LOSSLESS`, `OFFLINE`, `SPOTIFY`, or `YT MUSIC`
/// plus optional technical info (e.g. `24-bit / 96kHz • FLAC`).
class HiResGlassBadge extends StatelessWidget {
  const HiResGlassBadge({
    super.key,
    required this.track,
    this.showFullSpec = false,
  });

  final NeodymTrack track;
  final bool showFullSpec;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final quality = track.qualityBadgeLabel;
    final isHiRes = quality == 'HI-RES';
    final isLossless = quality == 'LOSSLESS';
    final isOffline = quality == 'OFFLINE';
    final isSpotify = quality == 'SPOTIFY';
    final isYtMusic = quality == 'YT MUSIC';
    final isAppleMusic = quality == 'APPLE MUSIC';
    final isDeezer = quality == 'DEEZER';
    final isSoundCloud = quality == 'SOUNDCLOUD';
    final isOnlinePlatform =
        isSpotify || isYtMusic || isAppleMusic || isDeezer || isSoundCloud;

    final accent = isHiRes
        ? NeodymColors.hiResGold
        : isLossless || isOffline
        ? NeodymColors.mintGlow
        : isSpotify
        ? const Color(0xFF1DB954)
        : isAppleMusic
        ? const Color(0xFFFA2D48)
        : isDeezer
        ? const Color(0xFFA238FF)
        : isSoundCloud
        ? const Color(0xFFFF5500)
        : isYtMusic
        ? const Color(0xFFFF4D6D)
        : palette.primary;

    final label = quality != null
        ? (showFullSpec ? '$quality  •  ${track.technicalSummary}' : quality)
        : (showFullSpec ? track.technicalSummary : track.effectiveCodec);

    final MusicPlatformBrand? platformBrand = isSpotify
        ? MusicPlatformBrand.spotify
        : isAppleMusic
        ? MusicPlatformBrand.appleMusic
        : isDeezer
        ? MusicPlatformBrand.deezer
        : isSoundCloud
        ? MusicPlatformBrand.soundCloud
        : isYtMusic
        ? MusicPlatformBrand.youtubeMusic
        : null;

    final badgeIcon = isHiRes
        ? Icons.auto_awesome_rounded
        : isLossless
        ? Icons.high_quality_rounded
        : isOffline
        ? Icons.offline_pin_rounded
        : isOnlinePlatform
        ? Icons.wifi_tethering_rounded
        : null;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: showFullSpec ? 11 : 6.5,
        vertical: showFullSpec ? 4.5 : 2.2,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: isHiRes ? 0.24 : 0.16),
            accent.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(showFullSpec ? 12 : 6),
        border: Border.all(
          color: accent.withValues(alpha: isHiRes ? 0.65 : 0.42),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (platformBrand != null) ...[
            MusicPlatformLogo(
              brand: platformBrand,
              size: showFullSpec ? 13 : 10.5,
            ),
            SizedBox(width: showFullSpec ? 5 : 3.5),
          ] else if (badgeIcon != null) ...[
            Icon(
              badgeIcon,
              size: showFullSpec ? 13 : 10,
              color: accent,
            ),
            SizedBox(width: showFullSpec ? 5 : 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontSize: showFullSpec ? 11 : 9.2,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact pill displaying audio codec/format (`FLAC`, `WAV`, `ALAC`, `MP3`, `M4A`).
class FormatBadge extends StatelessWidget {
  const FormatBadge({
    super.key,
    required this.format,
    this.compact = true,
  });

  final String format;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final upper = format.toUpperCase();
    final isLossless = kLosslessCodecs.contains(upper);
    final accent = isLossless ? NeodymColors.mintGlow : palette.primary;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 9,
        vertical: compact ? 2 : 3.5,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: accent.withValues(alpha: 0.38),
          width: 0.8,
        ),
      ),
      child: Text(
        upper,
        style: TextStyle(
          color: accent,
          fontSize: compact ? 9.5 : 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Animated 3-bar neon audio pulse shown on the actively playing track.
class EqualizerPulse extends StatefulWidget {
  const EqualizerPulse({
    super.key,
    required this.isPlaying,
    this.color,
    this.size = 16,
  });

  final bool isPlaying;
  final Color? color;
  final double size;

  @override
  State<EqualizerPulse> createState() => _EqualizerPulseState();
}

class _EqualizerPulseState extends State<EqualizerPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
    if (widget.isPlaying) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant EqualizerPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? NeodymThemeScope.paletteOf(context).primary;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = widget.isPlaying ? _controller.value : 0.25;
        final heights = [
          0.35 + (t * 0.65),
          0.95 - (t * 0.55),
          0.45 + ((1 - t) * 0.55),
        ];
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final factor in heights)
                Container(
                  width: widget.size * 0.2,
                  height: (widget.size * factor).clamp(3.0, widget.size),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Compact YouTube Music-style `[E]` explicit content indicator badge.
class ExplicitBadge extends StatelessWidget {
  const ExplicitBadge({super.key, this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.textMuted.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        'E',
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: size * 0.64,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
    );
  }
}
