import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// Liquid Glass Equalizer & Sound Effects studio featuring:
/// - Hi-Res Direct Output Mode switch (auto-bypasses EQ & DSP for bit-perfect output)
/// - 7 Presets: Flat, Classical, Jazz, Rock, Pop, Hip-Hop, Heavy Metal
/// - 5-Band vertical graphic equalizer
/// - Separate sliders for Bass Boost, Reverb, and Virtualizer
class EqualizerScreen extends StatelessWidget {
  const EqualizerScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  static const _bandLabels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final themeController = NeodymThemeScope.of(context);
    final settings = themeController.settings;
    final palette = themeController.palette;
    final directMode = settings.hiResDirectMode;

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
          l10n.equalizerScreenTitle,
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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
            children: [
              // Hi-Res Direct Output Mode Toggle Card
              LiquidGlassContainer(
                borderRadius: 22,
                padding: const EdgeInsets.all(16),
                highlighted: directMode,
                borderColor: directMode
                    ? NeodymColors.hiResGold.withValues(alpha: 0.72)
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: (directMode
                                    ? NeodymColors.hiResGold
                                    : palette.primary)
                                .withValues(alpha: 0.18),
                            border: Border.all(
                              color: (directMode
                                      ? NeodymColors.hiResGold
                                      : palette.primary)
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                          child: Icon(
                            Icons.bolt_rounded,
                            color: directMode
                                ? NeodymColors.hiResGold
                                : palette.primary,
                            size: 24,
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
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                directMode
                                    ? l10n.hiResDirectActiveDesc
                                    : l10n.hiResDirectInactiveDesc,
                                style: TextStyle(
                                  color: directMode
                                      ? NeodymColors.hiResGold
                                      : palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: directMode,
                          onChanged: themeController.setHiResDirectMode,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    StreamBuilder<AudioOutputRoute>(
                      stream: controller.audioHandler.outputRouteStream,
                      initialData: controller.audioHandler.currentOutputRoute,
                      builder: (context, snap) {
                        final route =
                            snap.data ?? AudioOutputRoute.defaultSpeaker;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: palette.backgroundMid.withValues(
                              alpha: 0.36,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: palette.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                route.isExternalDacOrHiRes
                                    ? Icons.usb_rounded
                                    : Icons.speaker_rounded,
                                size: 16,
                                color: palette.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.outputRouteLabel(route.label),
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Dimmed & locked DSP section whenever Hi-Res Direct Mode is enabled
              IgnorePointer(
                ignoring: directMode,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 260),
                  opacity: directMode ? 0.42 : 1.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (directMode)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12, left: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 15,
                                color: NeodymColors.hiResGold,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.disableDirectToAdjustEq,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Presets Section
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          l10n.equalizerPresetsHeading,
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final preset in EqualizerPreset.values)
                            GestureDetector(
                              onTap: () =>
                                  themeController.setEqualizerPreset(preset),
                              child: LiquidGlassContainer(
                                borderRadius: 14,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 9,
                                ),
                                highlighted: settings.eqPreset == preset,
                                child: Text(
                                  preset.label,
                                  style: TextStyle(
                                    color: settings.eqPreset == preset
                                        ? palette.primary
                                        : palette.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // 5-Band Graphic Equalizer
                      LiquidGlassContainer(
                        borderRadius: 22,
                        padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 6,
                                      right: 8,
                                    ),
                                    child: Text(
                                      l10n.fiveBandGraphicEq,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  '-12 dB  ↔  +12 dB',
                                  style: TextStyle(
                                    color: palette.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 196,
                              child: Row(
                                children: [
                                  for (var i = 0; i < _bandLabels.length; i++)
                                    Expanded(
                                      child: _EqBandSlider(
                                        label: _bandLabels[i],
                                        valueDb: settings.eqBandGains[i],
                                        onChanged: (v) =>
                                            themeController.setBandGain(i, v),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Spatial & Tone Effects Card (Bass Boost, Reverb, Virtualizer)
                      LiquidGlassContainer(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.soundAndSpatialEffects,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _DspEffectSlider(
                              icon: Icons.speaker_group_rounded,
                              label: l10n.bassBoost,
                              value: settings.bassBoost,
                              onChanged: themeController.setBassBoost,
                            ),
                            const SizedBox(height: 8),
                            _DspEffectSlider(
                              icon: Icons.waves_rounded,
                              label: l10n.reverb,
                              value: settings.reverb,
                              onChanged: themeController.setReverb,
                            ),
                            const SizedBox(height: 8),
                            _DspEffectSlider(
                              icon: Icons.surround_sound_rounded,
                              label: l10n.virtualizer,
                              value: settings.virtualizer,
                              onChanged: themeController.setVirtualizer,
                            ),
                          ],
                        ),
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
  }
}

class _EqBandSlider extends StatelessWidget {
  const _EqBandSlider({
    required this.label,
    required this.valueDb,
    required this.onChanged,
  });

  final String label;
  final double valueDb;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    final formatted = valueDb >= 0
        ? '+${valueDb.toStringAsFixed(1)}'
        : valueDb.toStringAsFixed(1);

    return Column(
      children: [
        Text(
          formatted,
          style: TextStyle(
            color: palette.primary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: RotatedBox(
            quarterTurns: 3,
            child: Slider(
              value: valueDb.clamp(-12.0, 12.0),
              min: -12,
              max: 12,
              onChanged: onChanged,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _DspEffectSlider extends StatelessWidget {
  const _DspEffectSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: palette.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              '${(value * 100).round()}%',
              style: TextStyle(
                color: palette.primary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(0.0, 1.0),
          min: 0,
          max: 1,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
