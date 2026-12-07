import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/platform_logo.dart';

/// "Import Playlist" page supporting public **Spotify** (`open.spotify.com/...`)
/// and **Apple Music** (`music.apple.com/...`) playlist/album links without login,
/// plus optional Spotify Session/OAuth Bearer token for large playlists.
class ImportPlaylistScreen extends StatefulWidget {
  const ImportPlaylistScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  State<ImportPlaylistScreen> createState() => _ImportPlaylistScreenState();
}

class _ImportPlaylistScreenState extends State<ImportPlaylistScreen> {
  final TextEditingController _urlController = TextEditingController();
  late final TextEditingController _tokenController;
  bool _isImporting = false;
  bool _showTokenField = false;
  int _matchedDone = 0;
  int _matchedTotal = 0;
  String _currentSongTitle = '';

  @override
  void initState() {
    super.initState();
    _tokenController = TextEditingController(
      text: widget.controller.playerPrefs.spotifyAccessToken,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _pasteUrl() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      setState(() => _urlController.text = text);
    }
  }

  Future<void> _startImport() async {
    final l10n = context.l10n;
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty || _isImporting) return;

    await widget.controller.playerPrefs.setSpotifyAccessToken(
      _tokenController.text.trim(),
    );

    setState(() {
      _isImporting = true;
      _matchedDone = 0;
      _matchedTotal = 0;
      _currentSongTitle = '';
    });

    try {
      final bundle = await widget.controller.onlineMusicService
          .importExternalPlaylistOrAlbum(
            rawUrl,
            spotifyBearerToken: _tokenController.text.trim(),
            onProgress: (done, total, title) {
              if (!mounted) return;
              setState(() {
                _matchedDone = done;
                _matchedTotal = total;
                _currentSongTitle = title;
              });
            },
          );

      if (!mounted) return;
      if (bundle == null || bundle.tracks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.importPlaylistEmptySnack)),
        );
        return;
      }

      await widget.controller.createPlaylist(
        bundle.name,
        initial: bundle.tracks,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.importPlaylistSuccessSnack(bundle.name, bundle.tracks.length),
          ),
        ),
      );
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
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
          l10n.importPlaylistTitle,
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
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 56),
          children: [
            LiquidGlassContainer(
              borderRadius: 24,
              padding: const EdgeInsets.all(20),
              highlighted: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const _ProviderBadge(
                        brand: MusicPlatformBrand.spotify,
                        label: 'Spotify',
                        color: Color(0xFF1ED760),
                      ),
                      const SizedBox(width: 8),
                      const _ProviderBadge(
                        brand: MusicPlatformBrand.appleMusic,
                        label: 'Apple Music',
                        color: Color(0xFFFA2D48),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.importPlaylistBannerTitle,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.importPlaylistBannerSubtitle,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13.2,
                      height: 1.48,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // URL Input Card
            LiquidGlassContainer(
              borderRadius: 22,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _urlController,
                    enabled: !_isImporting,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 13.8,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.importPlaylistUrlHint,
                      hintStyle: TextStyle(color: palette.textMuted),
                      prefixIcon: Icon(
                        Icons.link_rounded,
                        color: palette.primary,
                      ),
                      suffixIcon: TextButton(
                        onPressed: _isImporting ? null : _pasteUrl,
                        child: Text(
                          l10n.importPlaylistPasteButton,
                          style: TextStyle(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      filled: true,
                      fillColor: palette.backgroundMid.withValues(alpha: 0.45),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: palette.borderSubtle),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: palette.borderSubtle),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: palette.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _isImporting ? null : _startImport,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.primary,
                        foregroundColor: palette.onPrimary,
                        shape: const StadiumBorder(),
                      ),
                      icon: _isImporting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: palette.onPrimary,
                              ),
                            )
                          : const Icon(Icons.playlist_add_rounded, size: 21),
                      label: Text(
                        l10n.importPlaylistStartButton,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Live Progress Indicator
            if (_isImporting && _matchedTotal > 0) ...[
              const SizedBox(height: 16),
              LiquidGlassContainer(
                borderRadius: 18,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: (_matchedDone / _matchedTotal).clamp(0.0, 1.0),
                      color: palette.primary,
                      backgroundColor: palette.borderSubtle,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.importPlaylistMatchingProgress(
                        _matchedDone,
                        _matchedTotal,
                        _currentSongTitle,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Optional Spotify OAuth / Session Token Card
            LiquidGlassContainer(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () =>
                        setState(() => _showTokenField = !_showTokenField),
                    child: Row(
                      children: [
                        Icon(
                          Icons.vpn_key_outlined,
                          color: palette.secondary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.spotifyTokenOptionalTitle,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          _showTokenField
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: palette.textMuted,
                        ),
                      ],
                    ),
                  ),
                  if (_showTokenField) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _tokenController,
                      obscureText: true,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12.5,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.spotifyTokenHint,
                        hintStyle: TextStyle(color: palette.textMuted),
                        filled: true,
                        fillColor: palette.backgroundMid.withValues(alpha: 0.45),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.borderSubtle),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderBadge extends StatelessWidget {
  const _ProviderBadge({
    required this.brand,
    required this.label,
    required this.color,
  });

  final MusicPlatformBrand brand;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MusicPlatformLogo(brand: brand, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
