import 'package:material_ui/material_ui.dart';

/// 5 selectable structural UI styles across the entire Neodym interface.
/// Each style defines its own distinct layout geometry, corner radius language,
/// navigation bar form factor, mini-player shape, and surface treatment.
enum NeodymUiStyle {
  ytMusicModern('Neodym Studio'),
  liquidGlass('Liquid Glass'),
  amoledPureBlack('AMOLED Pure Black'),
  materialTonal('Material Tonal'),
  cleanMinimalist('Clean Minimalist');

  const NeodymUiStyle(this.label);

  final String label;

  /// Returns the distinct structural layout & shape specification for this UI style.
  NeodymStyleGeometry get geometry {
    return switch (this) {
      NeodymUiStyle.ytMusicModern => const NeodymStyleGeometry(
        chipRadius: 8.0,
        artworkRadius: 8.0,
        heroArtworkRadius: 16.0,
        searchBarRadius: 999.0,
        fabRadius: 14.0,
        iconButtonRadius: 999.0,
        miniPlayerRadius: 12.0,
        navBarDocked: true,
        navBarRadius: 0.0,
        cardRadiusScale: 0.72,
        minCardRadius: 10.0,
        maxCardRadius: 16.0,
      ),
      NeodymUiStyle.liquidGlass => const NeodymStyleGeometry(
        chipRadius: 999.0,
        artworkRadius: 16.0,
        heroArtworkRadius: 28.0,
        searchBarRadius: 999.0,
        fabRadius: 999.0,
        iconButtonRadius: 999.0,
        miniPlayerRadius: 999.0,
        navBarDocked: false,
        navBarRadius: 999.0,
        cardRadiusScale: 1.18,
        minCardRadius: 20.0,
        maxCardRadius: 30.0,
      ),
      NeodymUiStyle.amoledPureBlack => const NeodymStyleGeometry(
        chipRadius: 8.0,
        artworkRadius: 6.0,
        heroArtworkRadius: 10.0,
        searchBarRadius: 10.0,
        fabRadius: 10.0,
        iconButtonRadius: 10.0,
        miniPlayerRadius: 10.0,
        navBarDocked: false,
        navBarRadius: 12.0,
        cardRadiusScale: 0.50,
        minCardRadius: 8.0,
        maxCardRadius: 12.0,
      ),
      NeodymUiStyle.materialTonal => const NeodymStyleGeometry(
        chipRadius: 16.0,
        artworkRadius: 18.0,
        heroArtworkRadius: 44.0,
        searchBarRadius: 28.0,
        fabRadius: 20.0,
        iconButtonRadius: 16.0,
        miniPlayerRadius: 28.0,
        navBarDocked: true,
        navBarRadius: 26.0,
        cardRadiusScale: 1.35,
        minCardRadius: 24.0,
        maxCardRadius: 32.0,
      ),
      NeodymUiStyle.cleanMinimalist => const NeodymStyleGeometry(
        chipRadius: 4.0,
        artworkRadius: 3.0,
        heroArtworkRadius: 4.0,
        searchBarRadius: 4.0,
        fabRadius: 4.0,
        iconButtonRadius: 4.0,
        miniPlayerRadius: 4.0,
        navBarDocked: true,
        navBarRadius: 0.0,
        fixedCardRadius: 4.0,
      ),
    };
  }
}

/// Immutable structural geometry specification per [NeodymUiStyle] so each
/// interface style transforms physical component shapes across the entire app.
class NeodymStyleGeometry {
  const NeodymStyleGeometry({
    required this.chipRadius,
    required this.artworkRadius,
    required this.heroArtworkRadius,
    required this.searchBarRadius,
    required this.fabRadius,
    required this.iconButtonRadius,
    required this.miniPlayerRadius,
    required this.navBarDocked,
    required this.navBarRadius,
    this.cardRadiusScale = 1.0,
    this.minCardRadius = 4.0,
    this.maxCardRadius = 32.0,
    this.fixedCardRadius,
  });

  final double chipRadius;
  final double artworkRadius;
  final double heroArtworkRadius;
  final double searchBarRadius;
  final double fabRadius;
  final double iconButtonRadius;
  final double miniPlayerRadius;
  final bool navBarDocked;
  final double navBarRadius;
  final double cardRadiusScale;
  final double minCardRadius;
  final double maxCardRadius;
  final double? fixedCardRadius;

