import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/theme_settings_service.dart';

/// Adaptive high-performance Neodym card/surface container supporting all 5
/// user-selectable UI styles at 60fps & 120fps with distinct corner geometry:
/// - **Neodym Studio**: crisp studio rounded cards (`10–16px`) & hairline border
/// - **Liquid Glass**: multi-stop translucent sheen gradient (`20–30px`) + luminous border
/// - **AMOLED Pure Black**: pitch-dark `#050608` HUD boxes (`8–12px`) + crisp neon outline
/// - **Material Tonal**: borderless expressive Material 3 tonal squircles (`24–32px`)
/// - **Clean Minimalist**: sharp `4px` architectural flat rectangles + solid `1.2px` border
class LiquidGlassContainer extends StatelessWidget {
  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.adaptRadiusToStyle = true,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.blurSigma,
    this.opacity,
    this.tintColor,
    this.borderColor,
    this.highlighted = false,
    this.enableBlur = false,
    this.isolateRepaint = true,
    this.onTap,
  });

  final Widget child;
  final double borderRadius;
  final bool adaptRadiusToStyle;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final double? blurSigma;
  final double? opacity;
  final Color? tintColor;
  final Color? borderColor;
  final bool highlighted;
  final bool enableBlur;
  final bool isolateRepaint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final style = palette.uiStyle;
    double effectiveRadius = borderRadius;
    if (adaptRadiusToStyle) {
      final isCompactIconBox =
          width != null &&
          height != null &&
          (width! - height!).abs() <= 4 &&
          width! <= 68 &&
          borderRadius >= width! * 0.42;
      if (isCompactIconBox) {
        effectiveRadius = palette.geometry.iconButtonRadius.clamp(
          0.0,
          width! / 2,
        );
      } else {
        effectiveRadius = palette.geometry.resolveCardRadius(borderRadius);
      }
    }
    final radius = BorderRadius.circular(effectiveRadius);

    if (style != NeodymUiStyle.liquidGlass) {
      return _buildSolidOrMinimalSurface(
        palette: palette,
        style: style,
        radius: radius,
      );
    }

    final useBlur = enableBlur && palette.glassBlurEnabled;
    final effectiveBlur = (blurSigma ?? palette.blurSigma).clamp(2.0, 12.0);
    final baseAlpha = (opacity ?? palette.glassOpacity).clamp(0.08, 0.72);

    final baseSurface =
        tintColor ?? (palette.isLight ? Colors.white : palette.surface);

    // High-Performance Glass multi-layer translucent gradient
    final topSheen = palette.isLight
        ? Colors.white.withValues(alpha: (baseAlpha + 0.62).clamp(0.0, 0.96))
        : Color.lerp(baseSurface, Colors.white, 0.12)!.withValues(
            alpha: (baseAlpha + (useBlur ? 0.24 : 0.56)).clamp(0.32, 0.90),
          );
    final midFill = baseSurface.withValues(
      alpha: palette.isLight
          ? (baseAlpha + 0.54).clamp(0.0, 0.94)
          : (baseAlpha + (useBlur ? 0.26 : 0.60)).clamp(0.36, 0.92),
    );
    final bottomTint = Color.lerp(
      baseSurface,
      highlighted ? palette.primary : palette.secondary,
      highlighted ? 0.18 : 0.08,
    )!.withValues(
      alpha: palette.isLight
          ? (baseAlpha + 0.44).clamp(0.0, 0.90)
          : (baseAlpha + (useBlur ? 0.22 : 0.56)).clamp(0.32, 0.88),
    );

    final effectiveBorder =
        borderColor ??
        (highlighted
            ? palette.primary.withValues(alpha: 0.62)
            : palette.isLight
            ? Colors.white.withValues(alpha: 0.82)
            : Colors.white.withValues(alpha: 0.14));

    Widget content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          colors: [topSheen, midFill, bottomTint],
          stops: const [0.0, 0.45, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: effectiveBorder,
          width: highlighted ? 1.2 : 0.9,
        ),
      ),
      child: child,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: content,
        ),
      );
    }

    Widget surface;
    if (useBlur) {
      surface = Container(
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: (palette.isLight ? palette.secondary : Colors.black)
                  .withValues(alpha: palette.isLight ? 0.1 : 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: effectiveBlur,
              sigmaY: effectiveBlur,
            ),
            child: content,
          ),
        ),
      );
    } else {
      surface = Container(
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: highlighted
              ? [
                  BoxShadow(
                    color: palette.primary.withValues(alpha: 0.18),
                    blurRadius: 14,
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: content,
        ),
      );
    }

    return isolateRepaint ? RepaintBoundary(child: surface) : surface;
  }

  Widget _buildSolidOrMinimalSurface({
    required NeodymPalette palette,
    required NeodymUiStyle style,
    required BorderRadius radius,
  }) {
    final Color fill;
    final BorderSide side;
    List<BoxShadow>? shadows;

    switch (style) {
      case NeodymUiStyle.ytMusicModern:
        final base = tintColor ?? palette.surface;
        fill = highlighted
            ? Color.lerp(base, palette.primary, 0.14)!
            : base;
        side = BorderSide(
          color:
              borderColor ??
              (highlighted
                  ? palette.primary.withValues(alpha: 0.62)
                  : palette.borderSubtle),
          width: highlighted ? 1.2 : 0.8,
        );
      case NeodymUiStyle.amoledPureBlack:
        fill = tintColor ?? const Color(0xFF050608);
        side = BorderSide(
          color:
              borderColor ??
              (highlighted
                  ? palette.primary
                  : palette.primary.withValues(alpha: 0.34)),
          width: highlighted ? 1.4 : 1.0,
        );
        if (highlighted) {
          shadows = [
            BoxShadow(
              color: palette.primary.withValues(alpha: 0.22),
              blurRadius: 12,
              spreadRadius: -3,
            ),
          ];
        }
      case NeodymUiStyle.materialTonal:
        final base = tintColor ?? palette.surface;
        fill = Color.lerp(
          base,
          highlighted ? palette.primary : palette.secondary,
          highlighted ? 0.24 : 0.12,
        )!;
        side = (highlighted || borderColor != null)
            ? BorderSide(
                color: borderColor ?? palette.primary.withValues(alpha: 0.65),
                width: 1.2,
              )
            : BorderSide.none;
      case NeodymUiStyle.cleanMinimalist:
      case NeodymUiStyle.liquidGlass:
        fill = tintColor ?? palette.surface;
        side = BorderSide(
          color:
              borderColor ?? (highlighted ? palette.primary : palette.borderSubtle),
          width: 1.2,
        );
    }

    Widget inner = Container(
      width: width,
      height: height,
      padding: padding,
      child: child,
    );

    if (onTap != null) {
      inner = InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: inner,
      );
    }

    final effectiveFill = palette.hasCustomWallpaper
        ? fill.withValues(alpha: 0.82)
        : fill;

    Widget material = Material(
      color: effectiveFill,
      shape: RoundedRectangleBorder(borderRadius: radius, side: side),
      clipBehavior: Clip.antiAlias,
      child: inner,
    );

    if (shadows != null) {
      material = DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: shadows),
        child: material,
      );
    }

    final wrapped = Padding(
      padding: margin ?? EdgeInsets.zero,
      child: material,
    );
    return isolateRepaint ? RepaintBoundary(child: wrapped) : wrapped;
  }
}
