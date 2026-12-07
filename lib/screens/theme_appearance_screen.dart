import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:neodym/l10n/app_localizations.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/widgets/audio_visualizer.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// "Theme & Appearance" customization screen featuring:
/// - 5 Structural UI Styles (Neodym Studio, Liquid Glass, AMOLED Pure Black, Material Tonal, Clean Minimalist)
/// - Dynamic Island Player & Animated Artwork switches
/// - Dynamic Thumbnail Color + Manual HSV/Hex Custom Color Palette + 6 Curated Presets
/// - Custom Personal Photo App Background Wallpaper (Dimming, Blur, & 1-Tap Color Match)
/// - Glass Blur controls & Visualizer style selector
class ThemeAppearanceScreen extends StatelessWidget {
  const ThemeAppearanceScreen({super.key});

  static const List<Color> _quickCustomSwatches = <Color>[
    Color(0xFFFF3B7F),
    Color(0xFFFF5252),
    Color(0xFFFF7043),
    Color(0xFFFFB300),
    Color(0xFFC6FF00),
    Color(0xFF00E676),
    Color(0xFF00E5FF),
    Color(0xFF2979FF),
    Color(0xFF651FFF),
    Color(0xFFD500F9),
    Color(0xFFF50057),
    Color(0xFFFF80AB),
    Color(0xFF64FFDA),
    Color(0xFF82B1FF),
    Color(0xFFFFD180),
    Color(0xFFE2E8F0),
  ];

