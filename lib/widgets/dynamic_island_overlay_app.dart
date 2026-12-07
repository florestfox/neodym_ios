import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/dynamic_island_overlay_service.dart';

/// Standalone lightweight widget tree rendered inside the Android system
/// overlay (`overlayMain`) when Neodym is on the phone Home Screen.
class NeodymDynamicIslandOverlayApp extends StatefulWidget {
  const NeodymDynamicIslandOverlayApp({super.key});

  @override
  State<NeodymDynamicIslandOverlayApp> createState() =>
      _NeodymDynamicIslandOverlayAppState();
}

class _NeodymDynamicIslandOverlayAppState
    extends State<NeodymDynamicIslandOverlayApp> {
  ReceivePort? _port;
  StreamSubscription<dynamic>? _channelSub;

  String _title = 'Neodym';
  String _artist = 'Playing in background';
  bool _isPlaying = true;
  bool _expanded = false;
  String? _artUrl;
  Uint8List? _artBytes;
  String? _lastArtBase64;
  Color _accent = const Color(0xFF00E5FF);

  @override
  void initState() {
    super.initState();
    final port = ReceivePort();
    _port = port;
    IsolateNameServer.removePortNameMapping(NeodymIslandPorts.overlay);
    IsolateNameServer.registerPortWithName(
      port.sendPort,
      NeodymIslandPorts.overlay,
    );
    port.listen(_onIncomingPayload);

    _channelSub = FlutterOverlayWindow.overlayListener.listen(
      _onIncomingPayload,
    );

    _sendCommand('ready');
  }

  void _onIncomingPayload(dynamic raw) {
    if (raw is! Map || !mounted) return;
    final type = raw['type']?.toString();
    if (type == 'collapse') {
      if (_expanded) {
        setState(() => _expanded = false);
      }
      return;
    }
    if (type != 'state') return;

    final nextBase64 = raw['artBase64'] as String?;
    Uint8List? decodedBytes = _artBytes;
    if (nextBase64 != _lastArtBase64) {
      _lastArtBase64 = nextBase64;
      if (nextBase64 != null && nextBase64.isNotEmpty) {
        try {
          decodedBytes = base64Decode(nextBase64);
        } catch (_) {
          decodedBytes = null;
        }
      } else {
        decodedBytes = null;
      }
    }

    final rawAccent = raw['accent'];
    setState(() {
      _title = (raw['title'] as String?) ?? 'Neodym';
      _artist = (raw['artist'] as String?) ?? '';
      _isPlaying = (raw['playing'] as bool?) ?? false;
      _artUrl = raw['artUrl'] as String?;
      _artBytes = decodedBytes;
      if (rawAccent is int) {
        _accent = Color(rawAccent);
      }
    });
  }

  void _sendCommand(String cmd) {
    final msg = <String, Object>{'cmd': cmd};
    try {
      final mainPort = IsolateNameServer.lookupPortByName(
        NeodymIslandPorts.main,
      );
      if (mainPort != null) {
        mainPort.send(msg);
        return;
      }
    } catch (_) {}
    try {
      unawaited(FlutterOverlayWindow.shareData(msg));
    } catch (_) {}
  }

  Future<void> _setExpanded(bool expand) async {
    if (_expanded == expand) return;
    setState(() => _expanded = expand);
    try {
      await FlutterOverlayWindow.resizeOverlay(
        expand
            ? NeodymIslandSizes.expandedWidthDp
            : NeodymIslandSizes.collapsedWidthDp,
        expand
            ? NeodymIslandSizes.expandedHeightDp
            : NeodymIslandSizes.collapsedHeightDp,
        false,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    IsolateNameServer.removePortNameMapping(NeodymIslandPorts.overlay);
    _port?.close();
    _channelSub?.cancel();
    super.dispose();
  }

  Widget _buildThumb(double size, double radius) {
    Widget inner;
    if (_artBytes != null && _artBytes!.isNotEmpty) {
      inner = Image.memory(
        _artBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
      );
    } else if (_artUrl != null && _artUrl!.startsWith('http')) {
      inner = Image.network(
        _artUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallbackIcon(size),
      );
    } else {
      inner = _fallbackIcon(size);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: size, height: size, child: inner),
    );
  }

  Widget _fallbackIcon(double size) {
    return Container(
      width: size,
      height: size,
      color: const Color(0xFF151B2C),
      child: Icon(Icons.graphic_eq_rounded, color: _accent, size: size * 0.56),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        color: Colors.transparent,
        child: Center(
          child: GestureDetector(
            onTap: _expanded ? null : () => _setExpanded(true),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              padding: _expanded
                  ? const EdgeInsets.fromLTRB(14, 12, 12, 10)
                  : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF06070B),
                borderRadius: BorderRadius.circular(_expanded ? 26 : 24),
                border: Border.all(
                  color: _accent.withValues(alpha: _expanded ? 0.65 : 0.45),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.58),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _expanded ? _buildExpanded() : _buildCollapsed(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsed() {
    return Row(
      children: [
        _buildThumb(28, 14),
        const SizedBox(width: 9),
        Expanded(
          child: _OverlayMarqueeText(
            text: _title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _OverlayMiniBars(isPlaying: _isPlaying, color: _accent),
      ],
    );
  }

  Widget _buildExpanded() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: () => _sendCommand('open'),
              child: _buildThumb(44, 12),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: GestureDetector(
                onTap: () => _sendCommand('open'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.70),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _setExpanded(false),
              icon: Icon(
                Icons.keyboard_arrow_up_rounded,
                color: Colors.white.withValues(alpha: 0.75),
                size: 22,
              ),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _sendCommand('prev'),
              icon: const Icon(
                Icons.skip_previous_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() => _isPlaying = !_isPlaying);
                _sendCommand('toggle');
              },
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _accent,
                ),
                child: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: _accent.computeLuminance() > 0.42
                      ? const Color(0xFF06080E)
                      : Colors.white,
                  size: 26,
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _sendCommand('next'),
              icon: const Icon(
                Icons.skip_next_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _sendCommand('open'),
              icon: Icon(
                Icons.open_in_new_rounded,
                color: _accent,
                size: 20,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OverlayMiniBars extends StatefulWidget {
  const _OverlayMiniBars({required this.isPlaying, required this.color});

  final bool isPlaying;
  final Color color;

  @override
  State<_OverlayMiniBars> createState() => _OverlayMiniBarsState();
}

class _OverlayMiniBarsState extends State<_OverlayMiniBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) _anim.repeat();
  }

  @override
  void didUpdateWidget(covariant _OverlayMiniBars oldWidget) {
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
        final h1 = widget.isPlaying ? 5 + 9 * (0.5 + 0.5 * math.sin(t)) : 6.0;
        final h2 = widget.isPlaying
            ? 7 + 10 * (0.5 + 0.5 * math.sin(t + 1.8))
            : 10.0;
        final h3 = widget.isPlaying
            ? 5 + 9 * (0.5 + 0.5 * math.sin(t + 3.4))
            : 6.0;
        return SizedBox(
          width: 16,
          height: 18,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final h in [h1, h2, h3])
                Container(
                  width: 3.2,
                  height: h,
                  decoration: BoxDecoration(
                    color: widget.color,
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

class _OverlayMarqueeText extends StatefulWidget {
  const _OverlayMarqueeText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<_OverlayMarqueeText> createState() => _OverlayMarqueeTextState();
}

class _OverlayMarqueeTextState extends State<_OverlayMarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    if (widget.text.length > 18) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _OverlayMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      if (widget.text.length > 18) {
        _ctrl
          ..reset()
          ..repeat(reverse: true);
      } else {
        _ctrl.stop();
        _ctrl.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.length <= 18) {
      return Text(
        widget.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.style,
      );
    }
    return ClipRect(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) => Transform.translate(
          offset: Offset(-(_ctrl.value * 48.0), 0),
          child: child,
        ),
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
