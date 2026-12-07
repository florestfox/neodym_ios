import 'package:material_ui/material_ui.dart';
import 'package:neodym/l10n/app_localizations.dart';
import 'package:neodym/screens/equalizer_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// Complete "Player & Audio / Pemutar dan Audio" Settings screen with solid
/// non-overlapping [AppBar] and grouped cards covering:
/// a. Audio Quality & Effects
/// b. Sleep Timer & Music Alarm
/// c. Queue (all 12 options)
/// d. Others (all 4 options including `wakelock_plus`)
class PlayerAudioSettingsScreen extends StatelessWidget {
  const PlayerAudioSettingsScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  String _qualityLabel(AppLocalizations l10n, AudioQualityLevel level) {
    return switch (level) {
      AudioQualityLevel.auto => l10n.paQualityAuto,
      AudioQualityLevel.low => l10n.paQualityLow,
      AudioQualityLevel.normal => l10n.paQualityNormal,
      AudioQualityLevel.high => l10n.paQualityHigh,
      AudioQualityLevel.highestOpus => l10n.paQualityHighestOpus,
    };
  }

  String _loudnessLabel(AppLocalizations l10n, LoudnessTarget level) {
    return switch (level) {
      LoudnessTarget.quiet => l10n.paLoudnessQuiet,
      LoudnessTarget.balanced => l10n.paLoudnessBalanced,
      LoudnessTarget.loud => l10n.paLoudnessLoud,
    };
  }

  Future<void> _addAlarmFlow(BuildContext context) async {
    final l10n = context.l10n;
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
    );
    if (picked == null || !context.mounted) return;

    final playlists = controller.allPlaylists;
    var chosenId = playlists.isNotEmpty ? playlists.first.id : 'smart_liked';
    var chosenName = playlists.isNotEmpty
        ? playlists.first.name
        : l10n.likedSongs;

