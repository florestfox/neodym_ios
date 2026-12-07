import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/now_playing_sheet.dart';

/// Interactive top-of-screen Dynamic Island music capsule respecting [SafeArea]:
/// - Controlled via [NeodymThemeController.dynamicIslandNotifier] (On/Off)
/// - Collapsed: circular album art, smooth scrolling song title, 3 animated mini bars
/// - Expanded (on tap): smooth [AnimatedContainer] with album art, title/artist,
///   isolated interactive seekbar, and Previous / Play-Pause / Next controls
/// - Tap outside expanded capsule to collapse cleanly back to pill mode.
class NeodymDynamicIsland extends StatefulWidget {
  const NeodymDynamicIsland({
    super.key,
    required this.controller,
    this.onNavigateToArtist,
  });

  final NeodymController controller;
  final VoidCallback? onNavigateToArtist;

  @override
  State<NeodymDynamicIsland> createState() => _NeodymDynamicIslandState();
}

class _NeodymDynamicIslandState extends State<NeodymDynamicIsland> {
  bool _expanded = false;

  void _collapse() {
    if (_expanded) {
      setState(() => _expanded = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeController = NeodymThemeScope.of(context);
    final handler = widget.controller.audioHandler;

    return ValueListenableBuilder<bool>(
      valueListenable: themeController.dynamicIslandNotifier,
      builder: (context, enabled, _) {
        if (!enabled) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<NeodymTrack?>(
          stream: handler.currentTrackStream,
          initialData: handler.currentTrack,
          builder: (context, snapshot) {
            final track = snapshot.data;
            if (track == null) {
              return const SizedBox.shrink();
            }

            final palette = NeodymThemeScope.paletteOf(context);
            final style = palette.uiStyle;
            final screenWidth = MediaQuery.sizeOf(context).width;
            final expandedWidth = (screenWidth - 28).clamp(276.0, 392.0);
            final double capsuleRadius = switch (style) {
              NeodymUiStyle.ytMusicModern => _expanded ? 24.0 : 22.0,
              NeodymUiStyle.liquidGlass => _expanded ? 30.0 : 999.0,
              NeodymUiStyle.amoledPureBlack => _expanded ? 14.0 : 10.0,
              NeodymUiStyle.materialTonal => _expanded ? 28.0 : 20.0,
              NeodymUiStyle.cleanMinimalist => _expanded ? 6.0 : 4.0,
            };
            final Color capsuleFill = switch (style) {
              NeodymUiStyle.ytMusicModern => const Color(0xFF0B0C10),
              NeodymUiStyle.liquidGlass =>
                palette.surface.withValues(alpha: 0.90),
              NeodymUiStyle.amoledPureBlack => Colors.black,
              NeodymUiStyle.materialTonal =>
                Color.lerp(palette.surface, palette.primary, 0.18)!,
              NeodymUiStyle.cleanMinimalist => palette.surface,
            };
            final Color capsuleBorder = switch (style) {
              NeodymUiStyle.amoledPureBlack => palette.primary,
              NeodymUiStyle.cleanMinimalist => palette.borderSubtle,
              NeodymUiStyle.materialTonal =>
                palette.primary.withValues(alpha: 0.25),
              NeodymUiStyle.ytMusicModern || NeodymUiStyle.liquidGlass =>
                palette.primary.withValues(alpha: _expanded ? 0.55 : 0.38),
            };

            return Stack(
              fit: StackFit.expand,
              children: [
                if (_expanded)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _collapse,
                      child: const SizedBox.expand(),
                    ),
                  ),
                SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: RepaintBoundary(
                        child: GestureDetector(
                          onTap: _expanded
                              ? null
                              : () => setState(() => _expanded = true),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            width: _expanded ? expandedWidth : 232,
                            padding: _expanded
                                ? const EdgeInsets.fromLTRB(14, 12, 14, 10)
                                : const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                            decoration: BoxDecoration(
                              color: capsuleFill,
                              borderRadius: BorderRadius.circular(
                                capsuleRadius,
                              ),
                              border: Border.all(
                                color: capsuleBorder,
                                width: style == NeodymUiStyle.amoledPureBlack
                                    ? 1.3
                                    : (style == NeodymUiStyle.cleanMinimalist
                                          ? 1.2
                                          : 1.0),
                              ),
                              boxShadow: style == NeodymUiStyle.cleanMinimalist
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.52,
                                        ),
                                        blurRadius: _expanded ? 24 : 14,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: _expanded
                                ? _buildExpandedContent(context, track)
                                : _buildCollapsedContent(context, track),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCollapsedContent(BuildContext context, NeodymTrack track) {
    final handler = widget.controller.audioHandler;
    final palette = NeodymThemeScope.paletteOf(context);

    final style = palette.uiStyle;
    final useLightInk =
        palette.isLight &&
        style != NeodymUiStyle.ytMusicModern &&
        style != NeodymUiStyle.amoledPureBlack;
    final artRadius = switch (style) {
      NeodymUiStyle.cleanMinimalist => 3.0,
      NeodymUiStyle.amoledPureBlack => 6.0,
      NeodymUiStyle.ytMusicModern ||
      NeodymUiStyle.liquidGlass ||
      NeodymUiStyle.materialTonal => 13.0,
    };

    return SizedBox(
      height: 28,
      child: Row(
        children: [
          NeodymArtwork(
            id: track.id,
            artworkUrl: track.artworkUrl,
            localArtworkPath: track.localArtworkPath,
            size: 26,
            borderRadius: artRadius,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: RepaintBoundary(
              child: StreamBuilder<bool>(
                stream: handler.playingStream,
                initialData: handler.isPlaying,
                builder: (context, snap) {
                  return _SmoothMarqueeTitle(
                    text: track.title,
                    isPlaying: snap.data ?? false,
                    style: TextStyle(
                      color: useLightInk ? palette.textPrimary : Colors.white,
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          RepaintBoundary(
            child: StreamBuilder<bool>(
              stream: handler.playingStream,
              initialData: handler.isPlaying,
              builder: (context, snap) {
                return _IslandThreeBarVisualizer(
                  isPlaying: snap.data ?? false,
                  accentColor: palette.primary,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedContent(BuildContext context, NeodymTrack track) {
    final l10n = context.l10n;
    final handler = widget.controller.audioHandler;
    final palette = NeodymThemeScope.paletteOf(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: () {
                _collapse();
                NowPlayingSheet.show(
                  context,
                  widget.controller,
                  onNavigateToArtist: widget.onNavigateToArtist,
                );
              },
              child: NeodymArtwork(
                id: track.id,
                artworkUrl: track.artworkUrl,
                localArtworkPath: track.localArtworkPath,
                size: 48,
                borderRadius: 14,
                showGlow: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  _collapse();
                  NowPlayingSheet.show(
                    context,
                    widget.controller,
                    onNavigateToArtist: widget.onNavigateToArtist,
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.68),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _collapse,
              icon: Icon(
                Icons.keyboard_arrow_up_rounded,
                color: Colors.white.withValues(alpha: 0.72),
                size: 22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        RepaintBoundary(
          child: _IslandInteractiveSeekbar(
            handler: handler,
            accentColor: palette.primary,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: l10n.previousTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: handler.skipToPrevious,
              icon: const Icon(
                Icons.skip_previous_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            StreamBuilder<bool>(
              stream: handler.playingStream,
              initialData: handler.isPlaying,
              builder: (context, snap) {
                final playing = snap.data ?? false;
                return IconButton(
                  tooltip: playing ? l10n.pauseTooltip : l10n.playTooltip,
                  onPressed: handler.togglePlayPause,
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: palette.primary,
                    size: 32,
                  ),
                );
              },
            ),
            const SizedBox(width: 16),
            IconButton(
              tooltip: l10n.nextTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: handler.skipToNext,
              icon: const Icon(
                Icons.skip_next_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _IslandInteractiveSeekbar extends StatefulWidget {
  const _IslandInteractiveSeekbar({
    required this.handler,
    required this.accentColor,
  });

  final NeodymAudioHandler handler;
  final Color accentColor;

  @override
  State<_IslandInteractiveSeekbar> createState() =>
      _IslandInteractiveSeekbarState();
}

class _IslandInteractiveSeekbarState extends State<_IslandInteractiveSeekbar> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PositionData>(
      stream: widget.handler.positionDataStream,
      initialData: PositionData.zero,
      builder: (context, snap) {
        final data = snap.data ?? PositionData.zero;
        final totalMs = data.duration.inMilliseconds.toDouble();
        final currentMs = (_dragValue ?? data.position.inMilliseconds.toDouble())
            .clamp(0.0, totalMs > 0 ? totalMs : 1.0);
        final elapsed = Duration(milliseconds: currentMs.round());
        final remaining = Duration(
          milliseconds: math.max(0, (totalMs - currentMs).round()),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                activeTrackColor: widget.accentColor,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                thumbColor: Colors.white,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
              ),
              child: Slider(
                value: currentMs,
                min: 0,
                max: totalMs > 0 ? totalMs : 1.0,
                onChanged: (v) => setState(() => _dragValue = v),
                onChangeEnd: (v) {
                  setState(() => _dragValue = null);
                  widget.handler.seek(Duration(milliseconds: v.round()));
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatDuration(elapsed),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '-${formatDuration(remaining)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Lightweight 3-bar audio visualizer inside collapsed Dynamic Island.
class _IslandThreeBarVisualizer extends StatefulWidget {
  const _IslandThreeBarVisualizer({
    required this.isPlaying,
    required this.accentColor,
  });

  final bool isPlaying;
  final Color accentColor;

  @override
  State<_IslandThreeBarVisualizer> createState() =>
      _IslandThreeBarVisualizerState();
}

class _IslandThreeBarVisualizerState extends State<_IslandThreeBarVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) {
      _anim.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _IslandThreeBarVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_anim.isAnimating) {
      _anim.repeat();
    } else if (!widget.isPlaying && _anim.isAnimating) {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _anim.value * math.pi * 2;
        final h1 = widget.isPlaying ? 6 + 9 * (0.5 + 0.5 * math.sin(t)) : 6.0;
        final h2 = widget.isPlaying
            ? 8 + 10 * (0.5 + 0.5 * math.sin(t + 1.8))
            : 10.0;
        final h3 = widget.isPlaying
            ? 5 + 9 * (0.5 + 0.5 * math.sin(t + 3.4))
            : 7.0;

        return SizedBox(
          width: 18,
          height: 18,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _bar(h1),
              _bar(h2),
              _bar(h3),
            ],
          ),
        );
      },
    );
  }

  Widget _bar(double height) {
    return Container(
      width: 3.4,
      height: height,
      decoration: BoxDecoration(
        color: widget.accentColor,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// Smooth gentle marquee / horizontal slide for long titles in collapsed capsule.
class _SmoothMarqueeTitle extends StatefulWidget {
  const _SmoothMarqueeTitle({
    required this.text,
    required this.style,
    this.isPlaying = true,
  });

  final String text;
  final TextStyle style;
  final bool isPlaying;

  @override
  State<_SmoothMarqueeTitle> createState() => _SmoothMarqueeTitleState();
}

class _SmoothMarqueeTitleState extends State<_SmoothMarqueeTitle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
    if (widget.isPlaying && widget.text.length > 16) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _SmoothMarqueeTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldAnimate = widget.isPlaying && widget.text.length > 16;
    if (oldWidget.text != widget.text) {
      if (shouldAnimate) {
        _controller
          ..reset()
          ..repeat(reverse: true);
      } else {
        _controller.stop();
        _controller.value = 0;
      }
    } else if (oldWidget.isPlaying != widget.isPlaying) {
      if (shouldAnimate && !_controller.isAnimating) {
        _controller.repeat(reverse: true);
      } else if (!shouldAnimate && _controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.length <= 16) {
      return Text(
        widget.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.style,
      );
    }

    return ClipRect(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final dx = -(_controller.value * 44.0);
          return Transform.translate(
            offset: Offset(dx, 0),
            child: child,
          );
        },
        child: Text(
          widget.text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: widget.style,
        ),
      ),
    );
  }
}