  /// Resolves an adaptive card/container corner radius for the active UI style.
  double resolveCardRadius(double requested) {
    if (fixedCardRadius != null) return fixedCardRadius!;
    if (requested >= 100.0) return requested;
    return (requested * cardRadiusScale).clamp(minCardRadius, maxCardRadius);
  }
}

/// Built-in color theme presets selectable in "Theme & Appearance".
enum NeodymThemePreset {
  neodymCyan(
    label: 'Neodym Cyan',
    subtitle: 'Futuristic obsidian & electric cyan',
    primary: Color(0xFF00E5FF),
    secondary: Color(0xFF8B5CF6),
    tertiary: Color(0xFFFF2E93),
    backgroundTop: Color(0xFF0A1428),
    backgroundMid: Color(0xFF06080E),
    backgroundBottom: Color(0xFF0D0B1D),
    surface: Color(0xFF131B2E),
    isLight: false,
  ),
  terracottaSunset(
    label: 'Sunset Terracotta',
    subtitle: 'Neodym amber & warm sunset terracotta',
    primary: Color(0xFFE8744F),
    secondary: Color(0xFFF5B041),
    tertiary: Color(0xFFFF6B8B),
    backgroundTop: Color(0xFF231312),
    backgroundMid: Color(0xFF110A0A),
    backgroundBottom: Color(0xFF1C100C),
    surface: Color(0xFF261715),
    isLight: false,
  ),
  deepViolet(
    label: 'Deep Violet',
    subtitle: 'Midnight amethyst & neon magenta',
    primary: Color(0xFFA855F7),
    secondary: Color(0xFFEC4899),
    tertiary: Color(0xFF38BDF8),
    backgroundTop: Color(0xFF1B0F2E),
    backgroundMid: Color(0xFF0A0614),
    backgroundBottom: Color(0xFF160A24),
    surface: Color(0xFF1F1434),
    isLight: false,
  ),
  emeraldGlass(
    label: 'Emerald Glass',
    subtitle: 'Luminous jade & glacial teal',
    primary: Color(0xFF10F5A0),
    secondary: Color(0xFF06B6D4),
    tertiary: Color(0xFFA7F3D0),
    backgroundTop: Color(0xFF08201B),
    backgroundMid: Color(0xFF050D0C),
    backgroundBottom: Color(0xFF071A1E),
    surface: Color(0xFF0F2420),
    isLight: false,
  ),
  obsidianDark(
    label: 'Obsidian Dark',
    subtitle: 'Pure monochrome stealth glass',
    primary: Color(0xFFE2E8F0),
    secondary: Color(0xFF94A3B8),
    tertiary: Color(0xFF38BDF8),
    backgroundTop: Color(0xFF14161B),
    backgroundMid: Color(0xFF060709),
    backgroundBottom: Color(0xFF0E1014),
    surface: Color(0xFF171A21),
    isLight: false,
  ),
  crystalLight(
    label: 'Crystal Light',
    subtitle: 'Frosted daylight crystal & sapphire',
    primary: Color(0xFF0284C7),
    secondary: Color(0xFF6366F1),
    tertiary: Color(0xFFEC4899),
    backgroundTop: Color(0xFFE0F2FE),
    backgroundMid: Color(0xFFF1F5F9),
    backgroundBottom: Color(0xFFEDE9FE),
    surface: Color(0xFFFFFFFF),
    isLight: true,
  );

  const NeodymThemePreset({
    required this.label,
    required this.subtitle,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.backgroundTop,
    required this.backgroundMid,
    required this.backgroundBottom,
    required this.surface,
    required this.isLight,
  });

  final String label;
  final String subtitle;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color backgroundTop;
  final Color backgroundMid;
  final Color backgroundBottom;
  final Color surface;
  final bool isLight;
}

/// Quick presets for glass blur intensity (capped at 12px for locked 120fps).
enum GlassBlurLevel {
  low(label: 'Low', sigma: 6),
  medium(label: 'Medium', sigma: 9),
  ultraFrost(label: 'Ultra Frost', sigma: 12);