  static String _hex6(Color color) {
    return color
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2)
        .toUpperCase();
  }

  void _openCustomColorStudio(
    BuildContext context,
    NeodymThemeController controller,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CustomColorStudioSheet(controller: controller),
    );
  }

  String _visualizerDesc(AppLocalizations l10n, VisualizerStyle style) {
    return switch (style) {
      VisualizerStyle.glowingWave => l10n.visualizerWaveDesc,
      VisualizerStyle.spectrumBars => l10n.visualizerBarsDesc,
      VisualizerStyle.circularPulse => l10n.visualizerPulseDesc,
    };
  }

  String _uiStyleLabel(AppLocalizations l10n, NeodymUiStyle style) {
    return switch (style) {
      NeodymUiStyle.ytMusicModern => 'Neodym Studio',
      NeodymUiStyle.liquidGlass => l10n.uiStyleLiquidGlass,
      NeodymUiStyle.amoledPureBlack => l10n.uiStyleAmoled,
      NeodymUiStyle.materialTonal => l10n.uiStyleMaterialTonal,
      NeodymUiStyle.cleanMinimalist => l10n.uiStyleMinimalist,
    };
  }

  String _uiStyleDesc(
    AppLocalizations l10n,
    NeodymUiStyle style, {
    required bool isId,
  }) {
    return switch (style) {
      NeodymUiStyle.ytMusicModern =>
        isId
            ? 'Konsol studio penuh di bawah, chip ringkas 8px & baris terbuka dengan garis aktif'
            : 'Full-width docked studio console, crisp 8px chips & open borderless rows',
      NeodymUiStyle.liquidGlass =>
        isId
            ? 'Kapsul kaca melayang (pill), sudut membulat lembut & kilau gradasi berlapis'
            : 'Floating glass capsules, soft rounded cards & multi-layer translucent sheen',
      NeodymUiStyle.amoledPureBlack =>
        isId
            ? 'Kanvas hitam pekat #000000 dengan dok HUD garis neon tegas & kontras tinggi'
            : 'Pitch-black #000000 stealth HUD dock with crisp neon outlines & zero glare',
      NeodymUiStyle.materialTonal =>
        isId
            ? 'Gaya Material 3 ekspresif: kartu squircle ekstra bulat tanpa garis & pil ikon'
            : 'Expressive Material 3: borderless extra-round squircle cards & tonal icon pills',
      NeodymUiStyle.cleanMinimalist =>
        isId
            ? 'Arsitektur kotak tajam presisi (4px), garis tegas, datar bersih tanpa gradasi'
            : 'Sharp architectural 4px corners, crisp flat borders & zero gradients',
    };
  }

  IconData _uiStyleIcon(NeodymUiStyle style) {
    return switch (style) {
      NeodymUiStyle.ytMusicModern => Icons.space_dashboard_rounded,
      NeodymUiStyle.liquidGlass => Icons.auto_awesome_rounded,
      NeodymUiStyle.amoledPureBlack => Icons.dark_mode_rounded,
      NeodymUiStyle.materialTonal => Icons.layers_rounded,
      NeodymUiStyle.cleanMinimalist => Icons.crop_square_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final controller = NeodymThemeScope.of(context);

    return ValueListenableBuilder<NeodymPalette>(
      valueListenable: controller.paletteNotifier,
      builder: (context, palette, _) {
        final settings = controller.settings;
        final currentBlurLevel = GlassBlurLevel.nearest(settings.blurSigma);
        return _buildThemedScaffold(
          context: context,
          l10n: l10n,
          controller: controller,
          settings: settings,
          palette: palette,
          currentBlurLevel: currentBlurLevel,
        );
      },
    );
  }

  Widget _buildThemedScaffold({
    required BuildContext context,
    required AppLocalizations l10n,
    required NeodymThemeController controller,
    required NeodymThemeSettings settings,
    required NeodymPalette palette,
    required GlassBlurLevel currentBlurLevel,
  }) {
    final isId = Localizations.localeOf(context).languageCode == 'id';
    return Scaffold(
      backgroundColor: palette.hasCustomWallpaper
          ? Colors.transparent
          : palette.backgroundMid,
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
          l10n.themeAndAppearanceTitle,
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 56),
          children: [
            // Live Preview Card
            LiquidGlassContainer(
              borderRadius: 22,
              padding: const EdgeInsets.all(14),
              highlighted: true,
              enableBlur: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: palette.primaryGradient,
                        ),
                        child: Icon(
                          _uiStyleIcon(settings.uiStyle),
                          color: palette.onPrimary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              settings.uiStyle == NeodymUiStyle.liquidGlass
                                  ? l10n.liquidGlassPreview
                                  : _uiStyleLabel(l10n, settings.uiStyle),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_uiStyleLabel(l10n, settings.uiStyle)} • ${settings.activeColorLabel}',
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
                    ],
                  ),
                  const SizedBox(height: 10),
                  _UiStyleBlueprintPreview(
                    style: settings.uiStyle,
                    palette: palette,
                  ),
                  const SizedBox(height: 10),
                  NeodymAudioVisualizer(
                    style: settings.visualizerStyle,
                    isPlaying: true,
                    height: 36,
                  ),
                ],
              ),
            ),

            // 1. UI STYLE (5 DISTINCT STRUCTURAL THEMES)
            const SizedBox(height: 16),
            _SectionLabel(title: l10n.uiStyleHeading),
            const SizedBox(height: 8),
            for (final style in NeodymUiStyle.values)
              LiquidGlassContainer(
                margin: const EdgeInsets.only(bottom: 7),
                borderRadius: 16,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                highlighted: settings.uiStyle == style,
                onTap: () => controller.setUiStyle(style),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          switch (style) {
                            NeodymUiStyle.ytMusicModern => 10.0,
                            NeodymUiStyle.liquidGlass => 18.0,
                            NeodymUiStyle.amoledPureBlack => 8.0,
                            NeodymUiStyle.materialTonal => 14.0,
                            NeodymUiStyle.cleanMinimalist => 3.0,
                          },
                        ),
                        gradient: style == NeodymUiStyle.liquidGlass
                            ? LinearGradient(
                                colors: [
                                  palette.primary.withValues(alpha: 0.34),
                                  palette.secondary.withValues(alpha: 0.24),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: style == NeodymUiStyle.liquidGlass
                            ? null
                            : (style == NeodymUiStyle.amoledPureBlack
                                  ? Colors.black
                                  : (style == NeodymUiStyle.materialTonal
                                        ? palette.primary.withValues(
                                            alpha: 0.24,
                                          )
                                        : palette.primary.withValues(
                                            alpha: 0.14,
                                          ))),
                        border: style == NeodymUiStyle.materialTonal
                            ? null
                            : Border.all(
                                color: style == NeodymUiStyle.amoledPureBlack ||
                                        settings.uiStyle == style
                                    ? palette.primary
                                    : palette.borderSubtle,
                                width: style == NeodymUiStyle.amoledPureBlack ||
                                        style == NeodymUiStyle.cleanMinimalist
                                    ? 1.2
                                    : 0.9,
                              ),
                      ),
                      child: Icon(
                        _uiStyleIcon(style),
                        color: palette.primary,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _uiStyleLabel(l10n, style),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            _uiStyleDesc(l10n, style, isId: isId),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      settings.uiStyle == style
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: settings.uiStyle == style
                          ? palette.primary
                          : palette.textMuted,
                      size: 21,
                    ),
                  ],
                ),
              ),

            // 2. DYNAMIC ISLAND & CANVAS SWITCHES
            const SizedBox(height: 14),
            LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              highlighted: settings.dynamicIslandEnabled,
              child: Row(
                children: [
                  Icon(
                    Icons.blur_circular_rounded,
                    color: palette.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.dynamicIslandTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.8,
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
                    onChanged: controller.setDynamicIslandEnabled,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              highlighted: settings.animatedArtworkEnabled,
              child: Row(
                children: [
                  Icon(
                    Icons.motion_photos_on_rounded,
                    color: palette.secondary,
                    size: 24,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.animatedArtworkTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.animatedArtworkSubtitle,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: settings.animatedArtworkEnabled,
                    onChanged: controller.setAnimatedArtworkEnabled,
                  ),
                ],
              ),
            ),

            // 3. COLOR MODE & PRESETS
            const SizedBox(height: 22),
            _SectionLabel(title: l10n.colorModeHeading),
            const SizedBox(height: 10),
            LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              highlighted: settings.adaptiveAlbumGlow,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: palette.primaryGradient,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 1.2,
                      ),
                    ),
                    child: Icon(
                      Icons.palette_rounded,
                      color: palette.onPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.adaptiveAlbumGlowTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.adaptiveAlbumGlowSubtitle,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: settings.adaptiveAlbumGlow,
                    onChanged: controller.setAdaptiveAlbumGlow,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Manual Unlimited Custom Color Palette Card (HSV Canvas + Hue + Hex + Swatches)
            LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              highlighted: settings.useCustomColors,
              onTap: () => _openCustomColorStudio(context, controller),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              settings.customPrimary,
                              settings.customSecondary,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.65),
                            width: 1.4,
                          ),
                        ),
                        child: Icon(
                          Icons.color_lens_rounded,
                          color: settings.customPrimary.computeLuminance() > 0.42
                              ? const Color(0xFF06080E)
                              : Colors.white,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isId
                                  ? 'Palet Warna Kustom Manual'
                                  : 'Manual Custom Color Palette',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 14.6,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              settings.useCustomColors
                                  ? '#${_hex6(settings.customPrimary)} • #${_hex6(settings.customSecondary)}'
                                  : (isId
                                        ? 'Bebas pilih warna apa saja pakai palet HSV & kode HEX'
                                        : 'Pick any unlimited color using the HSV studio & HEX code'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 11.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (settings.useCustomColors)
                        Icon(
                          Icons.check_circle_rounded,
                          color: palette.primary,
                          size: 20,
                        )
                      else
                        Icon(
                          Icons.tune_rounded,
                          color: palette.primary,
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 30,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickCustomSwatches.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final swatch = _quickCustomSwatches[idx];
                        final isChosen =
                            settings.useCustomColors &&
                            settings.customPrimary.toARGB32() ==
                                swatch.toARGB32();
                        return GestureDetector(
                          onTap: () => controller.setCustomColors(
                            primary: swatch,
                          ),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: swatch,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isChosen
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.35),
                                width: isChosen ? 2.4 : 1.0,
                              ),
                            ),
                            child: isChosen
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: swatch.computeLuminance() > 0.42
                                        ? const Color(0xFF06080E)
                                        : Colors.white,
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () =>
                          _openCustomColorStudio(context, controller),
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.primary.withValues(alpha: 0.2),
                        foregroundColor: palette.primary,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.palette_outlined, size: 16),
                      label: Text(
                        isId ? 'Buka Palet Manual' : 'Custom Palette',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.55,
              ),
              itemCount: NeodymThemePreset.values.length,
              itemBuilder: (context, index) {
                final preset = NeodymThemePreset.values[index];
                final selected =
                    !settings.useCustomColors && settings.preset == preset;
                return LiquidGlassContainer(
                  borderRadius: 18,
                  padding: const EdgeInsets.all(12),
                  highlighted: selected,
                  onTap: () => controller.setPreset(preset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [preset.primary, preset.secondary],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.65),
                                width: 1.5,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (selected)
                            Icon(
                              Icons.check_circle_rounded,
                              color: palette.primary,
                              size: 20,
                            )
                          else if (preset.isLight)
                            Icon(
                              Icons.light_mode_rounded,
                              color: palette.textMuted,
                              size: 18,
                            ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preset.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            preset.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),

            // 4. PERSONAL PHOTO WALLPAPER BACKGROUND
            const SizedBox(height: 22),
            _SectionLabel(
              title: isId
                  ? 'WALLPAPER LATAR APLIKASI'
                  : 'APP BACKGROUND WALLPAPER',
            ),
            const SizedBox(height: 10),
            LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              highlighted: palette.hasCustomWallpaper,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          palette.geometry.artworkRadius.clamp(4.0, 14.0),
                        ),
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(alpha: 0.16),
                            border: Border.all(color: palette.borderSubtle),
                          ),
                          child: palette.hasCustomWallpaper
                              ? Image.file(
                                  File(palette.customWallpaperPath!),
                                  fit: BoxFit.cover,
                                  cacheWidth: 160,
                                  errorBuilder: (_, _, _) => Icon(
                                    Icons.wallpaper_rounded,
                                    color: palette.primary,
                                    size: 26,
                                  ),
                                )
                              : Icon(
                                  Icons.add_photo_alternate_rounded,
                                  color: palette.primary,
                                  size: 26,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isId
                                  ? 'Wallpaper Foto Pribadi'
                                  : 'Custom Photo Wallpaper',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 14.6,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              palette.hasCustomWallpaper
                                  ? (isId
                                        ? 'Wallpaper kustom aktif di seluruh layar aplikasi'
                                        : 'Personal wallpaper active across all app screens')
                                  : (isId
                                        ? 'Gunakan foto milik sendiri dari galeri sebagai background aplikasi'
                                        : 'Use your own photo from gallery as the app background'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 11.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () async {
                          final picked = await controller
                              .pickAndApplyCustomWallpaper();
                          if (picked != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isId
                                      ? 'Wallpaper foto pribadi diterapkan'
                                      : 'Personal photo wallpaper applied',
                                ),
                              ),
                            );
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.primary,
                          foregroundColor: palette.onPrimary,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.photo_library_rounded, size: 16),
                        label: Text(
                          isId ? 'Pilih Foto' : 'Choose Photo',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (palette.hasCustomWallpaper) ...[
                        OutlinedButton.icon(
                          onPressed: () async {
                            final matched = await controller
                                .applyColorsFromWallpaper();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    matched
                                        ? (isId
                                              ? 'Warna aksen disesuaikan dengan foto wallpaper'
                                              : 'Accent color matched to wallpaper photo')
                                        : (isId
                                              ? 'Tidak dapat mengekstrak warna foto'
                                              : 'Could not extract color from photo'),
                                  ),
                                ),
                              );
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.primary,
                            side: BorderSide(
                              color: palette.primary.withValues(alpha: 0.55),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.colorize_rounded, size: 15),
                          label: Text(
                            isId ? 'Warna dari Foto' : 'Match Color',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              controller.setCustomWallpaperPath(null),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.textSecondary,
                            side: BorderSide(color: palette.borderSubtle),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                          ),
                          label: Text(
                            isId ? 'Hapus' : 'Reset',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (palette.hasCustomWallpaper) ...[
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isId ? 'Redupkan Latar' : 'Wallpaper Dimming',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${(settings.wallpaperDimOpacity * 100).round()}%',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: settings.wallpaperDimOpacity.clamp(0.15, 0.88),
                      min: 0.15,
                      max: 0.88,
                      onChanged: (v) => controller.setWallpaperDimOpacity(
                        v,
                        persist: false,
                      ),
                      onChangeEnd: (v) => controller.setWallpaperDimOpacity(v),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isId ? 'Efek Blur Wallpaper' : 'Wallpaper Blur',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${settings.wallpaperBlurSigma.round()}px',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: settings.wallpaperBlurSigma.clamp(0.0, 14.0),
                      min: 0.0,
                      max: 14.0,
                      onChanged: (v) => controller.setWallpaperBlurSigma(
                        v,
                        persist: false,
                      ),
                      onChangeEnd: (v) => controller.setWallpaperBlurSigma(v),
                    ),
                  ],
                ],
              ),
            ),

            if (settings.uiStyle == NeodymUiStyle.liquidGlass) ...[
              const SizedBox(height: 24),
              _SectionLabel(title: l10n.glassControlsHeading),
              const SizedBox(height: 10),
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
                          onChanged: controller.setGlassBlurEnabled,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.glassBlurIntensity,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${currentBlurLevel.label} (${settings.blurSigma.round()}px)',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final level in GlassBlurLevel.values) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: settings.glassBlurEnabled
                                  ? () => controller.setBlurSigma(level.sigma)
                                  : null,
                              child: Opacity(
                                opacity: settings.glassBlurEnabled ? 1 : 0.45,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: currentBlurLevel == level
                                        ? palette.primaryGradient
                                        : null,
                                    color: currentBlurLevel == level
                                        ? null
                                        : palette.backgroundMid.withValues(
                                            alpha: 0.35,
                                          ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: currentBlurLevel == level
                                          ? Colors.transparent
                                          : palette.borderSubtle,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      level.label,
                                      style: TextStyle(
                                        color: currentBlurLevel == level
                                            ? palette.onPrimary
                                            : palette.textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (level != GlassBlurLevel.values.last)
                            const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    Slider(
                      value: settings.blurSigma.clamp(4.0, 12.0),
                      min: 4,
                      max: 12,
                      onChanged: settings.glassBlurEnabled
                          ? controller.setBlurSigma
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.panelTransparency,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(settings.glassOpacity * 100).round()}%',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: settings.glassOpacity,
                      min: 0.08,
                      max: 0.55,
                      onChanged: controller.setGlassOpacity,
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),
            _SectionLabel(title: l10n.visualizerStyleHeading),
            const SizedBox(height: 10),
            for (final style in VisualizerStyle.values)
              LiquidGlassContainer(
                margin: const EdgeInsets.only(bottom: 10),
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                highlighted: settings.visualizerStyle == style,
                onTap: () => controller.setVisualizerStyle(style),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      child: NeodymAudioVisualizer(
                        style: style,
                        isPlaying: true,
                        height: 36,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            style.label,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _visualizerDesc(l10n, style),
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      settings.visualizerStyle == style
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: settings.visualizerStyle == style
                          ? palette.primary
                          : palette.textMuted,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: palette.primary,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.8,
        ),
      ),
    );
  }
}

