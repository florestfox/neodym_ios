import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/support_developer_card.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// "About Neodym" Liquid Glass screen showcasing the 3-digit version read via
/// `package_info_plus` (`Version 1.0.0` / `Versi 1.0.0`), Hi-Res Audio Engine
/// specs, Developer Credits for Nanda_18, and the Saweria Support Developer card.
class AboutNeodymScreen extends StatefulWidget {
  const AboutNeodymScreen({super.key});

  static const String fallbackVersion = '1.0.2';
  static const String creatorName = 'Nanda_18';
  static const String instagramHandle = '@bsnl_18';
  static const String instagramUrl = 'https://instagram.com/bsnl_18';
  static const String tiktokHandle = '@nitesiftzero';
  static const String tiktokUrl = 'https://tiktok.com/@nitesiftzero';
  static const String discordUsername = 'raden_nanda_18';

  @override
  State<AboutNeodymScreen> createState() => _AboutNeodymScreenState();
}

class _AboutNeodymScreenState extends State<AboutNeodymScreen> {
  String _version = AboutNeodymScreen.fallbackVersion;

  @override
  void initState() {
    super.initState();
    _loadPackageVersion();
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final normalized = _normalizeThreeDigitVersion(info.version);
      if (mounted && normalized.isNotEmpty) {
        setState(() => _version = normalized);
      }
    } catch (_) {
      // Keep clean 3-digit fallback version in headless tests.
    }
  }

  String _normalizeThreeDigitVersion(String raw) {
    final clean = raw.split('+').first.trim();
    final parts = clean.split('.');
    if (parts.length >= 3) {
      return '${parts[0]}.${parts[1]}.${parts[2]}';
    }
    if (parts.length == 2) {
      return '${parts[0]}.${parts[1]}.0';
    }
    return AboutNeodymScreen.fallbackVersion;
  }

  Future<void> _launchExternal(BuildContext context, String url) async {
    final l10n = context.l10n;
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.cannotOpenLinkMessage(url))),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.failedOpenLinkMessage(url))),
        );
      }
    }
  }

  Future<void> _copyDiscord(BuildContext context) async {
    final l10n = context.l10n;
    await Clipboard.setData(
      const ClipboardData(text: AboutNeodymScreen.discordUsername),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.discordCopiedMessage(AboutNeodymScreen.discordUsername),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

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
          l10n.aboutNeodymTitle,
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
        child: Stack(
          children: [
            Positioned(
              top: -70,
              left: -50,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.primary.withValues(alpha: 0.25),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
                children: [
                  // App Hero Identity Card with automatic 3-digit version badge
                  LiquidGlassContainer(
                    borderRadius: 26,
                    padding: const EdgeInsets.all(24),
                    highlighted: true,
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: palette.primary.withValues(alpha: 0.45),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: palette.primary.withValues(alpha: 0.35),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/images/neodym.png',
                            width: 76,
                            height: 76,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.graphic_eq_rounded,
                              color: palette.primary,
                              size: 40,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ShaderMask(
                          shaderCallback: (bounds) =>
                              palette.primaryGradient.createShader(bounds),
                          child: const Text(
                            'NEODYM',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 3.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: palette.primary.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            l10n.appVersionLabel(_version),
                            style: TextStyle(
                              color: palette.primary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.aboutTagline,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Hi-Res Audio Engine Technical Card
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.high_quality_rounded,
                              color: NeodymColors.hiResGold,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.hiResAudioEngineTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _SpecRow(
                          label: l10n.specPlaybackPipeline,
                          value:
                              'ExoPlayer Media3 (Android) & AVAudioSession (iOS)',
                        ),
                        _SpecRow(
                          label: l10n.specAudioResolution,
                          value: l10n.specAudioResolutionValue,
                        ),
                        _SpecRow(
                          label: l10n.specSupportedCodecs,
                          value:
                              'FLAC, WAV, ALAC, MP3, M4A • YT Music, Deezer, Apple Music, Spotify, SoundCloud',
                        ),
                        _SpecRow(
                          label: l10n.specOutputDevices,
                          value: l10n.specOutputDevicesValue,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Developer Credits Card
                  LiquidGlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(18),
                    highlighted: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.developerCreditsHeading,
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: palette.primaryGradient,
                              ),
                              child: Center(
                                child: Text(
                                  'N18',
                                  style: TextStyle(
                                    color: palette.onPrimary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.createdBy,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AboutNeodymScreen.creatorName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        _SocialTile(
                          icon: Icons.camera_alt_rounded,
                          accent: const Color(0xFFE1306C),
                          platform: 'Instagram',
                          handle: AboutNeodymScreen.instagramHandle,
                          actionLabel: l10n.open,
                          onTap: () => _launchExternal(
                            context,
                            AboutNeodymScreen.instagramUrl,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SocialTile(
                          icon: Icons.music_note_rounded,
                          accent: const Color(0xFF00F2EA),
                          platform: 'TikTok',
                          handle: AboutNeodymScreen.tiktokHandle,
                          actionLabel: l10n.open,
                          onTap: () => _launchExternal(
                            context,
                            AboutNeodymScreen.tiktokUrl,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SocialTile(
                          icon: Icons.discord_rounded,
                          accent: const Color(0xFF5865F2),
                          platform: 'Discord',
                          handle: AboutNeodymScreen.discordUsername,
                          actionLabel: l10n.copy,
                          trailingIcon: Icons.copy_rounded,
                          onTap: () => _copyDiscord(context),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Support Developer (Saweria) Warm Gold Liquid Glass Card
                  const SupportDeveloperCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialTile extends StatelessWidget {
  const _SocialTile({
    required this.icon,
    required this.accent,
    required this.platform,
    required this.handle,
    required this.actionLabel,
    required this.onTap,
    this.trailingIcon = Icons.open_in_new_rounded,
  });

  final IconData icon;
  final Color accent;
  final String platform;
  final String handle;
  final String actionLabel;
  final IconData trailingIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: accent.withValues(alpha: 0.16),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  platform,
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  handle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(trailingIcon, size: 13, color: accent),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