    if (playlists.length > 1) {
      final selected = await showModalBottomSheet<({String id, String name})>(
        context: context,
        builder: (sheetCtx) {
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final pl in playlists)
                  ListTile(
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(pl.name),
                    onTap: () => Navigator.of(
                      sheetCtx,
                    ).pop((id: pl.id, name: pl.name)),
                  ),
              ],
            ),
          );
        },
      );
      if (selected != null) {
        chosenId = selected.id;
        chosenName = selected.name;
      }
    }

    await controller.playerPrefs.addAlarm(
      MusicAlarmItem(
        id: 'alarm_${DateTime.now().microsecondsSinceEpoch}',
        hour: picked.hour,
        minute: picked.minute,
        playlistId: chosenId,
        playlistName: chosenName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final prefs = controller.playerPrefs;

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
          l10n.playerAndAudioTitle,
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
          listenable: prefs,
          builder: (context, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
              children: [
                // A. AUDIO QUALITY & EFFECTS
                _GroupHeader(title: l10n.paSectionQualityEffects),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Audio Quality Chips
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                        child: Text(
                          l10n.paAudioQualityTitle,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final q in AudioQualityLevel.values)
                              ChoiceChip(
                                label: Text(_qualityLabel(l10n, q)),
                                selected: prefs.audioQuality == q,
                                onSelected: (_) => prefs.setAudioQuality(q),
                              ),
                          ],
                        ),
                      ),
                      _CardDivider(),

                      // Mobile Data Saver Mode (Hemat Kuota Internet)
                      Builder(
                        builder: (context) {
                          final isId =
                              Localizations.localeOf(context).languageCode ==
                              'id';
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  4,
                                ),
                                child: Text(
                                  isId
                                      ? 'Mode Hemat Kuota Internet'
                                      : 'Mobile Data Saver',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  8,
                                ),
                                child: Text(
                                  isId
                                      ? 'Otomatis menghemat hingga 70% data streaming audio, thumbnail, dan beranda saat memakai paket data seluler.'
                                      : 'Automatically saves up to 70% of streaming audio, cover art, and Home discovery data on mobile networks.',
                                  style: _subStyle(palette),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  12,
                                ),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final entry in [
                                      (
                                        DataSaverMode.auto,
                                        isId
                                            ? 'Otomatis (Seluler)'
                                            : 'Auto (Cellular)',
                                      ),
                                      (
                                        DataSaverMode.on,
                                        isId ? 'Selalu Hemat' : 'Always On',
                                      ),
                                      (
                                        DataSaverMode.off,
                                        isId ? 'Nonaktif' : 'Off',
                                      ),
                                    ])
                                      ChoiceChip(
                                        label: Text(entry.$2),
                                        selected:
                                            prefs.dataSaverMode == entry.$1,
                                        onSelected: (_) =>
                                            prefs.setDataSaverMode(entry.$1),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      _CardDivider(),

                      // Crossfade Toggle + 1..12s Slider
                      SwitchListTile(
                        title: Text(
                          l10n.paCrossfadeTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paCrossfadeSubtitle(prefs.crossfadeSeconds),
                          style: _subStyle(palette),
                        ),
                        value: prefs.crossfadeEnabled,
                        onChanged: prefs.setCrossfadeEnabled,
                      ),
                      if (prefs.crossfadeEnabled)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Slider(
                            value: prefs.crossfadeSeconds.toDouble(),
                            min: 1,
                            max: 12,
                            divisions: 11,
                            label: '${prefs.crossfadeSeconds}s',
                            onChanged: (v) =>
                                prefs.setCrossfadeSeconds(v.round()),
                          ),
                        ),
                      _CardDivider(),

                      // History Duration Slider (10..120s)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.paHistoryDurationTitle,
                              style: _titleStyle(palette),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.paHistoryDurationSubtitle(
                                prefs.historyDurationSeconds,
                              ),
                              style: _subStyle(palette),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Slider(
                          value: prefs.historyDurationSeconds.toDouble(),
                          min: 10,
                          max: 120,
                          divisions: 22,
                          label: '${prefs.historyDurationSeconds}s',
                          onChanged: (v) =>
                              prefs.setHistoryDurationSeconds(v.round()),
                        ),
                      ),
                      _CardDivider(),

                      // Skip Silence & Instant Skip Silence
                      SwitchListTile(
                        title: Text(
                          l10n.paSkipSilenceTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paSkipSilenceSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.skipSilence,
                        onChanged: prefs.setSkipSilence,
                      ),
                      _CardDivider(),
                      SwitchListTile(
                        title: Text(
                          l10n.paInstantSkipSilenceTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paInstantSkipSilenceSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.instantSkipSilence,
                        onChanged: prefs.setInstantSkipSilence,
                      ),
                      _CardDivider(),

                      // Audio Normalization + Loudness Level
                      SwitchListTile(
                        title: Text(
                          l10n.paNormalizationTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paNormalizationSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.audioNormalization,
                        onChanged: prefs.setAudioNormalization,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.paLoudnessLevelTitle,
                              style: _subStyle(palette),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final target in LoudnessTarget.values)
                                  ChoiceChip(
                                    label: Text(_loudnessLabel(l10n, target)),
                                    selected: prefs.loudnessLevel == target,
                                    onSelected: prefs.audioNormalization
                                        ? (_) => prefs.setLoudnessLevel(target)
                                        : null,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _CardDivider(),

                      SwitchListTile(
                        title: Text(
                          l10n.paVarispeedTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paVarispeedSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.enableVarispeed,
                        onChanged: prefs.setEnableVarispeed,
                      ),
                      _CardDivider(),
                      SwitchListTile(
                        title: Text(
                          l10n.paProgressiveSeekTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paProgressiveSeekSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.progressiveSeek,
                        onChanged: prefs.setProgressiveSeek,
                      ),
                      _CardDivider(),
                      ListTile(
                        leading: Icon(
                          Icons.equalizer_rounded,
                          color: palette.primary,
                        ),
                        title: Text(
                          l10n.equalizerAndEffectsTitle,
                          style: _titleStyle(palette),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                EqualizerScreen(controller: controller),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // B. SLEEP TIMER & MUSIC ALARM
                const SizedBox(height: 22),
                _GroupHeader(title: l10n.paSectionSleepAlarm),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(
                          l10n.paAutoSleepTimerTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paAutoSleepTimerSubtitle(prefs.autoSleepMinutes),
                          style: _subStyle(palette),
                        ),
                        value: prefs.autoSleepTimerEnabled,
                        onChanged: prefs.setAutoSleepTimerEnabled,
                      ),
                      _CardDivider(),
                      SwitchListTile(
                        title: Text(
                          l10n.paSleepRepeatTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paSleepRepeatSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.sleepTimerRepeat,
                        onChanged: prefs.setSleepTimerRepeat,
                      ),
                      _CardDivider(),
                      SwitchListTile(
                        title: Text(
                          l10n.paStopAtEndTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paStopAtEndSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.stopAtEndOfSong,
                        onChanged: prefs.setStopAtEndOfSong,
                      ),
                      _CardDivider(),
                      SwitchListTile(
                        title: Text(
                          l10n.paFadeOutTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paFadeOutSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.sleepFadeOut,
                        onChanged: prefs.setSleepFadeOut,
                      ),
                      _CardDivider(),

                      // Music Alarm Scheduler
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.paMusicAlarmTitle,
                                    style: _titleStyle(palette),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l10n.paMusicAlarmSubtitle,
                                    style: _subStyle(palette),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => _addAlarmFlow(context),
                              icon: const Icon(Icons.alarm_add_rounded, size: 17),
                              label: Text(l10n.paAddAlarmButton),
                            ),
                          ],
                        ),
                      ),
                      if (prefs.alarms.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              l10n.paNoAlarmsLabel,
                              style: _subStyle(palette),
                            ),
                          ),
                        )
                      else
                        for (final alarm in prefs.alarms)
                          ListTile(
                            leading: Icon(
                              Icons.alarm_rounded,
                              color: alarm.enabled
                                  ? palette.primary
                                  : palette.textMuted,
                            ),
                            title: Text(
                              alarm.formattedTime,
                              style: _titleStyle(palette),
                            ),
                            subtitle: Text(
                              alarm.playlistName,
                              style: _subStyle(palette),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Switch(
                                  value: alarm.enabled,
                                  onChanged: (v) =>
                                      prefs.toggleAlarm(alarm.id, v),
                                ),
                                IconButton(
                                  onPressed: () => prefs.deleteAlarm(alarm.id),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: palette.textMuted,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      _CardDivider(),
                      ListTile(
                        leading: Icon(
                          Icons.battery_saver_rounded,
                          color: palette.secondary,
                        ),
                        title: Text(
                          l10n.paBatteryReminderTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paBatteryReminderSubtitle,
                          style: _subStyle(palette),
                        ),
                        trailing: Icon(
                          Icons.open_in_new_rounded,
                          size: 18,
                          color: palette.textMuted,
                        ),
                        onTap: AndroidAudioSystemBridge.openBatterySettings,
                      ),
                    ],
                  ),
                ),

                // C. QUEUE
                const SizedBox(height: 22),
                _GroupHeader(title: l10n.paSectionQueue),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      _compactSwitch(
                        palette,
                        l10n.paPersistentQueueTitle,
                        prefs.persistentQueue,
                        prefs.setPersistentQueue,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paAutoRadioQueueTitle,
                        prefs.autoRadioQueue,
                        prefs.setAutoRadioQueue,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paAutoplayTitle,
                        prefs.autoplay,
                        prefs.setAutoplay,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paAutoDownloadLikedTitle,
                        prefs.autoDownloadWhenLiked,
                        prefs.setAutoDownloadWhenLiked,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paRememberShuffleRepeatTitle,
                        prefs.rememberShuffleRepeat,
                        prefs.setRememberShuffleRepeat,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paShufflePlaylistFirstTitle,
                        prefs.shufflePlaylistFirst,
                        prefs.setShufflePlaylistFirst,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paPreventDuplicatesTitle,
                        prefs.preventDuplicateInQueue,
                        prefs.setPreventDuplicateInQueue,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paAutoSkipErrorTitle,
                        prefs.autoSkipOnError,
                        prefs.setAutoSkipOnError,
                      ),
                    ],
                  ),
                ),

                // D. OTHERS (ALL 4 OPTIONS)
                const SizedBox(height: 22),
                _GroupHeader(title: l10n.paSectionOthers),
                LiquidGlassContainer(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      _compactSwitch(
                        palette,
                        l10n.paStopOnTaskRemovalTitle,
                        prefs.stopMusicOnTaskRemoval,
                        prefs.setStopMusicOnTaskRemoval,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paPauseWhenMutedTitle,
                        prefs.pauseWhenMuted,
                        prefs.setPauseWhenMuted,
                      ),
                      _CardDivider(),
                      _compactSwitch(
                        palette,
                        l10n.paResumeBluetoothTitle,
                        prefs.resumeOnBluetoothConnect,
                        prefs.setResumeOnBluetoothConnect,
                      ),
                      _CardDivider(),
                      SwitchListTile(
                        title: Text(
                          l10n.paKeepScreenOnTitle,
                          style: _titleStyle(palette),
                        ),
                        subtitle: Text(
                          l10n.paKeepScreenOnSubtitle,
                          style: _subStyle(palette),
                        ),
                        value: prefs.keepScreenOn,
                        onChanged: prefs.setKeepScreenOn,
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

  Widget _compactSwitch(
    dynamic palette,
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      title: Text(title, style: _titleStyle(palette)),
      value: value,
      onChanged: onChanged,
    );
  }

  TextStyle _titleStyle(dynamic palette) => TextStyle(
    color: palette.textPrimary as Color,
    fontSize: 14.2,
    fontWeight: FontWeight.w700,
  );

  TextStyle _subStyle(dynamic palette) => TextStyle(
    color: palette.textSecondary as Color,
    fontSize: 11.8,
  );
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title});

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

class _CardDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: palette.borderSubtle.withValues(alpha: 0.45),
    );
  }
}