  const GlassBlurLevel({required this.label, required this.sigma});

  final String label;
  final double sigma;

  static GlassBlurLevel nearest(double sigma) {
    if (sigma <= 7.5) return GlassBlurLevel.low;
    if (sigma <= 10.5) return GlassBlurLevel.medium;
    return GlassBlurLevel.ultraFrost;
  }
}

/// Selectable audio visualizer styles in the Now Playing screen.
enum VisualizerStyle {
  glowingWave(
    label: 'Glowing Wave',
    description: 'Gelombang neon cair bercahaya',
  ),
  spectrumBars(
    label: 'Spectrum Bars',
    description: 'Batang spektrum frekuensi futuristik',
  ),
  circularPulse(
    label: 'Circular Pulse',
    description: 'Denyut cincin energi konsentris',
  );

  const VisualizerStyle({
    required this.label,
    required this.description,
  });

  final String label;
  final String description;
}

/// Equalizer presets with 5-band target curves in dB (-12..+12).
enum EqualizerPreset {
  flat('Flat', [0.0, 0.0, 0.0, 0.0, 0.0]),
  classical('Classical', [4.0, 2.5, -1.0, 2.5, 4.5]),
  jazz('Jazz', [3.5, 2.0, -1.5, 2.0, 4.0]),
  rock('Rock', [5.0, 2.0, -1.5, 3.0, 5.0]),
  pop('Pop', [-1.5, 2.5, 4.5, 2.5, -1.0]),
  hipHop('Hip-Hop', [6.0, 4.0, 0.0, 1.5, 3.5]),
  heavyMetal('Heavy Metal', [5.5, 1.5, 3.5, 4.5, 3.0]);

  const EqualizerPreset(this.label, this.gainsDb);

  final String label;
  final List<double> gainsDb;
}

/// Persisted appearance, UI Style, Custom Palette, Wallpaper, Dynamic Island,
/// Canvas, and DSP preferences.
class NeodymThemeSettings {
  const NeodymThemeSettings({
    this.uiStyle = NeodymUiStyle.ytMusicModern,
    this.dynamicIslandEnabled = true,
    this.animatedArtworkEnabled = true,
    this.preset = NeodymThemePreset.neodymCyan,
    this.adaptiveAlbumGlow = true,
    this.useCustomColors = false,
    this.customPrimary = const Color(0xFFFF3B7F),
    this.customSecondary = const Color(0xFF7C4DFF),
    this.customIsLight = false,
    this.customWallpaperPath,
    this.wallpaperDimOpacity = 0.56,
    this.wallpaperBlurSigma = 0.0,
    this.glassBlurEnabled = false,
    this.blurSigma = 10.0,
    this.glassOpacity = 0.22,
    this.visualizerStyle = VisualizerStyle.glowingWave,
    this.hiResDirectMode = false,
    this.eqPreset = EqualizerPreset.flat,
    this.eqBandGains = const [0.0, 0.0, 0.0, 0.0, 0.0],
    this.bassBoost = 0.2,
    this.reverb = 0.1,
    this.virtualizer = 0.15,
  });

  final NeodymUiStyle uiStyle;
  final bool dynamicIslandEnabled;
  final bool animatedArtworkEnabled;
  final NeodymThemePreset preset;
  final bool adaptiveAlbumGlow;
  final bool useCustomColors;
  final Color customPrimary;
  final Color customSecondary;
  final bool customIsLight;
  final String? customWallpaperPath;
  final double wallpaperDimOpacity;
  final double wallpaperBlurSigma;
  final bool glassBlurEnabled;
  final double blurSigma;
  final double glassOpacity;
  final VisualizerStyle visualizerStyle;

  final bool hiResDirectMode;
  final EqualizerPreset eqPreset;
  final List<double> eqBandGains;
  final double bassBoost;
  final double reverb;
  final double virtualizer;