/// Live miniature wireframe blueprint inside the top Preview Card that visibly
/// morphs its chips, mini-player silhouette, and bottom navigation architecture
/// whenever the user taps any of the 5 [NeodymUiStyle] choices.
class _UiStyleBlueprintPreview extends StatelessWidget {
  const _UiStyleBlueprintPreview({
    required this.style,
    required this.palette,
  });

  final NeodymUiStyle style;
  final NeodymPalette palette;

  @override
  Widget build(BuildContext context) {
    final geo = style.geometry;
    final isStudio = style == NeodymUiStyle.ytMusicModern;
    final isGlass = style == NeodymUiStyle.liquidGlass;
    final isAmoled = style == NeodymUiStyle.amoledPureBlack;
    final isTonal = style == NeodymUiStyle.materialTonal;
    final isMinimal = style == NeodymUiStyle.cleanMinimalist;

    final frameRadius = geo.resolveCardRadius(14);
    final chipRadius = geo.chipRadius.clamp(2.0, 20.0);
    final miniRadius = isStudio ? 0.0 : geo.miniPlayerRadius.clamp(2.0, 20.0);
    final navRadius = geo.navBarRadius.clamp(0.0, 20.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: 78,
      decoration: BoxDecoration(
        color: isAmoled
            ? Colors.black
            : palette.backgroundMid.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(frameRadius),
        border: Border.all(
          color: isAmoled
              ? palette.primary.withValues(alpha: 0.65)
              : palette.borderSubtle,
          width: isMinimal || isAmoled ? 1.1 : 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // 1. Mini Chips Row
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  Container(
                    height: 11,
                    width: i == 0 ? 36 : 26,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(chipRadius),
                      gradient: i == 0 && isGlass
                          ? palette.primaryGradient
                          : null,
                      color: i == 0
                          ? (isGlass
                                ? null
                                : (isAmoled
                                      ? Colors.black
                                      : (isTonal
                                            ? palette.primary.withValues(
                                                alpha: 0.32,
                                              )
                                            : palette.primary)))
                          : palette.surface,
                      border: (isAmoled && i == 0) || isMinimal
                          ? Border.all(
                              color: i == 0
                                  ? palette.primary
                                  : palette.borderSubtle,
                              width: 0.9,
                            )
                          : null,
                    ),
                  ),
                  if (i < 2) const SizedBox(width: 5),
                ],
                const Spacer(),
                Container(
                  width: 14,
                  height: 11,
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(
                      geo.fabRadius.clamp(2.0, 10.0),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Spacer(),

          // 2. Mini-Player Wireframe Silhouette
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isStudio ? 0 : (isGlass ? 12 : 7),
            ),
            child: Container(
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: isAmoled
                    ? Colors.black
                    : Color.lerp(
                        palette.surface,
                        palette.primary,
                        isTonal ? 0.24 : 0.16,
                      ),
                borderRadius: BorderRadius.circular(miniRadius),
                border: isTonal
                    ? null
                    : Border.all(
                        color: isAmoled
                            ? palette.primary
                            : palette.borderSubtle,
                        width: isAmoled || isMinimal ? 1.0 : 0.6,
                      ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(
                        isGlass ? 5.0 : geo.artworkRadius.clamp(1.5, 4.0),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.textSecondary.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: isTonal ? 14 : 11,
                    height: 10,
                    decoration: BoxDecoration(
                      color: isAmoled ? Colors.black : palette.primary,
                      borderRadius: BorderRadius.circular(
                        isMinimal
                            ? 1.5
                            : (isAmoled ? 3.0 : (isTonal ? 4.0 : 99.0)),
                      ),
                      border: isAmoled
                          ? Border.all(color: palette.primary, width: 0.9)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (!isStudio) const SizedBox(height: 4),

          // 3. Bottom Navigation Bar Wireframe Silhouette
          Padding(
            padding: EdgeInsets.fromLTRB(
              geo.navBarDocked ? 0 : (isGlass ? 14 : 8),
              0,
              geo.navBarDocked ? 0 : (isGlass ? 14 : 8),
              geo.navBarDocked ? 0 : 5,
            ),
            child: Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: isAmoled
                    ? Colors.black
                    : (isTonal
                          ? Color.lerp(palette.surface, palette.primary, 0.14)
                          : palette.surface),
                borderRadius: isTonal
                    ? const BorderRadius.vertical(top: Radius.circular(12))
                    : BorderRadius.circular(navRadius),
                border: isTonal
                    ? null
                    : (geo.navBarDocked
                          ? Border(
                              top: BorderSide(
                                color: palette.borderSubtle,
                                width: isMinimal ? 1.1 : 0.7,
                              ),
                            )
                          : Border.all(
                              color: isAmoled
                                  ? palette.primary
                                  : palette.borderSubtle,
                              width: isAmoled ? 1.1 : 0.8,
                            )),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (var i = 0; i < 4; i++)
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isStudio && i == 0)
                          Container(
                            width: 14,
                            height: 2,
                            margin: const EdgeInsets.only(bottom: 3),
                            color: palette.primary,
                          ),
                        Container(
                          width: i == 0 && (isTonal || isGlass || isAmoled)
                              ? 24
                              : 12,
                          height: i == 0 && (isTonal || isGlass || isAmoled)
                              ? 11
                              : 7,
                          decoration: BoxDecoration(
                            gradient: i == 0 && isGlass
                                ? palette.primaryGradient
                                : null,
                            color: i == 0
                                ? (isGlass
                                      ? null
                                      : (isAmoled
                                            ? palette.primary.withValues(
                                                alpha: 0.18,
                                              )
                                            : (isTonal
                                                  ? palette.primary.withValues(
                                                      alpha: 0.34,
                                                    )
                                                  : palette.primary)))
                                : palette.textMuted.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(
                              isMinimal
                                  ? 1.0
                                  : (isAmoled ? 3.0 : 99.0),
                            ),
                            border: isAmoled && i == 0
                                ? Border.all(color: palette.primary, width: 0.9)
                                : null,
                          ),
                        ),
                        if (isMinimal && i == 0)
                          Container(
                            width: 16,
                            height: 2,
                            margin: const EdgeInsets.only(top: 3),
                            color: palette.primary,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive manual HSV + HEX Custom Color Palette Studio modal bottom sheet.
/// Allows unlimited Primary & Secondary color customization with live preview,
/// 2D Saturation × Brightness canvas, 360° Hue rainbow slider, HEX input,
/// Auto-Harmonize, and Dark/Light base toggle.
class _CustomColorStudioSheet extends StatefulWidget {
  const _CustomColorStudioSheet({required this.controller});

  final NeodymThemeController controller;

  @override
  State<_CustomColorStudioSheet> createState() =>
      _CustomColorStudioSheetState();
}

class _CustomColorStudioSheetState extends State<_CustomColorStudioSheet> {
  bool _editingSecondary = false;
  late HSVColor _primaryHsv;
  late HSVColor _secondaryHsv;
  late bool _isLight;
  late final TextEditingController _hexController;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _primaryHsv = HSVColor.fromColor(s.customPrimary);
    _secondaryHsv = HSVColor.fromColor(s.customSecondary);
    _isLight = s.customIsLight;
    _hexController = TextEditingController(
      text: ThemeAppearanceScreen._hex6(_primaryHsv.toColor()),
    );
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  HSVColor get _activeHsv => _editingSecondary ? _secondaryHsv : _primaryHsv;

  void _syncHexField() {
    final hex = ThemeAppearanceScreen._hex6(_activeHsv.toColor());
    if (_hexController.text.toUpperCase() != hex) {
      _hexController.text = hex;
      _hexController.selection = TextSelection.collapsed(offset: hex.length);
    }
  }

  void _setActiveHsv(HSVColor hsv, {bool persist = false}) {
    setState(() {
      if (_editingSecondary) {
        _secondaryHsv = hsv;
      } else {
        _primaryHsv = hsv;
      }
      _syncHexField();
    });
    widget.controller.setCustomColors(
      primary: _primaryHsv.toColor(),
      secondary: _secondaryHsv.toColor(),
      isLight: _isLight,
      persist: persist,
    );
  }

  void _harmonizeSecondary() {
    final harmonized = _primaryHsv.withHue((_primaryHsv.hue + 38.0) % 360.0);
    setState(() {
      _secondaryHsv = harmonized;
      _syncHexField();
    });
    widget.controller.setCustomColors(
      primary: _primaryHsv.toColor(),
      secondary: _secondaryHsv.toColor(),
      isLight: _isLight,
      persist: true,
    );
  }

  void _onHexChanged(String raw) {
    final cleaned = raw.replaceAll('#', '').trim().toUpperCase();
    if (cleaned.length != 6) return;
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed == null) return;
    final hsv = HSVColor.fromColor(Color(parsed));
    setState(() {
      if (_editingSecondary) {
        _secondaryHsv = hsv;
      } else {
        _primaryHsv = hsv;
      }
    });
    widget.controller.setCustomColors(
      primary: _primaryHsv.toColor(),
      secondary: _secondaryHsv.toColor(),
      isLight: _isLight,
      persist: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final primaryColor = _primaryHsv.toColor();
    final secondaryColor = _secondaryHsv.toColor();
    final activeHsv = _activeHsv;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.textMuted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [primaryColor, secondaryColor],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.6),
                          width: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isId ? 'Palet Warna Kustom' : 'Custom Color Studio',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _harmonizeSecondary,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: palette.primary,
                      ),
                      child: Text(
                        isId ? 'Selaraskan' : 'Harmonize',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Primary vs Secondary Slot Selector
                Row(
                  children: [
                    Expanded(
                      child: _ColorSlotPill(
                        label: isId ? 'Warna Utama' : 'Primary',
                        color: primaryColor,
                        selected: !_editingSecondary,
                        palette: palette,
                        onTap: () => setState(() {
                          _editingSecondary = false;
                          _syncHexField();
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ColorSlotPill(
                        label: isId ? 'Warna Kedua' : 'Secondary',
                        color: secondaryColor,
                        selected: _editingSecondary,
                        palette: palette,
                        onTap: () => setState(() {
                          _editingSecondary = true;
                          _syncHexField();
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2D Saturation x Value Canvas
                LayoutBuilder(
                  builder: (context, constraints) {
                    const double canvasHeight = 160;
                    final width = constraints.maxWidth.clamp(1.0, 1000.0);

                    void updateFromOffset(Offset pos, {bool persist = false}) {
                      final s = (pos.dx / width).clamp(0.0, 1.0);
                      final v = (1.0 - (pos.dy / canvasHeight)).clamp(0.0, 1.0);
                      _setActiveHsv(
                        activeHsv.withSaturation(s).withValue(v),
                        persist: persist,
                      );
                    }

                    return GestureDetector(
                      onPanDown: (d) => updateFromOffset(d.localPosition),
                      onPanUpdate: (d) => updateFromOffset(d.localPosition),
                      onPanEnd: (_) => _setActiveHsv(activeHsv, persist: true),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: width,
                          height: canvasHeight,
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size(width, canvasHeight),
                                painter: _SvColorSquarePainter(
                                  hue: activeHsv.hue,
                                ),
                              ),
                              Positioned(
                                left: (activeHsv.saturation * width - 10).clamp(
                                  0.0,
                                  (width - 20).clamp(0.0, width),
                                ),
                                top:
                                    ((1.0 - activeHsv.value) * canvasHeight -
                                            10)
                                        .clamp(0.0, canvasHeight - 20),
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: activeHsv.toColor(),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.5,
                                        ),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),

                // 360-degree Rainbow Hue Bar
                LayoutBuilder(
                  builder: (context, constraints) {
                    const double barHeight = 28;
                    final width = constraints.maxWidth.clamp(1.0, 1000.0);

                    void updateHue(Offset pos, {bool persist = false}) {
                      final h = ((pos.dx / width).clamp(0.0, 1.0) * 360.0)
                          .clamp(0.0, 359.9);
                      _setActiveHsv(activeHsv.withHue(h), persist: persist);
                    }

                    return GestureDetector(
                      onPanDown: (d) => updateHue(d.localPosition),
                      onPanUpdate: (d) => updateHue(d.localPosition),
                      onPanEnd: (_) => _setActiveHsv(activeHsv, persist: true),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: width,
                          height: barHeight,
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              CustomPaint(
                                size: Size(width, barHeight),
                                painter: const _HueSpectrumBarPainter(),
                              ),
                              Positioned(
                                left: ((activeHsv.hue / 360.0) * width - 11)
                                    .clamp(0.0, (width - 22).clamp(0.0, width)),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: HSVColor.fromAHSV(
                                      1,
                                      activeHsv.hue,
                                      1,
                                      1,
                                    ).toColor(),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                // HEX Input + Dark/Light Base Toggle
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hexController,
                        maxLength: 6,
                        textCapitalization: TextCapitalization.characters,
                        onChanged: _onHexChanged,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          prefixText: '#',
                          prefixStyle: TextStyle(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                          labelText: 'HEX',
                          labelStyle: TextStyle(
                            color: palette.textMuted,
                            fontSize: 12,
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.borderSubtle),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isId ? 'Latar Terang' : 'Light Base',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Switch(
                          value: _isLight,
                          onChanged: (val) {
                            setState(() => _isLight = val);
                            widget.controller.setCustomColors(
                              primary: _primaryHsv.toColor(),
                              secondary: _secondaryHsv.toColor(),
                              isLight: val,
                              persist: true,
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      widget.controller.setCustomColors(
                        primary: _primaryHsv.toColor(),
                        secondary: _secondaryHsv.toColor(),
                        isLight: _isLight,
                        persist: true,
                      );
                      Navigator.of(context).pop();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: primaryColor.computeLuminance() > 0.42
                          ? const Color(0xFF06080E)
                          : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      isId ? 'Terapkan Warna Kustom' : 'Apply Custom Colors',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorSlotPill extends StatelessWidget {
  const _ColorSlotPill({
    required this.label,
    required this.color,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final NeodymPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.22)
              : palette.backgroundMid.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : palette.borderSubtle,
            width: selected ? 1.4 : 0.9,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 12.2,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SvColorSquarePainter extends CustomPainter {
  const _SvColorSquarePainter({required this.hue});

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hueColor = HSVColor.fromAHSV(1.0, hue, 1.0, 1.0).toColor();
    final satPaint = Paint()
      ..shader = LinearGradient(
        colors: [Colors.white, hueColor],
      ).createShader(rect);
    canvas.drawRect(rect, satPaint);

    final valPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.black],
      ).createShader(rect);
    canvas.drawRect(rect, valPaint);
  }

  @override
  bool shouldRepaint(covariant _SvColorSquarePainter oldDelegate) =>
      oldDelegate.hue != hue;
}

class _HueSpectrumBarPainter extends CustomPainter {
  const _HueSpectrumBarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFFF0000),
          Color(0xFFFFFF00),
          Color(0xFF00FF00),
          Color(0xFF00FFFF),
          Color(0xFF0000FF),
          Color(0xFFFF00FF),
          Color(0xFFFF0000),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _HueSpectrumBarPainter oldDelegate) => false;
}
