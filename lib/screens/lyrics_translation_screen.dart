import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/lyrics_translation_service.dart';
import 'package:neodym/services/neodym_ai_service.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:neodym/widgets/platform_logo.dart';

/// Dedicated `Terjemahan lirik AI` (`AI lyrics translation`) settings screen
/// matching Settings Video A (`00:00 - 00:03`).
class LyricsTranslationScreen extends StatefulWidget {
  const LyricsTranslationScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  State<LyricsTranslationScreen> createState() =>
      _LyricsTranslationScreenState();
}

class _LyricsTranslationScreenState extends State<LyricsTranslationScreen> {
  late final TextEditingController _apiKeyController;
  late AiProviderType _selectedProvider;
  bool _obscureKey = true;
  bool _testing = false;
  String? _testMsg;
  bool? _testOk;

  @override
  void initState() {
    super.initState();
    final prefs = widget.controller.playerPrefs;
    _selectedProvider = prefs.aiProvider;
    _apiKeyController = TextEditingController(
      text: prefs.apiKeyForProvider(_selectedProvider),
    );
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _pickLanguage() async {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final current = widget.controller.playerPrefs.aiLyricsTargetLanguage;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: Text(
                isId ? 'Bahasa Target Terjemahan' : 'Translation Target Language',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final lang in LyricsTranslationService.targetLanguages)
              ListTile(
                title: Text(
                  lang.$2,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: lang.$1 == current
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
                trailing: lang.$1 == current
                    ? Icon(Icons.check_rounded, color: palette.primary)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(lang.$1),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      LyricsTranslationService.instance.clearCache();
      await widget.controller.playerPrefs.setAiLyricsTargetLanguage(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: palette.surface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.backTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: Text(
          isId ? 'Terjemahan lirik AI' : 'AI lyrics translation',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 18.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: widget.controller.playerPrefs,
              builder: (context, _) {
                final prefs = widget.controller.playerPrefs;
                final currentLangLabel = LyricsTranslationService.targetLanguages
                    .firstWhere(
                      (e) => e.$1 == prefs.aiLyricsTargetLanguage,
                      orElse: () => LyricsTranslationService.targetLanguages.first,
                    )
                    .$2;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 148),
                  children: [
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      highlighted: prefs.aiLyricsTranslationEnabled,
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: palette.primary.withValues(alpha: 0.16),
                            ),
                            child: Icon(
                              Icons.translate_rounded,
                              color: palette.primary,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId
                                      ? 'Aktifkan terjemahan lirik otomatis'
                                      : 'Enable automatic lyrics translation',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isId
                                      ? 'Tampilkan terjemahan langsung di bawah setiap baris lirik tersinkronisasi.'
                                      : 'Display translated lines directly beneath synced lyrics.',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: prefs.aiLyricsTranslationEnabled,
                            onChanged: prefs.setAiLyricsTranslationEnabled,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      onTap: _pickLanguage,
                      child: Row(
                        children: [
                          Icon(
                            Icons.language_rounded,
                            color: palette.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId ? 'Bahasa target' : 'Target language',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  currentLangLabel,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: palette.textMuted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.subtitles_outlined,
                            color: palette.secondary,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId ? 'Mode Bilingual' : 'Bilingual mode',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isId
                                      ? 'Tampilkan lirik asli dan terjemahannya secara bersamaan.'
                                      : 'Show both original lyrics and translation together.',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: prefs.aiLyricsBilingualMode,
                            onChanged: prefs.setAiLyricsBilingualMode,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isId
                                ? 'Mesin AI & API Key (Opsional)'
                                : 'AI Engine & API Key (Optional)',
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isId
                                ? 'Tanpa API key, Neodym tetap menerjemahkan lirik secara otomatis & gratis. Pilih Gemini, ChatGPT, Claude, atau DeepSeek bila ingin terjemahan puitis berbasis AI.'
                                : 'Works free with zero API key using built-in translation. Optionally connect Gemini, ChatGPT, Claude, or DeepSeek for poetic AI translation.',
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final p in AiProviderType.values)
                                ChoiceChip(
                                  label: Text(
                                    p.localizedLabel(isId: isId),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: _selectedProvider == p,
                                  onSelected: (_) {
                                    setState(() {
                                      _selectedProvider = p;
                                      _apiKeyController.text =
                                          prefs.apiKeyForProvider(p);
                                      _testMsg = null;
                                      _testOk = null;
                                    });
                                  },
                                ),
                            ],
                          ),
                          if (_selectedProvider !=
                              AiProviderType.freeBuiltIn) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: _apiKeyController,
                              obscureText: _obscureKey,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                hintText: _selectedProvider.apiKeyHint,
                                hintStyle: TextStyle(color: palette.textMuted),
                                filled: true,
                                fillColor: palette.backgroundMid.withValues(
                                  alpha: 0.6,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscureKey = !_obscureKey,
                                  ),
                                  icon: Icon(
                                    _obscureKey
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 18,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: palette.borderSubtle,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                            if (_testMsg != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _testMsg!,
                                style: TextStyle(
                                  color: _testOk == true
                                      ? const Color(0xFF22C55E)
                                      : const Color(0xFFEF4444),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.end,
                            children: [
                              if (_selectedProvider !=
                                  AiProviderType.freeBuiltIn)
                                OutlinedButton.icon(
                                  onPressed: _testing
                                      ? null
                                      : () async {
                                          setState(() {
                                            _testing = true;
                                            _testMsg = null;
                                          });
                                          final res = await NeodymAiService
                                              .instance
                                              .testProviderConnection(
                                                provider: _selectedProvider,
                                                apiKey: _apiKeyController.text
                                                    .trim(),
                                                customModel:
                                                    prefs.aiCustomModel,
                                                isId: isId,
                                              );
                                          if (!mounted) return;
                                          setState(() {
                                            _testing = false;
                                            _testOk = res.ok;
                                            _testMsg = res.message;
                                          });
                                        },
                                  icon: _testing
                                      ? SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: palette.primary,
                                          ),
                                        )
                                      : Icon(
                                          Icons.bolt_rounded,
                                          size: 16,
                                          color: palette.primary,
                                        ),
                                  label: Text(
                                    isId ? 'Tes Koneksi' : 'Test Key',
                                  ),
                                ),
                              FilledButton(
                                onPressed: () async {
                                  LyricsTranslationService.instance
                                      .clearCache();
                                  await prefs.setAiProvider(_selectedProvider);
                                  if (_selectedProvider !=
                                      AiProviderType.freeBuiltIn) {
                                    await prefs.setApiKeyForProvider(
                                      _selectedProvider,
                                      _apiKeyController.text.trim(),
                                    );
                                  }
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isId
                                            ? 'Pengaturan mesin AI & terjemahan disimpan'
                                            : 'AI engine & translation settings saved',
                                      ),
                                    ),
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.primary,
                                  foregroundColor: palette.onPrimary,
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(isId ? 'Simpan' : 'Save'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: FloatingMiniPlayer(controller: widget.controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dedicated `Android Auto` settings screen matching Settings Video A (`00:00 - 00:03`).
class AndroidAutoSettingsScreen extends StatelessWidget {
  const AndroidAutoSettingsScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: palette.surface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.backTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: Text(
          'Android Auto',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: controller.playerPrefs,
              builder: (context, _) {
                final prefs = controller.playerPrefs;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 148),
                  children: [
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(14),
                      highlighted: true,
                      child: Row(
                        children: [
                          Icon(
                            Icons.directions_car_filled_rounded,
                            color: palette.primary,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isId
                                  ? 'MediaBrowserService aktif — hubungkan Android Auto untuk mengontrol pemutaran Neodym langsung dari head unit mobil.'
                                  : 'MediaBrowserService is active — connect Android Auto to browse and control Neodym directly from your car dashboard.',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          SwitchListTile(
                            value: prefs.androidAutoQuickPicks,
                            onChanged: prefs.setAndroidAutoQuickPicks,
                            title: Text(
                              isId ? 'Tampilkan Panggilan Cepat' : 'Show Quick Picks',
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.2,
                              ),
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: palette.borderSubtle.withValues(alpha: 0.6),
                          ),
                          SwitchListTile(
                            value: prefs.androidAutoPlaylists,
                            onChanged: prefs.setAndroidAutoPlaylists,
                            title: Text(
                              isId ? 'Tampilkan Playlist & Disukai' : 'Show Playlists & Liked',
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.2,
                              ),
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: palette.borderSubtle.withValues(alpha: 0.6),
                          ),
                          SwitchListTile(
                            value: prefs.androidAutoOffline,
                            onChanged: prefs.setAndroidAutoOffline,
                            title: Text(
                              isId ? 'Tampilkan Unduhan Offline' : 'Show Offline Downloads',
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: FloatingMiniPlayer(controller: controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fallback info sheet shown when Android "Open by default" settings cannot be
/// launched directly (e.g. non-Android platforms or OEMs without the activity).
Future<void> showSupportedLinksSheet(BuildContext context) {
  final palette = NeodymThemeScope.paletteOf(context);
  final isId = Localizations.localeOf(context).languageCode == 'id';
  const domains = <(MusicPlatformBrand, String)>[
    (MusicPlatformBrand.youtubeMusic, 'music.youtube.com'),
    (MusicPlatformBrand.youtubeMusic, 'www.youtube.com / youtu.be'),
    (MusicPlatformBrand.spotify, 'open.spotify.com'),
    (MusicPlatformBrand.appleMusic, 'music.apple.com'),
    (MusicPlatformBrand.deezer, 'www.deezer.com'),
    (MusicPlatformBrand.soundCloud, 'soundcloud.com'),
  ];

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isId ? 'Link yang didukung' : 'Supported links',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isId
                  ? 'Neodym dapat membuka dan mengimpor tautan langsung dari platform musik berikut:'
                  : 'Neodym supports opening and importing music links from:',
              style: TextStyle(color: palette.textSecondary, fontSize: 12.6),
            ),
            const SizedBox(height: 12),
            for (final d in domains)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    MusicPlatformLogo(brand: d.$1, size: 18),
                    const SizedBox(width: 10),
                    Text(
                      d.$2,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