  /// Human-readable active color label (`Custom #RRGGBB` or preset name).
  String get activeColorLabel {
    if (useCustomColors) {
      final hex = customPrimary
          .toARGB32()
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2)
          .toUpperCase();
      return 'Custom #$hex';
    }
    return preset.label;
  }

  NeodymThemeSettings copyWith({
    NeodymUiStyle? uiStyle,
    bool? dynamicIslandEnabled,
    bool? animatedArtworkEnabled,
    NeodymThemePreset? preset,
    bool? adaptiveAlbumGlow,
    bool? useCustomColors,
    Color? customPrimary,
    Color? customSecondary,
    bool? customIsLight,
    String? customWallpaperPath,
    bool clearWallpaper = false,
    double? wallpaperDimOpacity,
    double? wallpaperBlurSigma,
    bool? glassBlurEnabled,
    double? blurSigma,
    double? glassOpacity,
    VisualizerStyle? visualizerStyle,
    bool? hiResDirectMode,
    EqualizerPreset? eqPreset,
    List<double>? eqBandGains,
    double? bassBoost,
    double? reverb,
    double? virtualizer,
  }) {
    return NeodymThemeSettings(
      uiStyle: uiStyle ?? this.uiStyle,
      dynamicIslandEnabled: dynamicIslandEnabled ?? this.dynamicIslandEnabled,
      animatedArtworkEnabled:
          animatedArtworkEnabled ?? this.animatedArtworkEnabled,
      preset: preset ?? this.preset,
      adaptiveAlbumGlow: adaptiveAlbumGlow ?? this.adaptiveAlbumGlow,
      useCustomColors: useCustomColors ?? this.useCustomColors,
      customPrimary: customPrimary ?? this.customPrimary,
      customSecondary: customSecondary ?? this.customSecondary,
      customIsLight: customIsLight ?? this.customIsLight,
      customWallpaperPath: clearWallpaper
          ? null
          : (customWallpaperPath ?? this.customWallpaperPath),
      wallpaperDimOpacity: wallpaperDimOpacity ?? this.wallpaperDimOpacity,
      wallpaperBlurSigma: wallpaperBlurSigma ?? this.wallpaperBlurSigma,
      glassBlurEnabled: glassBlurEnabled ?? this.glassBlurEnabled,
      blurSigma: blurSigma ?? this.blurSigma,
      glassOpacity: glassOpacity ?? this.glassOpacity,
      visualizerStyle: visualizerStyle ?? this.visualizerStyle,
      hiResDirectMode: hiResDirectMode ?? this.hiResDirectMode,
      eqPreset: eqPreset ?? this.eqPreset,
      eqBandGains: eqBandGains ?? this.eqBandGains,
      bassBoost: bassBoost ?? this.bassBoost,
      reverb: reverb ?? this.reverb,
      virtualizer: virtualizer ?? this.virtualizer,
    );
  }
}

/// Active resolved color palette taking into account selected UI Style,
/// manual custom colors or preset, Dynamic Thumbnail Color, and optional
/// personal photo wallpaper backdrop.
class NeodymPalette {
  const NeodymPalette({
    required this.uiStyle,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.backgroundTop,
    required this.backgroundMid,
    required this.backgroundBottom,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.borderSubtle,
    required this.isLight,
    required this.glassBlurEnabled,
    required this.blurSigma,
    required this.glassOpacity,
    this.customWallpaperPath,
    this.wallpaperDimOpacity = 0.56,
    this.wallpaperBlurSigma = 0.0,
  });

  final NeodymUiStyle uiStyle;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color backgroundTop;
  final Color backgroundMid;
  final Color backgroundBottom;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color borderSubtle;
  final bool isLight;
  final bool glassBlurEnabled;
  final double blurSigma;
  final double glassOpacity;
  final String? customWallpaperPath;
  final double wallpaperDimOpacity;
  final double wallpaperBlurSigma;

  bool get hasCustomWallpaper =>
      customWallpaperPath != null && customWallpaperPath!.isNotEmpty;

  NeodymStyleGeometry get geometry => uiStyle.geometry;

  Color get onPrimary =>
      primary.computeLuminance() > 0.42 ? const Color(0xFF06080E) : Colors.white;

