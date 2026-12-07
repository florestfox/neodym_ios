import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/backup_restore_service.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// "Backup & Restore / Pencadangan & Pemulihan" screen allowing users to
/// export or restore their entire local Neodym database (Playlists, Liked Songs,
/// Play History, Online Metadata, and Settings) to `.zip` or `.json`.
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final BackupRestoreService _backupService = const BackupRestoreService();
  bool _busy = false;

  Future<void> _handleExport({required bool asZip}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = context.l10n;
    try {
      final savedPath = await _backupService.exportBackup(
        widget.controller,
        asZip: asZip,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedPath != null
                ? l10n.backupExportSuccessSnack(savedPath)
                : l10n.backupFailedSnack,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleRestore() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = context.l10n;
    final localeController = NeodymLocaleScope.of(context);
    try {
      final summary = await _backupService.pickAndRestoreBackup(
        controller: widget.controller,
        localeController: localeController,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            summary != null
                ? l10n.backupRestoreSuccessSnack(
                    summary.playlistsCount,
                    summary.likedSongsCount,
                  )
                : l10n.backupFailedSnack,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final ctrl = widget.controller;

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
          l10n.backupAndRestoreTitle,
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
          listenable: ctrl,
          builder: (context, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 56),
              children: [
                LiquidGlassContainer(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  highlighted: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.backupSummaryHeading,
                        style: TextStyle(
                          color: palette.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _StatBox(
                            label: l10n.navPlaylists,
                            value: '${ctrl.customPlaylists.length}',
                          ),
                          const SizedBox(width: 10),
                          _StatBox(
                            label: l10n.likedSongs,
                            value: '${ctrl.likedSongs.length}',
                          ),
                          const SizedBox(width: 10),
                          _StatBox(
                            label: l10n.recentlyPlayed,
                            value: '${ctrl.recentlyPlayed.length}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Export .zip
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : () => _handleExport(asZip: true),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.primary,
                      foregroundColor: palette.onPrimary,
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.folder_zip_rounded, size: 20),
                    label: Text(
                      l10n.backupExportZipButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Export .json
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _handleExport(asZip: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimary,
                      side: BorderSide(
                        color: palette.primary.withValues(alpha: 0.55),
                      ),
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(
                      Icons.data_object_rounded,
                      size: 20,
                      color: palette.primary,
                    ),
                    label: Text(
                      l10n.backupExportJsonButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Restore (.zip / .json)
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(16),
                  onTap: _busy ? null : _handleRestore,
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          color: palette.secondary.withValues(alpha: 0.16),
                          border: Border.all(
                            color: palette.secondary.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Icon(
                          Icons.restore_rounded,
                          color: palette.secondary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          l10n.backupRestoreButton,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_busy)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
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

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: palette.backgroundMid.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
