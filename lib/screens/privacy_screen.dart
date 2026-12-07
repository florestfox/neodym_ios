import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/floating_mini_player.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// Dedicated `Privasi` (`Privacy`) screen matching reference Video A:
/// - **RIWAYAT MENDENGARKAN** (`LISTENING HISTORY`):
///   - `Jeda riwayat mendengarkan` (`Pause listening history`) switch
///   - `Hapus riwayat mendengarkan` (`Clear listening history`) with `Batalkan` / `OK` confirmation
/// - **RIWAYAT PENCARIAN** (`SEARCH HISTORY`):
///   - `Jeda riwayat pencarian` (`Pause search history`) switch
///   - `Hapus riwayat pencarian` (`Clear search history`) with `Batalkan` / `OK` confirmation
/// - **LAINNYA** (`OTHER`):
///   - `Nonaktifkan tangkapan layar` (`Disable screenshot`) backed by Android `FLAG_SECURE`
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  Future<void> _confirmClearListenHistory(BuildContext context) async {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Text(
          isId
              ? 'Apakah Anda yakin ingin menghapus semua riwayat mendengarkan?'
              : 'Are you sure you want to clear all listening history?',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 15,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              isId ? 'Batalkan' : 'Cancel',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'OK',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.clearPlayHistory();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isId
                  ? 'Semua riwayat mendengarkan telah dihapus'
                  : 'All listening history cleared',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmClearSearchHistory(BuildContext context) async {
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Text(
          isId
              ? 'Apakah Anda yakin ingin menghapus semua riwayat pencarian?'
              : 'Are you sure you want to clear all search history?',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 15,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              isId ? 'Batalkan' : 'Cancel',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'OK',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.clearSearchHistory();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isId
                  ? 'Semua riwayat pencarian telah dihapus'
                  : 'All search history cleared',
            ),
          ),
        );
      }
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
          isId ? 'Privasi' : 'Privacy',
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
              listenable: Listenable.merge([
                controller.playerPrefs,
                controller,
              ]),
              builder: (context, _) {
                final prefs = controller.playerPrefs;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 148),
                  children: [
                    // 1. RIWAYAT MENDENGARKAN
                    _PrivacySectionLabel(
                      title: isId ? 'RIWAYAT MENDENGARKAN' : 'LISTENING HISTORY',
                    ),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          _PrivacySwitchTile(
                            icon: Icons.history_toggle_off_rounded,
                            accent: palette.primary,
                            title: isId
                                ? 'Jeda riwayat mendengarkan'
                                : 'Pause listening history',
                            value: prefs.pauseListenHistory,
                            onChanged: prefs.setPauseListenHistory,
                          ),
                          Divider(
                            height: 1,
                            indent: 66,
                            color: palette.borderSubtle.withValues(alpha: 0.6),
                          ),
                          _PrivacyActionTile(
                            icon: Icons.delete_sweep_rounded,
                            accent: const Color(0xFFE0B45A),
                            title: isId
                                ? 'Hapus riwayat mendengarkan'
                                : 'Clear listening history',
                            onTap: () => _confirmClearListenHistory(context),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    // 2. RIWAYAT PENCARIAN
                    _PrivacySectionLabel(
                      title: isId ? 'RIWAYAT PENCARIAN' : 'SEARCH HISTORY',
                    ),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          _PrivacySwitchTile(
                            icon: Icons.search_off_rounded,
                            accent: palette.primary,
                            title: isId
                                ? 'Jeda riwayat pencarian'
                                : 'Pause search history',
                            value: prefs.pauseSearchHistory,
                            onChanged: prefs.setPauseSearchHistory,
                          ),
                          Divider(
                            height: 1,
                            indent: 66,
                            color: palette.borderSubtle.withValues(alpha: 0.6),
                          ),
                          _PrivacyActionTile(
                            icon: Icons.clear_all_rounded,
                            accent: const Color(0xFFE0B45A),
                            title: isId
                                ? 'Hapus riwayat pencarian'
                                : 'Clear search history',
                            onTap: () => _confirmClearSearchHistory(context),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    // 3. LAINNYA (Disable screenshot -> FLAG_SECURE)
                    _PrivacySectionLabel(
                      title: isId ? 'LAINNYA' : 'OTHER',
                    ),
                    LiquidGlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: _PrivacySwitchTile(
                        icon: Icons.screenshot_outlined,
                        accent: palette.secondary,
                        title: isId
                            ? 'Nonaktifkan tangkapan layar'
                            : 'Disable screenshot',
                        subtitle: isId
                            ? 'Saat opsi ini aktif, tangkapan layar dan tampilan aplikasi pada daftar Aplikasi Terkini akan dinonaktifkan.'
                            : 'When enabled, screenshots and app preview in Recent Apps will be disabled.',
                        value: prefs.disableScreenshots,
                        onChanged: prefs.setDisableScreenshots,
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

class _PrivacySectionLabel extends StatelessWidget {
  const _PrivacySectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        title,
        style: TextStyle(
          color: palette.textMuted,
          fontSize: 11.2,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
    );
  }
}

class _PrivacySwitchTile extends StatelessWidget {
  const _PrivacySwitchTile({
    required this.icon,
    required this.accent,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: accent.withValues(alpha: 0.16),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        height: 1.38,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _PrivacyActionTile extends StatelessWidget {
  const _PrivacyActionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: accent.withValues(alpha: 0.16),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}