  LinearGradient get primaryGradient => LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  LinearGradient get scaffoldGradient {
    if (hasCustomWallpaper) {
      final dim = wallpaperDimOpacity.clamp(0.15, 0.88);
      return LinearGradient(
        colors: [
          backgroundTop.withValues(alpha: (dim * 0.88).clamp(0.10, 0.92)),
          backgroundMid.withValues(alpha: dim),
          backgroundBottom.withValues(alpha: (dim * 1.06).clamp(0.15, 0.95)),
        ],
        stops: const [0.0, 0.48, 1.0],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
    }
    return LinearGradient(
      colors: [backgroundTop, backgroundMid, backgroundBottom],
      stops: const [0.0, 0.48, 1.0],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  factory NeodymPalette.resolve(
    NeodymThemeSettings settings, {
    Color? adaptivePrimary,
    Color? adaptiveSecondary,
  }) {
    final p = settings.preset;
    final style = settings.uiStyle;
    final forceDark = style == NeodymUiStyle.amoledPureBlack;
    final baseLight = settings.useCustomColors
        ? settings.customIsLight
        : p.isLight;
    final effectiveLight = !forceDark && baseLight;

    final useAdaptive = settings.adaptiveAlbumGlow && adaptivePrimary != null;

    final basePrimary = settings.useCustomColors
        ? settings.customPrimary
        : p.primary;
    final baseSecondary = settings.useCustomColors
        ? settings.customSecondary
        : p.secondary;

    final resolvedPrimary = useAdaptive ? adaptivePrimary : basePrimary;
    final resolvedSecondary = useAdaptive
        ? (adaptiveSecondary ??
              Color.lerp(adaptivePrimary, baseSecondary, 0.45)!)
        : baseSecondary;
    final resolvedTertiary = settings.useCustomColors
        ? Color.lerp(resolvedPrimary, resolvedSecondary, 0.5)!
        : p.tertiary;

    final wpPath = settings.customWallpaperPath;
    final wpDim = settings.wallpaperDimOpacity.clamp(0.15, 0.88);
    final wpBlur = settings.wallpaperBlurSigma.clamp(0.0, 14.0);

    if (style == NeodymUiStyle.ytMusicModern) {
      if (effectiveLight) {
        return NeodymPalette(
          uiStyle: style,
          primary: resolvedPrimary,
          secondary: resolvedSecondary,
          tertiary: resolvedTertiary,
          backgroundTop: Color.lerp(const Color(0xFFF8FAFC), resolvedPrimary, 0.14)!,
          backgroundMid: const Color(0xFFF4F6FA),
          backgroundBottom: const Color(0xFFEEF2F8),
          surface: Colors.white,
          textPrimary: const Color(0xFF0F172A),
          textSecondary: const Color(0xFF475569),
          textMuted: const Color(0xFF64748B),
          borderSubtle: const Color(0x1F0F172A),
          isLight: true,
          glassBlurEnabled: false,
          blurSigma: 0.0,
          glassOpacity: 1.0,
          customWallpaperPath: wpPath,
          wallpaperDimOpacity: wpDim,
          wallpaperBlurSigma: wpBlur,
        );
      }
      return NeodymPalette(
        uiStyle: style,
        primary: resolvedPrimary,
        secondary: resolvedSecondary,
        tertiary: resolvedTertiary,
        backgroundTop: Color.lerp(
          const Color(0xFF0A0A0E),
          resolvedPrimary,
          useAdaptive ? 0.30 : 0.18,
        )!,
        backgroundMid: useAdaptive || settings.useCustomColors
            ? Color.lerp(const Color(0xFF09090C), resolvedPrimary, 0.08)!
            : const Color(0xFF09090C),
        backgroundBottom: const Color(0xFF060608),
        surface: useAdaptive || settings.useCustomColors
            ? Color.lerp(const Color(0xFF18181F), resolvedPrimary, 0.12)!
            : const Color(0xFF18181F),
        textPrimary: const Color(0xFFF8FAFC),
        textSecondary: const Color(0xFFB4BCD0),
        textMuted: const Color(0xFF75809A),
        borderSubtle: const Color(0x1FFFFFFF),
        isLight: false,
        glassBlurEnabled: false,
        blurSigma: 0.0,
        glassOpacity: 1.0,
        customWallpaperPath: wpPath,
        wallpaperDimOpacity: wpDim,
        wallpaperBlurSigma: wpBlur,
      );
    }

    if (style == NeodymUiStyle.amoledPureBlack) {
      return NeodymPalette(
        uiStyle: style,
        primary: resolvedPrimary,
        secondary: resolvedSecondary,
        tertiary: resolvedTertiary,
        backgroundTop: Colors.black,
        backgroundMid: Colors.black,
        backgroundBottom: Colors.black,
        surface: const Color(0xFF050608),
        textPrimary: Colors.white,
        textSecondary: const Color(0xFFB4BCD0),
        textMuted: const Color(0xFF707B94),
        borderSubtle: resolvedPrimary.withValues(alpha: 0.34),
        isLight: false,
        glassBlurEnabled: false,
        blurSigma: 0.0,
        glassOpacity: 1.0,
        customWallpaperPath: wpPath,
        wallpaperDimOpacity: wpDim,
        wallpaperBlurSigma: wpBlur,
      );
    }

    if (style == NeodymUiStyle.materialTonal) {
      final tonalSeed = adaptivePrimary ?? resolvedPrimary;
      final baseBg = effectiveLight
          ? Color.lerp(const Color(0xFFF3F6FC), tonalSeed, 0.15)!
          : Color.lerp(const Color(0xFF10131C), tonalSeed, 0.22)!;
      final tonalSurface = effectiveLight
          ? Color.lerp(Colors.white, tonalSeed, 0.22)!
          : Color.lerp(const Color(0xFF191E2B), tonalSeed, 0.28)!;
      return NeodymPalette(
        uiStyle: style,
        primary: resolvedPrimary,
        secondary: resolvedSecondary,
        tertiary: resolvedTertiary,
        backgroundTop: Color.lerp(baseBg, resolvedPrimary, 0.10)!,
        backgroundMid: baseBg,
        backgroundBottom: Color.lerp(baseBg, resolvedSecondary, 0.14)!,
        surface: tonalSurface,
        textPrimary: effectiveLight
            ? const Color(0xFF0F172A)
            : const Color(0xFFF4F7FF),
        textSecondary: effectiveLight
            ? const Color(0xFF475569)
            : const Color(0xFFC2CCE2),
        textMuted: effectiveLight
            ? const Color(0xFF64748B)
            : const Color(0xFF8A97B5),
        borderSubtle: effectiveLight
            ? resolvedPrimary.withValues(alpha: 0.30)
            : resolvedPrimary.withValues(alpha: 0.36),
        isLight: effectiveLight,
        glassBlurEnabled: false,
        blurSigma: 0.0,
        glassOpacity: 1.0,
        customWallpaperPath: wpPath,
        wallpaperDimOpacity: wpDim,
        wallpaperBlurSigma: wpBlur,
      );
    }

    if (style == NeodymUiStyle.cleanMinimalist) {
      final seedMid = settings.useCustomColors
          ? (effectiveLight
                ? const Color(0xFFF1F5F9)
                : Color.lerp(const Color(0xFF080B12), resolvedPrimary, 0.08)!)
          : p.backgroundMid;
      final seedSurface = settings.useCustomColors
          ? (effectiveLight
                ? Colors.white
                : Color.lerp(const Color(0xFF141926), resolvedPrimary, 0.10)!)
          : p.surface;
      final flatBg = effectiveLight
          ? Color.lerp(const Color(0xFFF8FAFC), seedMid, 0.25)!
          : Color.lerp(const Color(0xFF0E121A), seedMid, 0.35)!;
      final flatCard = effectiveLight
          ? Colors.white
          : Color.lerp(const Color(0xFF181F2C), seedSurface, 0.40)!;
      return NeodymPalette(
        uiStyle: style,
        primary: resolvedPrimary,
        secondary: resolvedSecondary,
        tertiary: resolvedTertiary,
        backgroundTop: flatBg,
        backgroundMid: flatBg,
        backgroundBottom: flatBg,
        surface: flatCard,
        textPrimary: effectiveLight
            ? const Color(0xFF090D16)
            : const Color(0xFFFFFFFF),
        textSecondary: effectiveLight
            ? const Color(0xFF334155)
            : const Color(0xFFBCC6DC),
        textMuted: effectiveLight
            ? const Color(0xFF64748B)
            : const Color(0xFF7B87A2),
        borderSubtle: effectiveLight
            ? const Color(0x260F172A)
            : const Color(0x2EFFFFFF),
        isLight: effectiveLight,
        glassBlurEnabled: false,
        blurSigma: 0.0,
        glassOpacity: 1.0,
        customWallpaperPath: wpPath,
        wallpaperDimOpacity: wpDim,
        wallpaperBlurSigma: wpBlur,
      );
    }

    // Default: Liquid Glass
    final customBgTop = effectiveLight
        ? Color.lerp(const Color(0xFFEFF6FF), resolvedPrimary, 0.16)!
        : Color.lerp(const Color(0xFF0B1120), resolvedPrimary, 0.22)!;
    final customBgMid = effectiveLight
        ? const Color(0xFFF1F5F9)
        : Color.lerp(const Color(0xFF06080E), resolvedPrimary, 0.07)!;
    final customBgBottom = effectiveLight
        ? Color.lerp(const Color(0xFFEEF2FF), resolvedSecondary, 0.14)!
        : Color.lerp(const Color(0xFF0A0918), resolvedSecondary, 0.18)!;
    final customSurface = effectiveLight
        ? Colors.white
        : Color.lerp(const Color(0xFF141B2D), resolvedPrimary, 0.14)!;

    final bgTop = settings.useCustomColors
        ? customBgTop
        : (useAdaptive
              ? Color.lerp(
                  p.backgroundTop,
                  resolvedPrimary,
                  effectiveLight ? 0.16 : 0.22,
                )!
              : p.backgroundTop);
    final bgMid = settings.useCustomColors ? customBgMid : p.backgroundMid;
    final bgBottom = settings.useCustomColors
        ? customBgBottom
        : (useAdaptive
              ? Color.lerp(
                  p.backgroundBottom,
                  resolvedSecondary,
                  effectiveLight ? 0.14 : 0.18,
                )!
              : p.backgroundBottom);

    return NeodymPalette(
      uiStyle: style,
      primary: resolvedPrimary,
      secondary: resolvedSecondary,
      tertiary: resolvedTertiary,
      backgroundTop: bgTop,
      backgroundMid: bgMid,
      backgroundBottom: bgBottom,
      surface: settings.useCustomColors ? customSurface : p.surface,
      textPrimary: effectiveLight
          ? const Color(0xFF0F172A)
          : const Color(0xFFF3F6FF),
      textSecondary: effectiveLight
          ? const Color(0xFF475569)
          : const Color(0xFFA2B0D0),
      textMuted: effectiveLight
          ? const Color(0xFF64748B)
          : const Color(0xFF6C7B9F),
      borderSubtle: effectiveLight
          ? const Color(0x330F172A)
          : const Color(0x33FFFFFF),
      isLight: effectiveLight,
      glassBlurEnabled: settings.glassBlurEnabled,
      blurSigma: settings.blurSigma.clamp(2.0, 12.0),
      glassOpacity: settings.glassOpacity,
      customWallpaperPath: wpPath,
      wallpaperDimOpacity: wpDim,
      wallpaperBlurSigma: wpBlur,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NeodymPalette &&
          other.uiStyle == uiStyle &&
          other.primary == primary &&
          other.secondary == secondary &&
          other.tertiary == tertiary &&
          other.backgroundTop == backgroundTop &&
          other.backgroundMid == backgroundMid &&
          other.backgroundBottom == backgroundBottom &&
          other.surface == surface &&
          other.textPrimary == textPrimary &&
          other.borderSubtle == borderSubtle &&
          other.isLight == isLight &&
          other.glassBlurEnabled == glassBlurEnabled &&
          other.blurSigma == blurSigma &&
          other.glassOpacity == glassOpacity &&
          other.customWallpaperPath == customWallpaperPath &&
          other.wallpaperDimOpacity == wallpaperDimOpacity &&
          other.wallpaperBlurSigma == wallpaperBlurSigma);

  @override
  int get hashCode => Object.hash(
    uiStyle,
    primary,
    secondary,
    tertiary,
    backgroundTop,
    backgroundMid,
    backgroundBottom,
    surface,
    isLight,
    glassBlurEnabled,
    blurSigma,
    glassOpacity,
    customWallpaperPath,
    wallpaperDimOpacity,
    wallpaperBlurSigma,
  );
}
