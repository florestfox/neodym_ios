import 'package:material_ui/material_ui.dart';
import 'package:neodym/screens/import_playlist_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// "Content / Konten" Settings screen featuring:
/// - Default Content Language & Country (`"system"` auto-detected + searchable picker)
/// - Online Search Filters (Hide Explicit, Hide Music Videos, Hide YouTube Shorts)
/// - Playlist & Artist rules (Add to Playlist Top/Bottom, Show Artist Description)
/// - Direct shortcut to Import Playlist (Spotify / Apple Music)
class ContentSettingsScreen extends StatelessWidget {
  const ContentSettingsScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  Future<void> _showSearchablePicker({
    required BuildContext context,
    required String title,
    required List<RegionalChoice> options,
    required String selectedCode,
    required ValueChanged<String> onSelected,
  }) async {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final searchCtrl = TextEditingController();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          side: BorderSide(color: palette.borderSubtle),
        ),
        builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (context, setModalState) {
              final q = searchCtrl.text.trim().toLowerCase();
              final filtered = options
                  .where(
                    (o) =>
                        q.isEmpty ||
                        o.name.toLowerCase().contains(q) ||
                        o.code.toLowerCase().contains(q),
                  )
                  .toList();

              return SafeArea(
                child: SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.72,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(sheetCtx).pop(),
                              icon: Icon(
                                Icons.close_rounded,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: TextField(
                          controller: searchCtrl,
                          onChanged: (_) => setModalState(() {}),
                          style: TextStyle(color: palette.textPrimary),
                          decoration: InputDecoration(
                            hintText: l10n.contentSearchRegionHint,
                            hintStyle: TextStyle(color: palette.textMuted),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: palette.primary,
                            ),
                            filled: true,
                            fillColor: palette.backgroundMid.withValues(
                              alpha: 0.45,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: palette.borderSubtle),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            final active = item.code == selectedCode;
                            return ListTile(
                              title: Text(
                                item.name,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              trailing: active
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      color: palette.primary,
                                    )
                                  : null,
                              onTap: () {
                                onSelected(item.code);
                                Navigator.of(sheetCtx).pop();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      searchCtrl.dispose();
    }
  }

  Future<void> _showAppLanguagePicker(
    BuildContext context,
    LocaleController localeController,
  ) async {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final searchCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: palette.borderSubtle),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final options = LocaleController.worldLanguages
                .where(
                  (opt) =>
                      q.isEmpty ||
                      opt.nativeName.toLowerCase().contains(q) ||
                      opt.englishName.toLowerCase().contains(q) ||
                      opt.code.toLowerCase().contains(q),
                )
                .toList();

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.74,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.languageSettingTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: Icon(
                              Icons.close_rounded,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: TextField(
                        controller: searchCtrl,
                        onChanged: (_) => setModalState(() {}),
                        style: TextStyle(color: palette.textPrimary),
                        decoration: InputDecoration(
                          hintText: l10n.languageSearchHint,
                          hintStyle: TextStyle(color: palette.textMuted),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: palette.primary,
                          ),
                          filled: true,
                          fillColor: palette.backgroundMid.withValues(
                            alpha: 0.45,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: palette.borderSubtle),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: options.length,
                        itemBuilder: (context, idx) {
                          final opt = options[idx];
                          final isSystem =
                              opt.code == LocaleController.systemCode;
                          final selected =
                              localeController.selectedCode == opt.code;
                          return ListTile(
                            leading: Icon(
                              isSystem
                                  ? Icons.phone_android_rounded
                                  : Icons.translate_rounded,
                              color: selected
                                  ? palette.primary
                                  : palette.textSecondary,
                            ),
                            title: Text(
                              isSystem
                                  ? l10n.languageSystemDefault
                                  : opt.nativeName,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              isSystem
                                  ? l10n.languageSystemSubtitle(
                                      localeController.locale.languageCode
                                          .toUpperCase(),
                                    )
                                  : '${opt.englishName} (${opt.code})',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: selected
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: palette.primary,
                                  )
                                : null,
                            onTap: () {
                              localeController.setLanguageCode(opt.code);
                              Navigator.of(sheetCtx).pop();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(searchCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final prefs = controller.playerPrefs;
    final localeController = NeodymLocaleScope.of(context);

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
          l10n.contentSettingsTitle,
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
        child: ListenableBuilder(
          listenable: Listenable.merge([prefs, localeController]),
          builder: (context, _) {
            final appLangDisplay = localeController.isSystemDefault
                ? l10n.languageSystemSubtitle(
                    localeController.locale.languageCode.toUpperCase(),
                  )
                : localeController.currentOption.nativeName;
            final langDisplay =
                prefs.contentLanguage == PlayerPreferencesService.systemCode
                ? l10n.contentSystemDetected(
                    prefs.effectiveContentLanguageCode.toUpperCase(),
                  )
                : PlayerPreferencesService.contentLanguages
                      .firstWhere(
                        (e) => e.code == prefs.contentLanguage,
                        orElse: () => RegionalChoice(
                          code: prefs.contentLanguage,
                          name: prefs.contentLanguage,
                        ),
                      )
                      .name;

            final countryDisplay =
                prefs.contentCountry == PlayerPreferencesService.systemCode
                ? l10n.contentSystemDetected(
                    prefs.effectiveContentCountryCode.toUpperCase(),
                  )
                : PlayerPreferencesService.contentCountries
                      .firstWhere(
                        (e) => e.code == prefs.contentCountry,
                        orElse: () => RegionalChoice(
                          code: prefs.contentCountry,
                          name: prefs.contentCountry,
                        ),
                      )
                      .name;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
              children: [
                // 1. REGIONAL & DISCOVERY (APP LANGUAGE + CONTENT REGION)
                _Header(title: l10n.contentSectionRegional),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.translate_rounded,
                          color: palette.primary,
                        ),
                        title: Text(
                          l10n.languageSettingTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          appLangDisplay,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                        ),
                        onTap: () =>
                            _showAppLanguagePicker(context, localeController),
                      ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.borderSubtle.withValues(alpha: 0.45),
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.language_rounded,
                          color: palette.primary,
                        ),
                        title: Text(
                          l10n.contentLanguageTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          langDisplay,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                        ),
                        onTap: () => _showSearchablePicker(
                          context: context,
                          title: l10n.contentLanguageTitle,
                          options: PlayerPreferencesService.contentLanguages,
                          selectedCode: prefs.contentLanguage,
                          onSelected: (code) async {
                            await prefs.setContentLanguage(code);
                            controller.selectMood(
                              controller.selectedMood,
                              forceRefresh: true,
                            );
                          },
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.borderSubtle.withValues(alpha: 0.45),
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.public_rounded,
                          color: palette.secondary,
                        ),
                        title: Text(
                          l10n.contentCountryTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          countryDisplay,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                        ),
                        onTap: () => _showSearchablePicker(
                          context: context,
                          title: l10n.contentCountryTitle,
                          options: PlayerPreferencesService.contentCountries,
                          selectedCode: prefs.contentCountry,
                          onSelected: (code) async {
                            await prefs.setContentCountry(code);
                            controller.selectMood(
                              controller.selectedMood,
                              forceRefresh: true,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. ONLINE SEARCH FILTERS
                const SizedBox(height: 22),
                _Header(title: l10n.contentSectionFilters),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(
                          l10n.contentHideExplicitTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: prefs.hideExplicitContent,
                        onChanged: prefs.setHideExplicitContent,
                      ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.borderSubtle.withValues(alpha: 0.45),
                      ),
                      SwitchListTile(
                        title: Text(
                          l10n.contentHideMusicVideosTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: prefs.hideMusicVideos,
                        onChanged: prefs.setHideMusicVideos,
                      ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.borderSubtle.withValues(alpha: 0.45),
                      ),
                      SwitchListTile(
                        title: Text(
                          l10n.contentHideShortsTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: prefs.hideYouTubeShorts,
                        onChanged: prefs.setHideYouTubeShorts,
                      ),
                    ],
                  ),
                ),

                // 3. PLAYLIST & ARTIST
                const SizedBox(height: 22),
                _Header(title: l10n.contentSectionPlaylistArtist),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Text(
                          l10n.contentAddPositionTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(l10n.contentPositionTop),
                              selected: prefs.addToPlaylistAtTop,
                              onSelected: (_) =>
                                  prefs.setAddToPlaylistAtTop(true),
                            ),
                            ChoiceChip(
                              label: Text(l10n.contentPositionBottom),
                              selected: !prefs.addToPlaylistAtTop,
                              onSelected: (_) =>
                                  prefs.setAddToPlaylistAtTop(false),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.borderSubtle.withValues(alpha: 0.45),
                      ),
                      SwitchListTile(
                        title: Text(
                          l10n.contentShowArtistDescTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: prefs.showArtistDescription,
                        onChanged: prefs.setShowArtistDescription,
                      ),
                    ],
                  ),
                ),

                // 4. IMPORT PLAYLIST (SPOTIFY / APPLE MUSIC)
                const SizedBox(height: 16),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(16),
                  highlighted: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ImportPlaylistScreen(controller: controller),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          gradient: palette.primaryGradient,
                        ),
                        child: Icon(
                          Icons.cloud_download_rounded,
                          color: palette.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.importPlaylistBannerTitle,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 14.8,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.importPlaylistBannerSubtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 11.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: palette.primary,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          color: palette.primary,
          fontSize: 11.2,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.7,
        ),
      ),
    );
  }
}
