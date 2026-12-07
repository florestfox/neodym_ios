// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Neodym';

  @override
  String get navHome => '首页';

  @override
  String get navLibrary => '音乐库';

  @override
  String get navPlaylists => '歌单';

  @override
  String get navSettings => '设置';

  @override
  String get backTooltip => 'Back';

  @override
  String get close => 'Close';

  @override
  String get cancel => 'Cancel';

  @override
  String get create => 'Create';

  @override
  String get remove => 'Remove';

  @override
  String get open => 'Open';

  @override
  String get copy => 'Copy';

  @override
  String libraryStatsSubtitle(int songCount, int hiResCount) {
    return '$songCount songs • $hiResCount Hi-Res/Lossless';
  }

  @override
  String get liquidGlassEngineSubtitle => 'Liquid Glass Hi-Res Engine';

  @override
  String get tooltipEqualizerDirect => 'Equalizer & Direct Mode';

  @override
  String get tooltipThemeAppearance => 'Theme & Appearance';

  @override
  String get tooltipRescanAudio => 'Rescan Local Audio';

  @override
  String get smartListsHeading => 'SMART LISTS';

  @override
  String get likedSongs => '我喜欢的音乐';

  @override
  String get recentlyPlayed => '最近播放';

  @override
  String get recentlyAdded => '最近添加';

  @override
  String get mostPlayed => 'Most Played';

  @override
  String get seeAll => 'See All';

  @override
  String get shufflePlay => 'Shuffle';

  @override
  String songCountLabel(int count) {
    return '$count songs';
  }

  @override
  String trackCountLabel(int count) {
    return '$count tracks';
  }

  @override
  String get hiResVaultTitle => 'Hi-Res & Lossless Vault';

  @override
  String hiResVaultSubtitle(int count, String status) {
    return '$count lossless tracks (FLAC/WAV/ALAC) • $status';
  }

  @override
  String get directBitPerfectOn => 'Direct Bit-Perfect ON';

  @override
  String get tapToFilter => 'Tap to filter';

  @override
  String get emptyLibraryTitle => 'Your Audio Library Is Empty';

  @override
  String get emptyLibrarySubtitle =>
      'Add FLAC, WAV, ALAC, MP3, or M4A files on your device and rescan.';

  @override
  String get searchHint =>
      'Search songs, artists, albums, folders, or codec...';

  @override
  String get filterHiResLossless => 'Hi-Res / Lossless';

  @override
  String get filterAll => 'All';

  @override
  String get tabSongs => '歌曲';

  @override
  String get tabAlbums => '专辑';

  @override
  String get tabFolders => '文件夹';

  @override
  String get shuffleAll => 'Shuffle All';

  @override
  String get noSongsFoundTitle => 'No Songs Found';

  @override
  String get noHiResFoundSubtitle =>
      'No Hi-Res / Lossless (FLAC, WAV, ALAC) files match the current filter.';

  @override
  String get noSongsFoundSubtitle =>
      'Make sure your device has local audio files, then rescan.';

  @override
  String get noAlbumsTitle => 'No Albums Yet';

  @override
  String get noAlbumsSubtitle =>
      'Albums are automatically grouped from your local audio metadata.';

  @override
  String get noFoldersTitle => 'No Audio Folders Yet';

  @override
  String get noFoldersSubtitle =>
      'Local storage folders containing audio files will appear here.';

  @override
  String folderHiResSuffix(int count) {
    return ' • $count Hi-Res/Lossless';
  }

  @override
  String get createNewPlaylist => 'Create New Playlist';

  @override
  String get createPlaylistSubtitle =>
      'Unlimited • Supports drag-and-drop track ordering';

  @override
  String get smartListLabel => 'Smart List';

  @override
  String get devicePlaylistLabel => 'Device';

  @override
  String get dragAndDropLabel => 'Drag & Drop';

  @override
  String get deletePlaylistTooltip => 'Delete Playlist';

  @override
  String get categoryAlbum => 'ALBUM';

  @override
  String get categoryFolder => 'FOLDER';

  @override
  String get categorySmartList => 'SMART LIST';

  @override
  String get categoryPlaylist => 'PLAYLIST';

  @override
  String get smartCollectionAuto => 'Smart Collection • Automatic';

  @override
  String get devicePlaylistFull => 'Device Playlist';

  @override
  String get dragDropReorderHint => 'Drag & drop ≡ icon to reorder tracks';

  @override
  String get playAll => 'Play All';

  @override
  String get shuffle => 'Shuffle';

  @override
  String get emptyCollectionHint =>
      'No songs in this collection yet.\nAdd songs via the three-dot menu on any track.';

  @override
  String get removeFromPlaylistTooltip => 'Remove from Playlist';

  @override
  String get collectionDefaultTitle => 'Collection';

  @override
  String get permissionTitle => 'Audio Library Access';

  @override
  String get permissionDescription =>
      'Neodym needs audio/storage permission to scan local & Hi-Res files (FLAC, WAV, ALAC, MP3, M4A) across Songs, Albums, Folders, and Smart Lists.';

  @override
  String get openAppSettings => 'Open App Settings';

  @override
  String get allowAudioAccess => 'Allow Audio Access';

  @override
  String get recheckPermission => 'Check Permission Again';

  @override
  String get scanningLibrary => 'Scanning local audio & Hi-Res metadata...';

  @override
  String get audioAndStudioHeading => 'AUDIO & STUDIO';

  @override
  String get hiResDirectOutputMode => 'Hi-Res Direct Output Mode';

  @override
  String get hiResDirectActiveShort =>
      'Active — EQ & DSP bypassed (Bit-Perfect)';

  @override
  String get hiResDirectInactiveShort => 'Off — EQ & sound effects enabled';

  @override
  String get equalizerAndEffectsTitle => 'Equalizer & Sound Effects';

  @override
  String get equalizerLockedSubtitle => 'Locked (Hi-Res Direct Output active)';

  @override
  String equalizerActiveSubtitle(String preset) {
    return '$preset Preset • Bass, Reverb, Virtualizer';
  }

  @override
  String get themeAndAppearanceTitle => '主题与外观';

  @override
  String get displayAndPerformanceHeading => 'DISPLAY & PERFORMANCE';

  @override
  String get highRefreshRateTitle => 'High Refresh Rate (120fps)';

  @override
  String get ultraSmoothAnimations => 'Ultra-smooth animations';

  @override
  String get powerSavingMode => 'Power saving mode';

  @override
  String get languageHeading => 'LANGUAGE / BAHASA';

  @override
  String get languageSettingTitle => '语言';

  @override
  String get languageEnglishOption => 'English (Default)';

  @override
  String get languageIndonesianOption => 'Bahasa Indonesia';

  @override
  String languageUpdatedMessage(String language) {
    return 'Language switched to $language';
  }

  @override
  String get appInfoHeading => 'APPLICATION INFO';

  @override
  String get aboutNeodymTitle => '关于 Neodym';

  @override
  String aboutCreatedByShort(String version, String creator) {
    return 'v$version • Created by $creator';
  }

  @override
  String get liquidGlassPreview => 'Liquid Glass Live Preview';

  @override
  String get colorModeHeading => 'COLOR MODE';

  @override
  String get adaptiveAlbumGlowTitle => 'Dynamic Thumbnail Color';

  @override
  String get adaptiveAlbumGlowSubtitle =>
      'Automatically adapt interface accents & ambient glow to the song thumbnail';

  @override
  String get glassControlsHeading => 'LIQUID GLASS CONTROLS';

  @override
  String get glassBlurIntensity => 'Glass Blur Intensity';

  @override
  String get panelTransparency => 'Panel Transparency';

  @override
  String get visualizerStyleHeading => 'NOW PLAYING VISUALIZER STYLE';

  @override
  String get visualizerWaveDesc => 'Fluid glowing neon waveforms';

  @override
  String get visualizerBarsDesc => 'Futuristic frequency spectrum bars';

  @override
  String get visualizerPulseDesc => 'Concentric pulsing energy rings';

  @override
  String get equalizerScreenTitle => 'Equalizer & Hi-Res DSP';

  @override
  String get hiResDirectActiveDesc =>
      'Bit-perfect active — Equalizer & DSP bypassed automatically';

  @override
  String get hiResDirectInactiveDesc =>
      'Bypass all EQ & DSP to preserve 24-bit/192kHz signal purity';

  @override
  String outputRouteLabel(String route) {
    return 'Output Route: $route';
  }

  @override
  String get disableDirectToAdjustEq =>
      'Disable Hi-Res Direct Output to adjust EQ & Effects';

  @override
  String get equalizerPresetsHeading => 'EQUALIZER PRESETS';

  @override
  String get fiveBandGraphicEq => '5-Band Graphic EQ';

  @override
  String get soundAndSpatialEffects => 'Sound & Spatial Effects';

  @override
  String get bassBoost => 'Bass Boost';

  @override
  String get reverb => 'Reverb';

  @override
  String get virtualizer => 'Virtualizer';

  @override
  String get aboutTagline =>
      'Cross-platform (Android & iOS) Liquid Glass music player featuring Hi-Res Lossless audio playback, Direct Output Mode, 5-Band Equalizer, and automatic Smart Lists.';

  @override
  String get hiResAudioEngineTitle => 'Hi-Res Audio Engine';

  @override
  String get specPlaybackPipeline => 'Playback Pipeline';

  @override
  String get specAudioResolution => 'Audio Resolution';

  @override
  String get specAudioResolutionValue =>
      'Up to 24-bit / 96kHz – 192kHz Lossless';

  @override
  String get specSupportedCodecs => 'Supported Codecs';

  @override
  String get specOutputDevices => 'Output Devices';

  @override
  String get specOutputDevicesValue =>
      'External USB DAC, Hi-Res Bluetooth & Direct Bypass';

  @override
  String get developerCreditsHeading => 'DEVELOPER CREDITS';

  @override
  String get createdBy => 'Created by';

  @override
  String discordCopiedMessage(String username) {
    return 'Discord username \"$username\" copied to clipboard!';
  }

  @override
  String cannotOpenLinkMessage(String url) {
    return 'Unable to open link: $url';
  }

  @override
  String failedOpenLinkMessage(String url) {
    return 'Failed to open link: $url';
  }

  @override
  String get nowPlayingHeading => '正在播放';

  @override
  String get noTrackPlaying => 'No track is currently playing';

  @override
  String get queueTooltip => 'Play Queue';

  @override
  String get bitPerfectDirectChip => 'BIT-PERFECT DIRECT';

  @override
  String get dspActiveChip => 'DSP ACTIVE';

  @override
  String get addToLikedTooltip => 'Save to Liked Songs';

  @override
  String get removeFromLikedTooltip => 'Remove from Liked Songs';

  @override
  String get playNext => 'Play Next';

  @override
  String playNextSnack(String title) {
    return '\"$title\" will play next';
  }

  @override
  String get addToPlaylist => 'Add to Playlist';

  @override
  String addedToPlaylistSnack(String playlist) {
    return 'Added to \"$playlist\"';
  }

  @override
  String alreadyInPlaylistSnack(String playlist) {
    return 'Song is already in \"$playlist\"';
  }

  @override
  String get newPlaylistDialogTitle => 'New Playlist';

  @override
  String get newPlaylistHint => 'Example: Late Night Hi-Res';

  @override
  String playlistCreatedSnack(String name) {
    return 'Playlist \"$name\" created';
  }

  @override
  String get upNextHeading => 'UP NEXT';

  @override
  String get eqShort => 'EQ';

  @override
  String get directShort => 'Direct';

  @override
  String get playlistShort => 'Playlist';

  @override
  String queueShort(int count) {
    return 'Queue ($count)';
  }

  @override
  String get previousTooltip => 'Previous';

  @override
  String get nextTooltip => 'Next';

  @override
  String get playTooltip => 'Play';

  @override
  String get pauseTooltip => 'Pause';

  @override
  String get shuffleTooltip => 'Shuffle';

  @override
  String repeatTooltip(String mode) {
    return 'Repeat ($mode)';
  }

  @override
  String get supportDeveloperHeading => 'SUPPORT DEVELOPER';

  @override
  String get supportDeveloperTitle => 'Support Developer';

  @override
  String get supportDeveloperDescription =>
      'Enjoying Neodym? Support Nanda_18 to keep the Hi-Res audio updates and new features coming!';

  @override
  String get supportViaSaweria => 'Support via Saweria';

  @override
  String get copySaweriaLinkTooltip => 'Copy Saweria link';

  @override
  String get saweriaLinkCopied => 'Saweria link copied!';

  @override
  String get settingsCatAppearancePerf => 'APPEARANCE & PERFORMANCE';

  @override
  String get settingsCatAudioHiRes => 'AUDIO & HI-RES';

  @override
  String get settingsCatStorageCache => 'STORAGE & CACHE';

  @override
  String get settingsCatAboutNeodym => 'ABOUT NEODYM';

  @override
  String get glassBlurEffectTitle => 'Glass Blur Effect';

  @override
  String get glassBlurEffectSubtitle =>
      'Disable if animations feel heavy on your device';

  @override
  String get searchFilterAll => 'All';

  @override
  String get searchFilterOnline => 'Online';

  @override
  String get searchFilterLocal => 'Local';

  @override
  String get searchOnlineHint =>
      'Search songs, artists, or paste Spotify link...';

  @override
  String get searchOnlineAction => 'Search';

  @override
  String get spotifyImportAction => 'Import Spotify';

  @override
  String get searchingOnlineLabel => 'Searching YouTube Music & Spotify...';

  @override
  String get resolvingStreamLabel => 'Loading audio stream...';

  @override
  String get streamFailedSnack =>
      'Unable to load online stream. Check your connection.';

  @override
  String get streamPreviewFallbackSnack =>
      'Playing 30s audio preview (full stream busy).';

  @override
  String spotifyImportedSnack(int count) {
    return 'Matched $count tracks from Spotify';
  }

  @override
  String get spotifyNotFoundSnack => 'Could not read public Spotify link';

  @override
  String get moodRelax => 'Relax';

  @override
  String get moodFeelGood => 'Feel Good';

  @override
  String get moodEnergize => 'Energize';

  @override
  String get moodCommute => 'Commute';

  @override
  String get moodFocus => 'Focus';

  @override
  String get continueListening => 'Continue Listening';

  @override
  String get quickPicks => 'Quick Picks';

  @override
  String get loadingMoodPicks => 'Loading recommendations...';

  @override
  String get offlineDownloadsTitle => 'Offline Downloads';

  @override
  String get downloadForOffline => 'Download Offline';

  @override
  String get downloadedOffline => 'Saved Offline';

  @override
  String get removeOfflineDownload => 'Remove Offline File';

  @override
  String downloadSuccessSnack(String title) {
    return 'Saved \"$title\" for offline playback';
  }

  @override
  String get downloadFailedSnack => 'Download failed. Please try again.';

  @override
  String get storageAndCacheTitle => 'Storage & Cache';

  @override
  String storageCacheSummary(String cacheSize, int offlineCount) {
    return '$cacheSize cache • $offlineCount offline';
  }

  @override
  String get enableAudioCacheTitle => 'Enable Audio Cache';

  @override
  String get enableAudioCacheSubtitle =>
      'Cache streamed songs locally for instant replay';

  @override
  String get maxAudioCacheLabel => 'Max Audio Cache';

  @override
  String get maxImageCacheLabel => 'Max Image Cache';

  @override
  String get currentUsageHeading => 'CURRENT USAGE';

  @override
  String get audioCacheUsageLabel => 'Audio Cache';

  @override
  String get imageCacheUsageLabel => 'Image Cache';

  @override
  String get offlineDownloadsUsageLabel => 'Offline Downloads';

  @override
  String get clearCacheButton => 'Clear Cache';

  @override
  String get cacheClearedSnack => 'Audio & image cache cleared';

  @override
  String get noOfflineDownloadsHint =>
      'No offline songs yet.\nTap Download on any online track to save it here.';

  @override
  String appVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get badgeHiResLossless => 'HI-RES LOSSLESS';

  @override
  String get badgeHqStream => 'HQ STREAM';

  @override
  String get shortcutLyrics => '歌词';

  @override
  String get shortcutQueue => '队列';

  @override
  String get shortcutShare => '分享';

  @override
  String get shortcutSleepTimer => '睡眠定时';

  @override
  String get sleepTimerTitle => 'Sleep Timer';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String sleepTimerActiveLabel(String time) {
    return 'Stops in $time';
  }

  @override
  String get sleepTimerCancel => 'Turn Off Timer';

  @override
  String sleepTimerSetSnack(int minutes) {
    return 'Sleep timer set for $minutes minutes';
  }

  @override
  String get sleepTimerCancelledSnack => 'Sleep timer turned off';

  @override
  String get lyricsNotFound =>
      'No embedded lyrics found for this track.\nLocal MP3/FLAC files with embedded ID3/USLT lyrics will appear here automatically.';

  @override
  String get shareTrackCopiedSnack => 'Track info copied to share!';

  @override
  String get songOptionsTooltip => 'Track Options';

  @override
  String get actionStartRadio => 'Start Radio';

  @override
  String get actionCopyLink => 'Copy Link';

  @override
  String get actionShareSongCard => 'Share Song Card';

  @override
  String get actionViewArtist => 'View Artist';

  @override
  String get actionAddToLibrary => 'Add to Library';

  @override
  String get actionSavedInLibrary => 'In Your Library';

  @override
  String get actionPinToSpeedDial => 'Pin to Speed Dial';

  @override
  String get actionUnpinSpeedDial => 'Unpin from Speed Dial';

  @override
  String get actionDownload => 'Download';

  @override
  String get actionLocalFileReady => 'Stored Locally on Device';

  @override
  String get actionDetails => 'Details';

  @override
  String get actionEqualizer => 'Equalizer';

  @override
  String get actionSystemEqualizer => 'System Equalizer';

  @override
  String get actionAdvanced => 'Advanced';

  @override
  String radioStartedSnack(int count) {
    return 'Radio started with $count tracks';
  }

  @override
  String get radioUnavailableSnack => 'Could not build radio queue right now';

  @override
  String get linkCopiedSnack => 'Track link copied!';

  @override
  String pinnedSpeedDialSnack(String title) {
    return 'Pinned \"$title\" to Speed Dial';
  }

  @override
  String unpinnedSpeedDialSnack(String title) {
    return 'Removed \"$title\" from Speed Dial';
  }

  @override
  String get systemEqUnavailableSnack =>
      'System Equalizer is not available on this device';

  @override
  String get speedDialHeading => 'SPEED DIAL';

  @override
  String get trackDetailsTitle => 'Track Details';

  @override
  String get detailCodec => 'Codec';

  @override
  String get detailBitDepth => 'Bit Depth';

  @override
  String get detailSampleRate => 'Sample Rate';

  @override
  String get detailBitrate => 'Bitrate';

  @override
  String get detailDuration => 'Duration';

  @override
  String get detailSource => 'Source / Path';

  @override
  String get advancedAudioTitle => 'Advanced Audio';

  @override
  String get tempoLabel => 'Tempo (Speed)';

  @override
  String get pitchLabel => 'Pitch';

  @override
  String get resetDefaults => 'Reset';

  @override
  String get shareCardSubtitle => 'Listening on Neodym Hi-Res Audio';

  @override
  String get copyCardText => 'Copy Share Card';

  @override
  String get lyricsSyncedBadge => 'SYNCED';

  @override
  String get lyricsStaticBadge => 'PLAIN';

  @override
  String get lyricsSourceLocalLrc => 'Local .LRC';

  @override
  String get lyricsSourceCached => 'Offline Cache';

  @override
  String get lyricsSourceLrclib => 'LRCLIB';

  @override
  String get lyricsSourceEmbedded => 'Embedded Tag';

  @override
  String get lyricsLoading => 'Searching synced lyrics...';

  @override
  String get lyricsEmptyTitle => 'No Lyrics Found';

  @override
  String get lyricsEmptySubtitle =>
      'Place a matching .lrc file next to your audio file or connect to the internet to fetch synced lyrics automatically from LRCLIB.';

  @override
  String get lyricsRetryButton => 'Search Again';

  @override
  String get lyricsTapToSeekHint => 'Tap any line to jump';

  @override
  String get lyricsResyncButton => 'Sync';

  @override
  String get shareLyricsButton => 'Share Lyrics';

  @override
  String get shareLyricsCancel => 'Cancel';

  @override
  String shareLyricsPrompt(int count) {
    return 'Select 1–4 lyric lines ($count/4)';
  }

  @override
  String get shareLyricsMaxReachedSnack => 'You can select up to 4 lyric lines';

  @override
  String shareLyricsContinueButton(int count) {
    return 'Share Card ($count)';
  }

  @override
  String get settingsCatSocial => 'SOCIAL & SYNC';

  @override
  String get listenTogetherTitle => '一起听';

  @override
  String get listenTogetherMenuSubtitle => 'Listen with friends in real time';

  @override
  String get listenTogetherSubtitle =>
      'Listen to music together with your friends in real time. Create a room to become a host, or join an existing room with a code.';

  @override
  String get ltStatusDisconnected => 'Disconnected';

  @override
  String get ltStatusConnecting => 'Connecting...';

  @override
  String get ltStatusConnected => 'Connected';

  @override
  String get ltRoleHost => 'Host';

  @override
  String get ltRoleGuest => 'Guest';

  @override
  String get ltConnectButton => 'Connect';

  @override
  String get ltCreateRoomButton => 'Create Room';

  @override
  String get ltLeaveRoomButton => 'Leave Room';

  @override
  String get ltSessionCodeHeading => 'SESSION CODE';

  @override
  String get ltCopyCodeTooltip => 'Copy session code';

  @override
  String ltCodeCopiedSnack(String code) {
    return 'Session code $code copied!';
  }

  @override
  String ltPeersOnlineLabel(int count) {
    return '$count listening';
  }

  @override
  String ltPingLabel(int ms) {
    return 'Ping $ms ms';
  }

  @override
  String get ltIdentityCardTitle => 'IDENTITY & SESSION';

  @override
  String get ltUsernameLabel => 'Username';

  @override
  String get ltUsernameHint => 'Enter your display name';

  @override
  String get ltSessionCodeLabel => 'Session Code';

  @override
  String get ltSessionCodeHint => '6-character code (e.g. ND8K2X)';

  @override
  String get ltInvalidCodeSnack =>
      'Enter a valid 6-character session code to join, or tap Create Room to host.';

  @override
  String get ltSuggestCurrentSongButton => 'Suggest Current Song to Host';

  @override
  String get ltSongSuggestedSnack => 'Sent song suggestion to host';

  @override
  String get ltSettingsCardTitle => 'Settings';

  @override
  String get ltSettingsCardSubtitle =>
      'Server URL, approvals, volume sync & logs';

  @override
  String get ltSettingsPageTitle => 'Listen Together Settings';

  @override
  String get ltBlockedUsersTitle => 'Blocked users';

  @override
  String get ltNoBlockedUsers => 'No blocked users';

  @override
  String get ltUnblockButton => 'Unblock';

  @override
  String get ltBlockUserAction => 'Block';

  @override
  String ltUserBlockedSnack(String username) {
    return 'Blocked $username';
  }

  @override
  String ltUserUnblockedSnack(String username) {
    return 'Unblocked $username';
  }

  @override
  String get ltServerUrlTitle => 'Server URL';

  @override
  String get ltServerPresetCloud => 'Default Cloud Relay (WebSocket)';

  @override
  String get ltServerPresetLocal => 'Local Wi-Fi / Hotspot Direct';

  @override
  String get ltServerPresetCustom => 'Custom WebSocket URL';

  @override
  String get ltServerCustomHint => 'wss://your-sync-server.example/ws';

  @override
  String get ltAutoApproveJoinsTitle => 'Auto-approve join requests';

  @override
  String get ltAutoApproveJoinsSubtitle =>
      'Allow guests to enter without manual host prompt';

  @override
  String get ltAutoApproveSuggestionsTitle => 'Auto-approve song suggestions';

  @override
  String get ltAutoApproveSuggestionsSubtitle =>
      'Allow guests to add songs directly to host queue';

  @override
  String get ltSyncHostVolumeTitle => 'Sync host volume';

  @override
  String get ltSyncHostVolumeSubtitle =>
      'Match guest volume level to the host automatically';

  @override
  String get ltViewLogsTitle => 'View logs';

  @override
  String get ltViewLogsSubtitle =>
      'Connection history, ping status & sync messages';

  @override
  String get ltLogsPageTitle => 'Sync Logs';

  @override
  String get ltCopyLogsButton => 'Copy Logs';

  @override
  String get ltClearLogsButton => 'Clear';

  @override
  String get ltLogsCopiedSnack => 'Sync logs copied to clipboard';

  @override
  String get ltLogsEmpty => 'No sync events recorded yet.';

  @override
  String get ltJoinRequestDialogTitle => 'Join Request';

  @override
  String ltJoinRequestDialogBody(String username) {
    return '$username wants to join your Listen Together room.';
  }

  @override
  String get ltApproveButton => 'Approve';

  @override
  String get ltRejectButton => 'Decline';

  @override
  String get ltSongSuggestionDialogTitle => 'Song Suggestion';

  @override
  String ltSongSuggestionDialogBody(
    String username,
    String title,
    String artist,
  ) {
    return '$username suggested \"$title\" by $artist.';
  }

  @override
  String get ltWaitingHostApproval => 'Waiting for host approval...';

  @override
  String get ltJoinRejectedSnack => 'Join request was declined by host';

  @override
  String get ltConnectedParticipantsHeading => 'PARTICIPANTS';

  @override
  String ltLocalHostAddressHint(String url) {
    return 'Direct LAN URL: $url';
  }

  @override
  String get uiStyleHeading => '界面风格';

  @override
  String get uiStyleLiquidGlass => 'Liquid Glass';

  @override
  String get uiStyleLiquidGlassDesc =>
      'Modern translucent glass gradients with soft luminous borders';

  @override
  String get uiStyleAmoled => 'AMOLED Pure Black';

  @override
  String get uiStyleAmoledDesc =>
      'Pitch-black #000000 backdrop with thin outlines to save OLED battery';

  @override
  String get uiStyleMaterialTonal => 'Material Tonal';

  @override
  String get uiStyleMaterialTonalDesc =>
      'Soft solid Material 3 tonal cards adapting to active album artwork';

  @override
  String get uiStyleMinimalist => 'Clean Minimalist';

  @override
  String get uiStyleMinimalistDesc =>
      'Flat, ultra-crisp contrast with the lightest possible GPU load';

  @override
  String get dynamicIslandTitle => '灵动岛播放器';

  @override
  String get dynamicIslandSubtitle =>
      'Show an interactive pill capsule at the top of the screen while music is playing';

  @override
  String get animatedArtworkTitle => 'Animated Artwork / Canvas';

  @override
  String get animatedArtworkSubtitle =>
      'Show subtle motion & ambient canvas loop on Now Playing cover (turn off to save battery)';

  @override
  String get languageSystemDefault => '跟随系统语言';

  @override
  String languageSystemSubtitle(String code) {
    return 'Automatically adapts to your phone language ($code)';
  }

  @override
  String get languageSearchHint => 'Search world languages...';

  @override
  String get importPlaylistTitle => '导入歌单';

  @override
  String get importPlaylistBannerTitle => 'Bring playlists from Spotify';

  @override
  String get importPlaylistBannerSubtitle =>
      'Paste a Spotify or Apple Music playlist/album link, and Neodym will build the same playlist in your Library.';

  @override
  String get importPlaylistUrlHint =>
      'Paste Spotify or Apple Music playlist/album URL...';

  @override
  String get importPlaylistPasteButton => 'Paste';

  @override
  String get importPlaylistStartButton => 'Import to Library';

  @override
  String importPlaylistMatchingProgress(int done, int total, String title) {
    return 'Matching $done of $total: $title';
  }

  @override
  String importPlaylistSuccessSnack(String name, int count) {
    return 'Imported \"$name\" ($count songs) to Library!';
  }

  @override
  String get importPlaylistEmptySnack =>
      'Could not read songs from that link. Make sure it is a public Spotify or Apple Music playlist/album URL.';

  @override
  String get spotifyTokenOptionalTitle =>
      'Connect Spotify Session / OAuth Token (Optional)';

  @override
  String get spotifyTokenHint =>
      'Optional Bearer token for larger Spotify playlists or Canvas metadata';

  @override
  String get playerAndAudioTitle => '播放器与音频';

  @override
  String get playerAndAudioSubtitle =>
      'Quality, crossfade, silence skip, queue, alarms & playback';

  @override
  String get paSectionQualityEffects => 'AUDIO QUALITY & EFFECTS';

  @override
  String get paAudioQualityTitle => 'Audio Quality';

  @override
  String get paQualityAuto => 'Auto';

  @override
  String get paQualityLow => 'Low';

  @override
  String get paQualityNormal => 'Normal';

  @override
  String get paQualityHigh => 'High';

  @override
  String get paQualityHighestOpus => 'Highest (Opus)';

  @override
  String get paCrossfadeTitle => 'Crossfade';

  @override
  String paCrossfadeSubtitle(int seconds) {
    return 'Smoothly blend between consecutive tracks (${seconds}s)';
  }

  @override
  String get paHistoryDurationTitle => 'History Duration';

  @override
  String paHistoryDurationSubtitle(int seconds) {
    return 'Minimum listen threshold before logging play history (${seconds}s)';
  }

  @override
  String get paSkipSilenceTitle => 'Skip Silence';

  @override
  String get paSkipSilenceSubtitle =>
      'Automatically trim quiet gaps in audio playback';

  @override
  String get paInstantSkipSilenceTitle => 'Instant Skip Silence';

  @override
  String get paInstantSkipSilenceSubtitle =>
      'Jump immediately past silent passages without fade delay';

  @override
  String get paNormalizationTitle => 'Audio Normalization';

  @override
  String get paNormalizationSubtitle =>
      'Maintain consistent loudness across different albums';

  @override
  String get paLoudnessLevelTitle => 'Loudness Level';

  @override
  String get paLoudnessQuiet => 'Quiet (-18 dB)';

  @override
  String get paLoudnessBalanced => 'Balanced (-14 dB)';

  @override
  String get paLoudnessLoud => 'Loud (-11 dB)';

  @override
  String get paAudioOffloadTitle => 'Enable Audio Offload';

  @override
  String get paAudioOffloadSubtitle =>
      'Offload decoding to low-power audio DSP hardware when supported';

  @override
  String get paVarispeedTitle => 'Enable Varispeed';

  @override
  String get paVarispeedSubtitle =>
      'Allow independent tempo and pitch speed adjustments';

  @override
  String get paHardwareProcessingTitle => 'Hardware Audio Processing';

  @override
  String get paHardwareProcessingSubtitle =>
      'Use native device audio pipeline effects when available';

  @override
  String get paProgressiveSeekTitle => 'Progressive Seek';

  @override
  String get paProgressiveSeekSubtitle =>
      'Incrementally step forward/backward by +5 seconds per tap';

  @override
  String get paSectionSleepAlarm => 'SLEEP TIMER & ALARM';

  @override
  String get paAutoSleepTimerTitle => 'Auto Sleep Timer';

  @override
  String paAutoSleepTimerSubtitle(int minutes) {
    return 'Start a ${minutes}m sleep timer automatically during late sessions';
  }

  @override
  String get paSleepRepeatTitle => 'Repeat';

  @override
  String get paSleepRepeatSubtitle =>
      'Re-arm sleep timer automatically for the next session';

  @override
  String get paStopAtEndTitle => 'Stop at End of Current Song';

  @override
  String get paStopAtEndSubtitle =>
      'Finish the active song before pausing when timer expires';

  @override
  String get paFadeOutTitle => 'Fade Out';

  @override
  String get paFadeOutSubtitle =>
      'Gradually lower volume before sleep timer pauses playback';

  @override
  String get paMusicAlarmTitle => 'Music Alarm';

  @override
  String get paMusicAlarmSubtitle =>
      'Schedule automatic playlist playback at chosen times';

  @override
  String get paAddAlarmButton => 'Add Alarm';

  @override
  String get paNoAlarmsLabel => 'No music alarms scheduled yet';

  @override
  String get paBatteryReminderTitle => 'Disable Battery Optimization';

  @override
  String get paBatteryReminderSubtitle =>
      'Allow Neodym to run unrestricted so scheduled music alarms fire reliably';

  @override
  String get paSectionQueue => 'QUEUE';

  @override
  String get paPersistentQueueTitle => 'Persistent Queue';

  @override
  String get paAutoLoadMoreTitle => 'Auto-load More Songs';

  @override
  String get paAutoRadioQueueTitle => 'Auto Radio Queue';

  @override
  String get paAutoplayTitle => 'Autoplay';

  @override
  String get paDisableAutoLoadRepeatAllTitle =>
      'Disable Auto-load in Repeat All';

  @override
  String get paAutoDownloadLikedTitle => 'Auto-download When Liked';

  @override
  String get paEnableSimilarContentTitle => 'Enable Similar Content';

  @override
  String get paPersistentShuffleTitle => 'Persistent Shuffle';

  @override
  String get paRememberShuffleRepeatTitle => 'Remember Shuffle & Repeat State';

  @override
  String get paShufflePlaylistFirstTitle => 'Shuffle Playlist/Album First';

  @override
  String get paPreventDuplicatesTitle => 'Prevent Duplicate Songs in Queue';

  @override
  String get paAutoSkipErrorTitle => 'Auto-skip on Error';

  @override
  String get paSectionOthers => 'OTHERS';

  @override
  String get paStopOnTaskRemovalTitle => 'Stop Music on Task Removal';

  @override
  String get paPauseWhenMutedTitle => 'Pause Music When Media Muted';

  @override
  String get paResumeBluetoothTitle => 'Resume on Bluetooth Connect';

  @override
  String get paKeepScreenOnTitle => 'Keep Screen On';

  @override
  String get paKeepScreenOnSubtitle =>
      'Prevent the display from turning off while the music player is open';

  @override
  String get contentSettingsTitle => '内容';

  @override
  String get contentSettingsSubtitle =>
      'Regional language & country, search filters & playlist rules';

  @override
  String get contentSectionRegional => 'REGIONAL & DISCOVERY';

  @override
  String get contentLanguageTitle => 'Default Content Language';

  @override
  String get contentCountryTitle => 'Default Content Country';

  @override
  String contentSystemDetected(String value) {
    return 'System Default ($value)';
  }

  @override
  String get contentSearchRegionHint => 'Search language or country...';

  @override
  String get contentSectionFilters => 'ONLINE SEARCH FILTERS';

  @override
  String get contentHideExplicitTitle => 'Hide Explicit Content';

  @override
  String get contentHideMusicVideosTitle => 'Hide Music Videos';

  @override
  String get contentHideShortsTitle => 'Hide YouTube Shorts';

  @override
  String get contentSectionPlaylistArtist => 'PLAYLIST & ARTIST';

  @override
  String get contentAddPositionTitle => 'Add to Playlist Position';

  @override
  String get contentPositionTop => 'Top of playlist';

  @override
  String get contentPositionBottom => 'Bottom of playlist';

  @override
  String get contentShowArtistDescTitle => 'Show Artist Description';

  @override
  String get backupAndRestoreTitle => '备份与恢复';

  @override
  String get backupAndRestoreSubtitle =>
      'Export or restore playlists, liked songs, history & settings';

  @override
  String get backupSummaryHeading => 'LOCAL DATA SNAPSHOT';

  @override
  String get backupExportZipButton => 'Export Backup (.zip)';

  @override
  String get backupExportJsonButton => 'Export Backup (.json)';

  @override
  String get backupRestoreButton => 'Restore from Backup (.zip / .json)';

  @override
  String backupExportSuccessSnack(String path) {
    return 'Backup saved to: $path';
  }

  @override
  String backupRestoreSuccessSnack(int playlists, int likes) {
    return 'Backup restored! ($playlists playlists, $likes liked songs)';
  }

  @override
  String get backupFailedSnack =>
      'Backup/Restore action could not be completed';

  @override
  String get navSearch => 'Search';

  @override
  String get moodAll => 'All';

  @override
  String get searchTabOnline => 'Online';

  @override
  String get searchTabDevice => 'Device';

  @override
  String get searchOnlineIdleTitle => 'Explore 5 Music Ecosystems';

  @override
  String get searchOnlineIdleSubtitle =>
      'Search YT Music, Spotify, Apple Music, Deezer & SoundCloud — or paste a public link to stream 100% ad-free.';

  @override
  String get searchDeviceHint => 'Filter songs stored on this device...';

  @override
  String get trendingNewReleases => 'Trending & New Releases';

  @override
  String get offlineBannerText => 'Offline Mode — Showing Device Music';

  @override
  String get tabPlaylists => 'Playlists';

  @override
  String get tabOffline => 'Downloaded';

  @override
  String get deviceSongsHeading => 'On This Device';

  @override
  String get platformAll => 'All';

  @override
  String get platformYtMusic => 'YT Music';

  @override
  String get platformSpotify => 'Spotify';

  @override
  String get platformAppleMusic => 'Apple Music';

  @override
  String get platformDeezer => 'Deezer';

  @override
  String get platformSoundCloud => 'SoundCloud';

  @override
  String get shareCardImageButton => 'Share PNG Card';

  @override
  String get shareCardThemeLabel => 'Card Theme';

  @override
  String get shareCardWatermark => 'Listening on Neodym';

  @override
  String get shareCardGeneratingLabel => 'Rendering PNG...';

  @override
  String radioStartedBasedOnSnack(String title, int count) {
    return 'Radio started based on \"$title\" ($count songs)';
  }

  @override
  String get overlayPermTitle => 'Enable Dynamic Island on Home Screen';

  @override
  String get overlayPermBody =>
      'Allow \"Display over other apps\" so Neodym\'s floating Dynamic Island capsule stays visible on your phone Home Screen while music plays.';

  @override
  String get overlayPermAllowButton => 'Allow Overlay';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String get navHome => '首頁';

  @override
  String get navLibrary => '音樂庫';

  @override
  String get navPlaylists => '播放清單';

  @override
  String get navSettings => '設定';

  @override
  String get likedSongs => '喜愛的歌曲';

  @override
  String get recentlyPlayed => '最近播放';

  @override
  String get recentlyAdded => '最近新增';

  @override
  String get tabSongs => '歌曲';

  @override
  String get tabAlbums => '專輯';

  @override
  String get tabFolders => '資料夾';

  @override
  String get themeAndAppearanceTitle => '主題與外觀';

  @override
  String get languageSettingTitle => '語言';

  @override
  String get aboutNeodymTitle => '關於 Neodym';

  @override
  String get nowPlayingHeading => '正在播放';

  @override
  String get shortcutLyrics => '歌詞';

  @override
  String get shortcutQueue => '佇列';

  @override
  String get shortcutShare => '分享';

  @override
  String get shortcutSleepTimer => '睡眠計時器';

  @override
  String get listenTogetherTitle => '一起聽';

  @override
  String get uiStyleHeading => '介面風格';

  @override
  String get dynamicIslandTitle => '動態島播放器';

  @override
  String get languageSystemDefault => '跟隨系統語言';

  @override
  String get importPlaylistTitle => '匯入播放清單';

  @override
  String get playerAndAudioTitle => '播放器與音訊';

  @override
  String get contentSettingsTitle => '內容';

  @override
  String get backupAndRestoreTitle => '備份與還原';
}
