import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_id.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_th.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('id'),
    Locale('ja'),
    Locale('ko'),
    Locale('pt'),
    Locale('ru'),
    Locale('th'),
    Locale('tr'),
    Locale('vi'),
    Locale('zh'),
    Locale('zh', 'TW'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Neodym'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// No description provided for @navPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get navPlaylists;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @backTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backTooltip;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @libraryStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{songCount} songs • {hiResCount} Hi-Res/Lossless'**
  String libraryStatsSubtitle(int songCount, int hiResCount);

  /// No description provided for @liquidGlassEngineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass Hi-Res Engine'**
  String get liquidGlassEngineSubtitle;

  /// No description provided for @tooltipEqualizerDirect.
  ///
  /// In en, this message translates to:
  /// **'Equalizer & Direct Mode'**
  String get tooltipEqualizerDirect;

  /// No description provided for @tooltipThemeAppearance.
  ///
  /// In en, this message translates to:
  /// **'Theme & Appearance'**
  String get tooltipThemeAppearance;

  /// No description provided for @tooltipRescanAudio.
  ///
  /// In en, this message translates to:
  /// **'Rescan Local Audio'**
  String get tooltipRescanAudio;

  /// No description provided for @smartListsHeading.
  ///
  /// In en, this message translates to:
  /// **'SMART LISTS'**
  String get smartListsHeading;

  /// No description provided for @likedSongs.
  ///
  /// In en, this message translates to:
  /// **'Liked Songs'**
  String get likedSongs;

  /// No description provided for @recentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get recentlyPlayed;

  /// No description provided for @recentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get recentlyAdded;

  /// No description provided for @mostPlayed.
  ///
  /// In en, this message translates to:
  /// **'Most Played'**
  String get mostPlayed;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll;

  /// No description provided for @shufflePlay.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shufflePlay;

  /// No description provided for @songCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} songs'**
  String songCountLabel(int count);

  /// No description provided for @trackCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String trackCountLabel(int count);

  /// No description provided for @hiResVaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Hi-Res & Lossless Vault'**
  String get hiResVaultTitle;

  /// No description provided for @hiResVaultSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} lossless tracks (FLAC/WAV/ALAC) • {status}'**
  String hiResVaultSubtitle(int count, String status);

  /// No description provided for @directBitPerfectOn.
  ///
  /// In en, this message translates to:
  /// **'Direct Bit-Perfect ON'**
  String get directBitPerfectOn;

  /// No description provided for @tapToFilter.
  ///
  /// In en, this message translates to:
  /// **'Tap to filter'**
  String get tapToFilter;

  /// No description provided for @emptyLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Audio Library Is Empty'**
  String get emptyLibraryTitle;

  /// No description provided for @emptyLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add FLAC, WAV, ALAC, MP3, or M4A files on your device and rescan.'**
  String get emptyLibrarySubtitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs, artists, albums, folders, or codec...'**
  String get searchHint;

  /// No description provided for @filterHiResLossless.
  ///
  /// In en, this message translates to:
  /// **'Hi-Res / Lossless'**
  String get filterHiResLossless;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @tabSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get tabSongs;

  /// No description provided for @tabAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get tabAlbums;

  /// No description provided for @tabFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get tabFolders;

  /// No description provided for @shuffleAll.
  ///
  /// In en, this message translates to:
  /// **'Shuffle All'**
  String get shuffleAll;

  /// No description provided for @noSongsFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'No Songs Found'**
  String get noSongsFoundTitle;

  /// No description provided for @noHiResFoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No Hi-Res / Lossless (FLAC, WAV, ALAC) files match the current filter.'**
  String get noHiResFoundSubtitle;

  /// No description provided for @noSongsFoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Make sure your device has local audio files, then rescan.'**
  String get noSongsFoundSubtitle;

  /// No description provided for @noAlbumsTitle.
  ///
  /// In en, this message translates to:
  /// **'No Albums Yet'**
  String get noAlbumsTitle;

  /// No description provided for @noAlbumsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Albums are automatically grouped from your local audio metadata.'**
  String get noAlbumsSubtitle;

  /// No description provided for @noFoldersTitle.
  ///
  /// In en, this message translates to:
  /// **'No Audio Folders Yet'**
  String get noFoldersTitle;

  /// No description provided for @noFoldersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local storage folders containing audio files will appear here.'**
  String get noFoldersSubtitle;

  /// No description provided for @folderHiResSuffix.
  ///
  /// In en, this message translates to:
  /// **' • {count} Hi-Res/Lossless'**
  String folderHiResSuffix(int count);

  /// No description provided for @createNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create New Playlist'**
  String get createNewPlaylist;

  /// No description provided for @createPlaylistSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unlimited • Supports drag-and-drop track ordering'**
  String get createPlaylistSubtitle;

  /// No description provided for @smartListLabel.
  ///
  /// In en, this message translates to:
  /// **'Smart List'**
  String get smartListLabel;

  /// No description provided for @devicePlaylistLabel.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get devicePlaylistLabel;

  /// No description provided for @dragAndDropLabel.
  ///
  /// In en, this message translates to:
  /// **'Drag & Drop'**
  String get dragAndDropLabel;

  /// No description provided for @deletePlaylistTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete Playlist'**
  String get deletePlaylistTooltip;

  /// No description provided for @categoryAlbum.
  ///
  /// In en, this message translates to:
  /// **'ALBUM'**
  String get categoryAlbum;

  /// No description provided for @categoryFolder.
  ///
  /// In en, this message translates to:
  /// **'FOLDER'**
  String get categoryFolder;

  /// No description provided for @categorySmartList.
  ///
  /// In en, this message translates to:
  /// **'SMART LIST'**
  String get categorySmartList;

  /// No description provided for @categoryPlaylist.
  ///
  /// In en, this message translates to:
  /// **'PLAYLIST'**
  String get categoryPlaylist;

  /// No description provided for @smartCollectionAuto.
  ///
  /// In en, this message translates to:
  /// **'Smart Collection • Automatic'**
  String get smartCollectionAuto;

  /// No description provided for @devicePlaylistFull.
  ///
  /// In en, this message translates to:
  /// **'Device Playlist'**
  String get devicePlaylistFull;

  /// No description provided for @dragDropReorderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag & drop ≡ icon to reorder tracks'**
  String get dragDropReorderHint;

  /// No description provided for @playAll.
  ///
  /// In en, this message translates to:
  /// **'Play All'**
  String get playAll;

  /// No description provided for @shuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shuffle;

  /// No description provided for @emptyCollectionHint.
  ///
  /// In en, this message translates to:
  /// **'No songs in this collection yet.\nAdd songs via the three-dot menu on any track.'**
  String get emptyCollectionHint;

  /// No description provided for @removeFromPlaylistTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove from Playlist'**
  String get removeFromPlaylistTooltip;

  /// No description provided for @collectionDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get collectionDefaultTitle;

  /// No description provided for @permissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Library Access'**
  String get permissionTitle;

  /// No description provided for @permissionDescription.
  ///
  /// In en, this message translates to:
  /// **'Neodym needs audio/storage permission to scan local & Hi-Res files (FLAC, WAV, ALAC, MP3, M4A) across Songs, Albums, Folders, and Smart Lists.'**
  String get permissionDescription;

  /// No description provided for @openAppSettings.
  ///
  /// In en, this message translates to:
  /// **'Open App Settings'**
  String get openAppSettings;

  /// No description provided for @allowAudioAccess.
  ///
  /// In en, this message translates to:
  /// **'Allow Audio Access'**
  String get allowAudioAccess;

  /// No description provided for @recheckPermission.
  ///
  /// In en, this message translates to:
  /// **'Check Permission Again'**
  String get recheckPermission;

  /// No description provided for @scanningLibrary.
  ///
  /// In en, this message translates to:
  /// **'Scanning local audio & Hi-Res metadata...'**
  String get scanningLibrary;

  /// No description provided for @audioAndStudioHeading.
  ///
  /// In en, this message translates to:
  /// **'AUDIO & STUDIO'**
  String get audioAndStudioHeading;

  /// No description provided for @hiResDirectOutputMode.
  ///
  /// In en, this message translates to:
  /// **'Hi-Res Direct Output Mode'**
  String get hiResDirectOutputMode;

  /// No description provided for @hiResDirectActiveShort.
  ///
  /// In en, this message translates to:
  /// **'Active — EQ & DSP bypassed (Bit-Perfect)'**
  String get hiResDirectActiveShort;

  /// No description provided for @hiResDirectInactiveShort.
  ///
  /// In en, this message translates to:
  /// **'Off — EQ & sound effects enabled'**
  String get hiResDirectInactiveShort;

  /// No description provided for @equalizerAndEffectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Equalizer & Sound Effects'**
  String get equalizerAndEffectsTitle;

  /// No description provided for @equalizerLockedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Locked (Hi-Res Direct Output active)'**
  String get equalizerLockedSubtitle;

  /// No description provided for @equalizerActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{preset} Preset • Bass, Reverb, Virtualizer'**
  String equalizerActiveSubtitle(String preset);

  /// No description provided for @themeAndAppearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme & Appearance'**
  String get themeAndAppearanceTitle;

  /// No description provided for @displayAndPerformanceHeading.
  ///
  /// In en, this message translates to:
  /// **'DISPLAY & PERFORMANCE'**
  String get displayAndPerformanceHeading;

  /// No description provided for @highRefreshRateTitle.
  ///
  /// In en, this message translates to:
  /// **'High Refresh Rate (120fps)'**
  String get highRefreshRateTitle;

  /// No description provided for @ultraSmoothAnimations.
  ///
  /// In en, this message translates to:
  /// **'Ultra-smooth animations'**
  String get ultraSmoothAnimations;

  /// No description provided for @powerSavingMode.
  ///
  /// In en, this message translates to:
  /// **'Power saving mode'**
  String get powerSavingMode;

  /// No description provided for @languageHeading.
  ///
  /// In en, this message translates to:
  /// **'LANGUAGE / BAHASA'**
  String get languageHeading;

  /// No description provided for @languageSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Language / Bahasa'**
  String get languageSettingTitle;

  /// No description provided for @languageEnglishOption.
  ///
  /// In en, this message translates to:
  /// **'English (Default)'**
  String get languageEnglishOption;

  /// No description provided for @languageIndonesianOption.
  ///
  /// In en, this message translates to:
  /// **'Bahasa Indonesia'**
  String get languageIndonesianOption;

  /// No description provided for @languageUpdatedMessage.
  ///
  /// In en, this message translates to:
  /// **'Language switched to {language}'**
  String languageUpdatedMessage(String language);

  /// No description provided for @appInfoHeading.
  ///
  /// In en, this message translates to:
  /// **'APPLICATION INFO'**
  String get appInfoHeading;

  /// No description provided for @aboutNeodymTitle.
  ///
  /// In en, this message translates to:
  /// **'About Neodym'**
  String get aboutNeodymTitle;

  /// No description provided for @aboutCreatedByShort.
  ///
  /// In en, this message translates to:
  /// **'v{version} • Created by {creator}'**
  String aboutCreatedByShort(String version, String creator);

  /// No description provided for @liquidGlassPreview.
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass Live Preview'**
  String get liquidGlassPreview;

  /// No description provided for @colorModeHeading.
  ///
  /// In en, this message translates to:
  /// **'COLOR MODE'**
  String get colorModeHeading;

  /// No description provided for @adaptiveAlbumGlowTitle.
  ///
  /// In en, this message translates to:
  /// **'Dynamic Thumbnail Color'**
  String get adaptiveAlbumGlowTitle;

  /// No description provided for @adaptiveAlbumGlowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically adapt interface accents & ambient glow to the song thumbnail'**
  String get adaptiveAlbumGlowSubtitle;

  /// No description provided for @glassControlsHeading.
  ///
  /// In en, this message translates to:
  /// **'LIQUID GLASS CONTROLS'**
  String get glassControlsHeading;

  /// No description provided for @glassBlurIntensity.
  ///
  /// In en, this message translates to:
  /// **'Glass Blur Intensity'**
  String get glassBlurIntensity;

  /// No description provided for @panelTransparency.
  ///
  /// In en, this message translates to:
  /// **'Panel Transparency'**
  String get panelTransparency;

  /// No description provided for @visualizerStyleHeading.
  ///
  /// In en, this message translates to:
  /// **'NOW PLAYING VISUALIZER STYLE'**
  String get visualizerStyleHeading;

  /// No description provided for @visualizerWaveDesc.
  ///
  /// In en, this message translates to:
  /// **'Fluid glowing neon waveforms'**
  String get visualizerWaveDesc;

  /// No description provided for @visualizerBarsDesc.
  ///
  /// In en, this message translates to:
  /// **'Futuristic frequency spectrum bars'**
  String get visualizerBarsDesc;

  /// No description provided for @visualizerPulseDesc.
  ///
  /// In en, this message translates to:
  /// **'Concentric pulsing energy rings'**
  String get visualizerPulseDesc;

  /// No description provided for @equalizerScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Equalizer & Hi-Res DSP'**
  String get equalizerScreenTitle;

  /// No description provided for @hiResDirectActiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Bit-perfect active — Equalizer & DSP bypassed automatically'**
  String get hiResDirectActiveDesc;

  /// No description provided for @hiResDirectInactiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Bypass all EQ & DSP to preserve 24-bit/192kHz signal purity'**
  String get hiResDirectInactiveDesc;

  /// No description provided for @outputRouteLabel.
  ///
  /// In en, this message translates to:
  /// **'Output Route: {route}'**
  String outputRouteLabel(String route);

  /// No description provided for @disableDirectToAdjustEq.
  ///
  /// In en, this message translates to:
  /// **'Disable Hi-Res Direct Output to adjust EQ & Effects'**
  String get disableDirectToAdjustEq;

  /// No description provided for @equalizerPresetsHeading.
  ///
  /// In en, this message translates to:
  /// **'EQUALIZER PRESETS'**
  String get equalizerPresetsHeading;

  /// No description provided for @fiveBandGraphicEq.
  ///
  /// In en, this message translates to:
  /// **'5-Band Graphic EQ'**
  String get fiveBandGraphicEq;

  /// No description provided for @soundAndSpatialEffects.
  ///
  /// In en, this message translates to:
  /// **'Sound & Spatial Effects'**
  String get soundAndSpatialEffects;

  /// No description provided for @bassBoost.
  ///
  /// In en, this message translates to:
  /// **'Bass Boost'**
  String get bassBoost;

  /// No description provided for @reverb.
  ///
  /// In en, this message translates to:
  /// **'Reverb'**
  String get reverb;

  /// No description provided for @virtualizer.
  ///
  /// In en, this message translates to:
  /// **'Virtualizer'**
  String get virtualizer;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'Cross-platform (Android & iOS) Liquid Glass music player featuring Hi-Res Lossless audio playback, Direct Output Mode, 5-Band Equalizer, and automatic Smart Lists.'**
  String get aboutTagline;

  /// No description provided for @hiResAudioEngineTitle.
  ///
  /// In en, this message translates to:
  /// **'Hi-Res Audio Engine'**
  String get hiResAudioEngineTitle;

  /// No description provided for @specPlaybackPipeline.
  ///
  /// In en, this message translates to:
  /// **'Playback Pipeline'**
  String get specPlaybackPipeline;

  /// No description provided for @specAudioResolution.
  ///
  /// In en, this message translates to:
  /// **'Audio Resolution'**
  String get specAudioResolution;

  /// No description provided for @specAudioResolutionValue.
  ///
  /// In en, this message translates to:
  /// **'Up to 24-bit / 96kHz – 192kHz Lossless'**
  String get specAudioResolutionValue;

  /// No description provided for @specSupportedCodecs.
  ///
  /// In en, this message translates to:
  /// **'Supported Codecs'**
  String get specSupportedCodecs;

  /// No description provided for @specOutputDevices.
  ///
  /// In en, this message translates to:
  /// **'Output Devices'**
  String get specOutputDevices;

  /// No description provided for @specOutputDevicesValue.
  ///
  /// In en, this message translates to:
  /// **'External USB DAC, Hi-Res Bluetooth & Direct Bypass'**
  String get specOutputDevicesValue;

  /// No description provided for @developerCreditsHeading.
  ///
  /// In en, this message translates to:
  /// **'DEVELOPER CREDITS'**
  String get developerCreditsHeading;

  /// No description provided for @createdBy.
  ///
  /// In en, this message translates to:
  /// **'Created by'**
  String get createdBy;

  /// No description provided for @discordCopiedMessage.
  ///
  /// In en, this message translates to:
  /// **'Discord username \"{username}\" copied to clipboard!'**
  String discordCopiedMessage(String username);

  /// No description provided for @cannotOpenLinkMessage.
  ///
  /// In en, this message translates to:
  /// **'Unable to open link: {url}'**
  String cannotOpenLinkMessage(String url);

  /// No description provided for @failedOpenLinkMessage.
  ///
  /// In en, this message translates to:
  /// **'Failed to open link: {url}'**
  String failedOpenLinkMessage(String url);

  /// No description provided for @nowPlayingHeading.
  ///
  /// In en, this message translates to:
  /// **'NOW PLAYING'**
  String get nowPlayingHeading;

  /// No description provided for @noTrackPlaying.
  ///
  /// In en, this message translates to:
  /// **'No track is currently playing'**
  String get noTrackPlaying;

  /// No description provided for @queueTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play Queue'**
  String get queueTooltip;

  /// No description provided for @bitPerfectDirectChip.
  ///
  /// In en, this message translates to:
  /// **'BIT-PERFECT DIRECT'**
  String get bitPerfectDirectChip;

  /// No description provided for @dspActiveChip.
  ///
  /// In en, this message translates to:
  /// **'DSP ACTIVE'**
  String get dspActiveChip;

  /// No description provided for @addToLikedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Save to Liked Songs'**
  String get addToLikedTooltip;

  /// No description provided for @removeFromLikedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove from Liked Songs'**
  String get removeFromLikedTooltip;

  /// No description provided for @playNext.
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get playNext;

  /// No description provided for @playNextSnack.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" will play next'**
  String playNextSnack(String title);

  /// No description provided for @addToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get addToPlaylist;

  /// No description provided for @addedToPlaylistSnack.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{playlist}\"'**
  String addedToPlaylistSnack(String playlist);

  /// No description provided for @alreadyInPlaylistSnack.
  ///
  /// In en, this message translates to:
  /// **'Song is already in \"{playlist}\"'**
  String alreadyInPlaylistSnack(String playlist);

  /// No description provided for @newPlaylistDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get newPlaylistDialogTitle;

  /// No description provided for @newPlaylistHint.
  ///
  /// In en, this message translates to:
  /// **'Example: Late Night Hi-Res'**
  String get newPlaylistHint;

  /// No description provided for @playlistCreatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\" created'**
  String playlistCreatedSnack(String name);

  /// No description provided for @upNextHeading.
  ///
  /// In en, this message translates to:
  /// **'UP NEXT'**
  String get upNextHeading;

  /// No description provided for @eqShort.
  ///
  /// In en, this message translates to:
  /// **'EQ'**
  String get eqShort;

  /// No description provided for @directShort.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get directShort;

  /// No description provided for @playlistShort.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get playlistShort;

  /// No description provided for @queueShort.
  ///
  /// In en, this message translates to:
  /// **'Queue ({count})'**
  String queueShort(int count);

  /// No description provided for @previousTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previousTooltip;

  /// No description provided for @nextTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get nextTooltip;

  /// No description provided for @playTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playTooltip;

  /// No description provided for @pauseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseTooltip;

  /// No description provided for @shuffleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shuffleTooltip;

  /// No description provided for @repeatTooltip.
  ///
  /// In en, this message translates to:
  /// **'Repeat ({mode})'**
  String repeatTooltip(String mode);

  /// No description provided for @supportDeveloperHeading.
  ///
  /// In en, this message translates to:
  /// **'SUPPORT DEVELOPER'**
  String get supportDeveloperHeading;

  /// No description provided for @supportDeveloperTitle.
  ///
  /// In en, this message translates to:
  /// **'Support Developer'**
  String get supportDeveloperTitle;

  /// No description provided for @supportDeveloperDescription.
  ///
  /// In en, this message translates to:
  /// **'Enjoying Neodym? Support Nanda_18 to keep the Hi-Res audio updates and new features coming!'**
  String get supportDeveloperDescription;

  /// No description provided for @supportViaSaweria.
  ///
  /// In en, this message translates to:
  /// **'Support via Saweria'**
  String get supportViaSaweria;

  /// No description provided for @copySaweriaLinkTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy Saweria link'**
  String get copySaweriaLinkTooltip;

  /// No description provided for @saweriaLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Saweria link copied!'**
  String get saweriaLinkCopied;

  /// No description provided for @settingsCatAppearancePerf.
  ///
  /// In en, this message translates to:
  /// **'APPEARANCE & PERFORMANCE'**
  String get settingsCatAppearancePerf;

  /// No description provided for @settingsCatAudioHiRes.
  ///
  /// In en, this message translates to:
  /// **'AUDIO & HI-RES'**
  String get settingsCatAudioHiRes;

  /// No description provided for @settingsCatStorageCache.
  ///
  /// In en, this message translates to:
  /// **'STORAGE & CACHE'**
  String get settingsCatStorageCache;

  /// No description provided for @settingsCatAboutNeodym.
  ///
  /// In en, this message translates to:
  /// **'ABOUT NEODYM'**
  String get settingsCatAboutNeodym;

  /// No description provided for @glassBlurEffectTitle.
  ///
  /// In en, this message translates to:
  /// **'Glass Blur Effect'**
  String get glassBlurEffectTitle;

  /// No description provided for @glassBlurEffectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Disable if animations feel heavy on your device'**
  String get glassBlurEffectSubtitle;

  /// No description provided for @searchFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchFilterAll;

  /// No description provided for @searchFilterOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get searchFilterOnline;

  /// No description provided for @searchFilterLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get searchFilterLocal;

  /// No description provided for @searchOnlineHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs, artists, or paste Spotify link...'**
  String get searchOnlineHint;

  /// No description provided for @searchOnlineAction.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchOnlineAction;

  /// No description provided for @spotifyImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import Spotify'**
  String get spotifyImportAction;

  /// No description provided for @searchingOnlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Searching YouTube Music & Spotify...'**
  String get searchingOnlineLabel;

  /// No description provided for @resolvingStreamLabel.
  ///
  /// In en, this message translates to:
  /// **'Loading audio stream...'**
  String get resolvingStreamLabel;

  /// No description provided for @streamFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Unable to load online stream. Check your connection.'**
  String get streamFailedSnack;

  /// No description provided for @streamPreviewFallbackSnack.
  ///
  /// In en, this message translates to:
  /// **'Playing 30s audio preview (full stream busy).'**
  String get streamPreviewFallbackSnack;

  /// No description provided for @spotifyImportedSnack.
  ///
  /// In en, this message translates to:
  /// **'Matched {count} tracks from Spotify'**
  String spotifyImportedSnack(int count);

  /// No description provided for @spotifyNotFoundSnack.
  ///
  /// In en, this message translates to:
  /// **'Could not read public Spotify link'**
  String get spotifyNotFoundSnack;

  /// No description provided for @moodRelax.
  ///
  /// In en, this message translates to:
  /// **'Relax'**
  String get moodRelax;

  /// No description provided for @moodFeelGood.
  ///
  /// In en, this message translates to:
  /// **'Feel Good'**
  String get moodFeelGood;

  /// No description provided for @moodEnergize.
  ///
  /// In en, this message translates to:
  /// **'Energize'**
  String get moodEnergize;

  /// No description provided for @moodCommute.
  ///
  /// In en, this message translates to:
  /// **'Commute'**
  String get moodCommute;

  /// No description provided for @moodFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get moodFocus;

  /// No description provided for @continueListening.
  ///
  /// In en, this message translates to:
  /// **'Continue Listening'**
  String get continueListening;

  /// No description provided for @quickPicks.
  ///
  /// In en, this message translates to:
  /// **'Quick Picks'**
  String get quickPicks;

  /// No description provided for @loadingMoodPicks.
  ///
  /// In en, this message translates to:
  /// **'Loading recommendations...'**
  String get loadingMoodPicks;

  /// No description provided for @offlineDownloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline Downloads'**
  String get offlineDownloadsTitle;

  /// No description provided for @downloadForOffline.
  ///
  /// In en, this message translates to:
  /// **'Download Offline'**
  String get downloadForOffline;

  /// No description provided for @downloadedOffline.
  ///
  /// In en, this message translates to:
  /// **'Saved Offline'**
  String get downloadedOffline;

  /// No description provided for @removeOfflineDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove Offline File'**
  String get removeOfflineDownload;

  /// No description provided for @downloadSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{title}\" for offline playback'**
  String downloadSuccessSnack(String title);

  /// No description provided for @downloadFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Please try again.'**
  String get downloadFailedSnack;

  /// No description provided for @storageAndCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage & Cache'**
  String get storageAndCacheTitle;

  /// No description provided for @storageCacheSummary.
  ///
  /// In en, this message translates to:
  /// **'{cacheSize} cache • {offlineCount} offline'**
  String storageCacheSummary(String cacheSize, int offlineCount);

  /// No description provided for @enableAudioCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Audio Cache'**
  String get enableAudioCacheTitle;

  /// No description provided for @enableAudioCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cache streamed songs locally for instant replay'**
  String get enableAudioCacheSubtitle;

  /// No description provided for @maxAudioCacheLabel.
  ///
  /// In en, this message translates to:
  /// **'Max Audio Cache'**
  String get maxAudioCacheLabel;

  /// No description provided for @maxImageCacheLabel.
  ///
  /// In en, this message translates to:
  /// **'Max Image Cache'**
  String get maxImageCacheLabel;

  /// No description provided for @currentUsageHeading.
  ///
  /// In en, this message translates to:
  /// **'CURRENT USAGE'**
  String get currentUsageHeading;

  /// No description provided for @audioCacheUsageLabel.
  ///
  /// In en, this message translates to:
  /// **'Audio Cache'**
  String get audioCacheUsageLabel;

  /// No description provided for @imageCacheUsageLabel.
  ///
  /// In en, this message translates to:
  /// **'Image Cache'**
  String get imageCacheUsageLabel;

  /// No description provided for @offlineDownloadsUsageLabel.
  ///
  /// In en, this message translates to:
  /// **'Offline Downloads'**
  String get offlineDownloadsUsageLabel;

  /// No description provided for @clearCacheButton.
  ///
  /// In en, this message translates to:
  /// **'Clear Cache'**
  String get clearCacheButton;

  /// No description provided for @cacheClearedSnack.
  ///
  /// In en, this message translates to:
  /// **'Audio & image cache cleared'**
  String get cacheClearedSnack;

  /// No description provided for @noOfflineDownloadsHint.
  ///
  /// In en, this message translates to:
  /// **'No offline songs yet.\nTap Download on any online track to save it here.'**
  String get noOfflineDownloadsHint;

  /// No description provided for @appVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String appVersionLabel(String version);

  /// No description provided for @badgeHiResLossless.
  ///
  /// In en, this message translates to:
  /// **'HI-RES LOSSLESS'**
  String get badgeHiResLossless;

  /// No description provided for @badgeHqStream.
  ///
  /// In en, this message translates to:
  /// **'HQ STREAM'**
  String get badgeHqStream;

  /// No description provided for @shortcutLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get shortcutLyrics;

  /// No description provided for @shortcutQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get shortcutQueue;

  /// No description provided for @shortcutShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shortcutShare;

  /// No description provided for @shortcutSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get shortcutSleepTimer;

  /// No description provided for @sleepTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get sleepTimerTitle;

  /// No description provided for @sleepTimerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String sleepTimerMinutes(int minutes);

  /// No description provided for @sleepTimerActiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Stops in {time}'**
  String sleepTimerActiveLabel(String time);

  /// No description provided for @sleepTimerCancel.
  ///
  /// In en, this message translates to:
  /// **'Turn Off Timer'**
  String get sleepTimerCancel;

  /// No description provided for @sleepTimerSetSnack.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer set for {minutes} minutes'**
  String sleepTimerSetSnack(int minutes);

  /// No description provided for @sleepTimerCancelledSnack.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer turned off'**
  String get sleepTimerCancelledSnack;

  /// No description provided for @lyricsNotFound.
  ///
  /// In en, this message translates to:
  /// **'No embedded lyrics found for this track.\nLocal MP3/FLAC files with embedded ID3/USLT lyrics will appear here automatically.'**
  String get lyricsNotFound;

  /// No description provided for @shareTrackCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Track info copied to share!'**
  String get shareTrackCopiedSnack;

  /// No description provided for @songOptionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Track Options'**
  String get songOptionsTooltip;

  /// No description provided for @actionStartRadio.
  ///
  /// In en, this message translates to:
  /// **'Start Radio'**
  String get actionStartRadio;

  /// No description provided for @actionCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy Link'**
  String get actionCopyLink;

  /// No description provided for @actionShareSongCard.
  ///
  /// In en, this message translates to:
  /// **'Share Song Card'**
  String get actionShareSongCard;

  /// No description provided for @actionViewArtist.
  ///
  /// In en, this message translates to:
  /// **'View Artist'**
  String get actionViewArtist;

  /// No description provided for @actionAddToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add to Library'**
  String get actionAddToLibrary;

  /// No description provided for @actionSavedInLibrary.
  ///
  /// In en, this message translates to:
  /// **'In Your Library'**
  String get actionSavedInLibrary;

  /// No description provided for @actionPinToSpeedDial.
  ///
  /// In en, this message translates to:
  /// **'Pin to Speed Dial'**
  String get actionPinToSpeedDial;

  /// No description provided for @actionUnpinSpeedDial.
  ///
  /// In en, this message translates to:
  /// **'Unpin from Speed Dial'**
  String get actionUnpinSpeedDial;

  /// No description provided for @actionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get actionDownload;

  /// No description provided for @actionLocalFileReady.
  ///
  /// In en, this message translates to:
  /// **'Stored Locally on Device'**
  String get actionLocalFileReady;

  /// No description provided for @actionDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get actionDetails;

  /// No description provided for @actionEqualizer.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get actionEqualizer;

  /// No description provided for @actionSystemEqualizer.
  ///
  /// In en, this message translates to:
  /// **'System Equalizer'**
  String get actionSystemEqualizer;

  /// No description provided for @actionAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get actionAdvanced;

  /// No description provided for @radioStartedSnack.
  ///
  /// In en, this message translates to:
  /// **'Radio started with {count} tracks'**
  String radioStartedSnack(int count);

  /// No description provided for @radioUnavailableSnack.
  ///
  /// In en, this message translates to:
  /// **'Could not build radio queue right now'**
  String get radioUnavailableSnack;

  /// No description provided for @linkCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Track link copied!'**
  String get linkCopiedSnack;

  /// No description provided for @pinnedSpeedDialSnack.
  ///
  /// In en, this message translates to:
  /// **'Pinned \"{title}\" to Speed Dial'**
  String pinnedSpeedDialSnack(String title);

  /// No description provided for @unpinnedSpeedDialSnack.
  ///
  /// In en, this message translates to:
  /// **'Removed \"{title}\" from Speed Dial'**
  String unpinnedSpeedDialSnack(String title);

  /// No description provided for @systemEqUnavailableSnack.
  ///
  /// In en, this message translates to:
  /// **'System Equalizer is not available on this device'**
  String get systemEqUnavailableSnack;

  /// No description provided for @speedDialHeading.
  ///
  /// In en, this message translates to:
  /// **'SPEED DIAL'**
  String get speedDialHeading;

  /// No description provided for @trackDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Track Details'**
  String get trackDetailsTitle;

  /// No description provided for @detailCodec.
  ///
  /// In en, this message translates to:
  /// **'Codec'**
  String get detailCodec;

  /// No description provided for @detailBitDepth.
  ///
  /// In en, this message translates to:
  /// **'Bit Depth'**
  String get detailBitDepth;

  /// No description provided for @detailSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Sample Rate'**
  String get detailSampleRate;

  /// No description provided for @detailBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get detailBitrate;

  /// No description provided for @detailDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get detailDuration;

  /// No description provided for @detailSource.
  ///
  /// In en, this message translates to:
  /// **'Source / Path'**
  String get detailSource;

  /// No description provided for @advancedAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Advanced Audio'**
  String get advancedAudioTitle;

  /// No description provided for @tempoLabel.
  ///
  /// In en, this message translates to:
  /// **'Tempo (Speed)'**
  String get tempoLabel;

  /// No description provided for @pitchLabel.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get pitchLabel;

  /// No description provided for @resetDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetDefaults;

  /// No description provided for @shareCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Listening on Neodym Hi-Res Audio'**
  String get shareCardSubtitle;

  /// No description provided for @copyCardText.
  ///
  /// In en, this message translates to:
  /// **'Copy Share Card'**
  String get copyCardText;

  /// No description provided for @lyricsSyncedBadge.
  ///
  /// In en, this message translates to:
  /// **'SYNCED'**
  String get lyricsSyncedBadge;

  /// No description provided for @lyricsStaticBadge.
  ///
  /// In en, this message translates to:
  /// **'PLAIN'**
  String get lyricsStaticBadge;

  /// No description provided for @lyricsSourceLocalLrc.
  ///
  /// In en, this message translates to:
  /// **'Local .LRC'**
  String get lyricsSourceLocalLrc;

  /// No description provided for @lyricsSourceCached.
  ///
  /// In en, this message translates to:
  /// **'Offline Cache'**
  String get lyricsSourceCached;

  /// No description provided for @lyricsSourceLrclib.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB'**
  String get lyricsSourceLrclib;

  /// No description provided for @lyricsSourceEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Embedded Tag'**
  String get lyricsSourceEmbedded;

  /// No description provided for @lyricsLoading.
  ///
  /// In en, this message translates to:
  /// **'Searching synced lyrics...'**
  String get lyricsLoading;

  /// No description provided for @lyricsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Lyrics Found'**
  String get lyricsEmptyTitle;

  /// No description provided for @lyricsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Place a matching .lrc file next to your audio file or connect to the internet to fetch synced lyrics automatically from LRCLIB.'**
  String get lyricsEmptySubtitle;

  /// No description provided for @lyricsRetryButton.
  ///
  /// In en, this message translates to:
  /// **'Search Again'**
  String get lyricsRetryButton;

  /// No description provided for @lyricsTapToSeekHint.
  ///
  /// In en, this message translates to:
  /// **'Tap any line to jump'**
  String get lyricsTapToSeekHint;

  /// No description provided for @lyricsResyncButton.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get lyricsResyncButton;

  /// No description provided for @shareLyricsButton.
  ///
  /// In en, this message translates to:
  /// **'Share Lyrics'**
  String get shareLyricsButton;

  /// No description provided for @shareLyricsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get shareLyricsCancel;

  /// No description provided for @shareLyricsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select 1–4 lyric lines ({count}/4)'**
  String shareLyricsPrompt(int count);

  /// No description provided for @shareLyricsMaxReachedSnack.
  ///
  /// In en, this message translates to:
  /// **'You can select up to 4 lyric lines'**
  String get shareLyricsMaxReachedSnack;

  /// No description provided for @shareLyricsContinueButton.
  ///
  /// In en, this message translates to:
  /// **'Share Card ({count})'**
  String shareLyricsContinueButton(int count);

  /// No description provided for @settingsCatSocial.
  ///
  /// In en, this message translates to:
  /// **'SOCIAL & SYNC'**
  String get settingsCatSocial;

  /// No description provided for @listenTogetherTitle.
  ///
  /// In en, this message translates to:
  /// **'Listen Together'**
  String get listenTogetherTitle;

  /// No description provided for @listenTogetherMenuSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Listen with friends in real time'**
  String get listenTogetherMenuSubtitle;

  /// No description provided for @listenTogetherSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Listen to music together with your friends in real time. Create a room to become a host, or join an existing room with a code.'**
  String get listenTogetherSubtitle;

  /// No description provided for @ltStatusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get ltStatusDisconnected;

  /// No description provided for @ltStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get ltStatusConnecting;

  /// No description provided for @ltStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get ltStatusConnected;

  /// No description provided for @ltRoleHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get ltRoleHost;

  /// No description provided for @ltRoleGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get ltRoleGuest;

  /// No description provided for @ltConnectButton.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get ltConnectButton;

  /// No description provided for @ltCreateRoomButton.
  ///
  /// In en, this message translates to:
  /// **'Create Room'**
  String get ltCreateRoomButton;

  /// No description provided for @ltLeaveRoomButton.
  ///
  /// In en, this message translates to:
  /// **'Leave Room'**
  String get ltLeaveRoomButton;

  /// No description provided for @ltSessionCodeHeading.
  ///
  /// In en, this message translates to:
  /// **'SESSION CODE'**
  String get ltSessionCodeHeading;

  /// No description provided for @ltCopyCodeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy session code'**
  String get ltCopyCodeTooltip;

  /// No description provided for @ltCodeCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Session code {code} copied!'**
  String ltCodeCopiedSnack(String code);

  /// No description provided for @ltPeersOnlineLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} listening'**
  String ltPeersOnlineLabel(int count);

  /// No description provided for @ltPingLabel.
  ///
  /// In en, this message translates to:
  /// **'Ping {ms} ms'**
  String ltPingLabel(int ms);

  /// No description provided for @ltIdentityCardTitle.
  ///
  /// In en, this message translates to:
  /// **'IDENTITY & SESSION'**
  String get ltIdentityCardTitle;

  /// No description provided for @ltUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get ltUsernameLabel;

  /// No description provided for @ltUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your display name'**
  String get ltUsernameHint;

  /// No description provided for @ltSessionCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Session Code'**
  String get ltSessionCodeLabel;

  /// No description provided for @ltSessionCodeHint.
  ///
  /// In en, this message translates to:
  /// **'6-character code (e.g. ND8K2X)'**
  String get ltSessionCodeHint;

  /// No description provided for @ltInvalidCodeSnack.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 6-character session code to join, or tap Create Room to host.'**
  String get ltInvalidCodeSnack;

  /// No description provided for @ltSuggestCurrentSongButton.
  ///
  /// In en, this message translates to:
  /// **'Suggest Current Song to Host'**
  String get ltSuggestCurrentSongButton;

  /// No description provided for @ltSongSuggestedSnack.
  ///
  /// In en, this message translates to:
  /// **'Sent song suggestion to host'**
  String get ltSongSuggestedSnack;

  /// No description provided for @ltSettingsCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get ltSettingsCardTitle;

  /// No description provided for @ltSettingsCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Server URL, approvals, volume sync & logs'**
  String get ltSettingsCardSubtitle;

  /// No description provided for @ltSettingsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Listen Together Settings'**
  String get ltSettingsPageTitle;

  /// No description provided for @ltBlockedUsersTitle.
  ///
  /// In en, this message translates to:
  /// **'Blocked users'**
  String get ltBlockedUsersTitle;

  /// No description provided for @ltNoBlockedUsers.
  ///
  /// In en, this message translates to:
  /// **'No blocked users'**
  String get ltNoBlockedUsers;

  /// No description provided for @ltUnblockButton.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get ltUnblockButton;

  /// No description provided for @ltBlockUserAction.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get ltBlockUserAction;

  /// No description provided for @ltUserBlockedSnack.
  ///
  /// In en, this message translates to:
  /// **'Blocked {username}'**
  String ltUserBlockedSnack(String username);

  /// No description provided for @ltUserUnblockedSnack.
  ///
  /// In en, this message translates to:
  /// **'Unblocked {username}'**
  String ltUserUnblockedSnack(String username);

  /// No description provided for @ltServerUrlTitle.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get ltServerUrlTitle;

  /// No description provided for @ltServerPresetCloud.
  ///
  /// In en, this message translates to:
  /// **'Default Cloud Relay (WebSocket)'**
  String get ltServerPresetCloud;

  /// No description provided for @ltServerPresetLocal.
  ///
  /// In en, this message translates to:
  /// **'Local Wi-Fi / Hotspot Direct'**
  String get ltServerPresetLocal;

  /// No description provided for @ltServerPresetCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom WebSocket URL'**
  String get ltServerPresetCustom;

  /// No description provided for @ltServerCustomHint.
  ///
  /// In en, this message translates to:
  /// **'wss://your-sync-server.example/ws'**
  String get ltServerCustomHint;

  /// No description provided for @ltAutoApproveJoinsTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-approve join requests'**
  String get ltAutoApproveJoinsTitle;

  /// No description provided for @ltAutoApproveJoinsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow guests to enter without manual host prompt'**
  String get ltAutoApproveJoinsSubtitle;

  /// No description provided for @ltAutoApproveSuggestionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-approve song suggestions'**
  String get ltAutoApproveSuggestionsTitle;

  /// No description provided for @ltAutoApproveSuggestionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow guests to add songs directly to host queue'**
  String get ltAutoApproveSuggestionsSubtitle;

  /// No description provided for @ltSyncHostVolumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync host volume'**
  String get ltSyncHostVolumeTitle;

  /// No description provided for @ltSyncHostVolumeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Match guest volume level to the host automatically'**
  String get ltSyncHostVolumeSubtitle;

  /// No description provided for @ltViewLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'View logs'**
  String get ltViewLogsTitle;

  /// No description provided for @ltViewLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connection history, ping status & sync messages'**
  String get ltViewLogsSubtitle;

  /// No description provided for @ltLogsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync Logs'**
  String get ltLogsPageTitle;

  /// No description provided for @ltCopyLogsButton.
  ///
  /// In en, this message translates to:
  /// **'Copy Logs'**
  String get ltCopyLogsButton;

  /// No description provided for @ltClearLogsButton.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get ltClearLogsButton;

  /// No description provided for @ltLogsCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Sync logs copied to clipboard'**
  String get ltLogsCopiedSnack;

  /// No description provided for @ltLogsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sync events recorded yet.'**
  String get ltLogsEmpty;

  /// No description provided for @ltJoinRequestDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Join Request'**
  String get ltJoinRequestDialogTitle;

  /// No description provided for @ltJoinRequestDialogBody.
  ///
  /// In en, this message translates to:
  /// **'{username} wants to join your Listen Together room.'**
  String ltJoinRequestDialogBody(String username);

  /// No description provided for @ltApproveButton.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get ltApproveButton;

  /// No description provided for @ltRejectButton.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get ltRejectButton;

  /// No description provided for @ltSongSuggestionDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Song Suggestion'**
  String get ltSongSuggestionDialogTitle;

  /// No description provided for @ltSongSuggestionDialogBody.
  ///
  /// In en, this message translates to:
  /// **'{username} suggested \"{title}\" by {artist}.'**
  String ltSongSuggestionDialogBody(
    String username,
    String title,
    String artist,
  );

  /// No description provided for @ltWaitingHostApproval.
  ///
  /// In en, this message translates to:
  /// **'Waiting for host approval...'**
  String get ltWaitingHostApproval;

  /// No description provided for @ltJoinRejectedSnack.
  ///
  /// In en, this message translates to:
  /// **'Join request was declined by host'**
  String get ltJoinRejectedSnack;

  /// No description provided for @ltConnectedParticipantsHeading.
  ///
  /// In en, this message translates to:
  /// **'PARTICIPANTS'**
  String get ltConnectedParticipantsHeading;

  /// No description provided for @ltLocalHostAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Direct LAN URL: {url}'**
  String ltLocalHostAddressHint(String url);

  /// No description provided for @uiStyleHeading.
  ///
  /// In en, this message translates to:
  /// **'UI STYLE'**
  String get uiStyleHeading;

  /// No description provided for @uiStyleLiquidGlass.
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass'**
  String get uiStyleLiquidGlass;

  /// No description provided for @uiStyleLiquidGlassDesc.
  ///
  /// In en, this message translates to:
  /// **'Modern translucent glass gradients with soft luminous borders'**
  String get uiStyleLiquidGlassDesc;

  /// No description provided for @uiStyleAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED Pure Black'**
  String get uiStyleAmoled;

  /// No description provided for @uiStyleAmoledDesc.
  ///
  /// In en, this message translates to:
  /// **'Pitch-black #000000 backdrop with thin outlines to save OLED battery'**
  String get uiStyleAmoledDesc;

  /// No description provided for @uiStyleMaterialTonal.
  ///
  /// In en, this message translates to:
  /// **'Material Tonal'**
  String get uiStyleMaterialTonal;

  /// No description provided for @uiStyleMaterialTonalDesc.
  ///
  /// In en, this message translates to:
  /// **'Soft solid Material 3 tonal cards adapting to active album artwork'**
  String get uiStyleMaterialTonalDesc;

  /// No description provided for @uiStyleMinimalist.
  ///
  /// In en, this message translates to:
  /// **'Clean Minimalist'**
  String get uiStyleMinimalist;

  /// No description provided for @uiStyleMinimalistDesc.
  ///
  /// In en, this message translates to:
  /// **'Flat, ultra-crisp contrast with the lightest possible GPU load'**
  String get uiStyleMinimalistDesc;

  /// No description provided for @dynamicIslandTitle.
  ///
  /// In en, this message translates to:
  /// **'Dynamic Island Player'**
  String get dynamicIslandTitle;

  /// No description provided for @dynamicIslandSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show an interactive pill capsule at the top of the screen while music is playing'**
  String get dynamicIslandSubtitle;

  /// No description provided for @animatedArtworkTitle.
  ///
  /// In en, this message translates to:
  /// **'Animated Artwork / Canvas'**
  String get animatedArtworkTitle;

  /// No description provided for @animatedArtworkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show subtle motion & ambient canvas loop on Now Playing cover (turn off to save battery)'**
  String get animatedArtworkSubtitle;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System Default (Follow Device Language)'**
  String get languageSystemDefault;

  /// No description provided for @languageSystemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically adapts to your phone language ({code})'**
  String languageSystemSubtitle(String code);

  /// No description provided for @languageSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search world languages...'**
  String get languageSearchHint;

  /// No description provided for @importPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Playlist'**
  String get importPlaylistTitle;

  /// No description provided for @importPlaylistBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Bring playlists from Spotify'**
  String get importPlaylistBannerTitle;

  /// No description provided for @importPlaylistBannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste a Spotify or Apple Music playlist/album link, and Neodym will build the same playlist in your Library.'**
  String get importPlaylistBannerSubtitle;

  /// No description provided for @importPlaylistUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Paste Spotify or Apple Music playlist/album URL...'**
  String get importPlaylistUrlHint;

  /// No description provided for @importPlaylistPasteButton.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get importPlaylistPasteButton;

  /// No description provided for @importPlaylistStartButton.
  ///
  /// In en, this message translates to:
  /// **'Import to Library'**
  String get importPlaylistStartButton;

  /// No description provided for @importPlaylistMatchingProgress.
  ///
  /// In en, this message translates to:
  /// **'Matching {done} of {total}: {title}'**
  String importPlaylistMatchingProgress(int done, int total, String title);

  /// No description provided for @importPlaylistSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{name}\" ({count} songs) to Library!'**
  String importPlaylistSuccessSnack(String name, int count);

  /// No description provided for @importPlaylistEmptySnack.
  ///
  /// In en, this message translates to:
  /// **'Could not read songs from that link. Make sure it is a public Spotify or Apple Music playlist/album URL.'**
  String get importPlaylistEmptySnack;

  /// No description provided for @spotifyTokenOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect Spotify Session / OAuth Token (Optional)'**
  String get spotifyTokenOptionalTitle;

  /// No description provided for @spotifyTokenHint.
  ///
  /// In en, this message translates to:
  /// **'Optional Bearer token for larger Spotify playlists or Canvas metadata'**
  String get spotifyTokenHint;

  /// No description provided for @playerAndAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Player & Audio'**
  String get playerAndAudioTitle;

  /// No description provided for @playerAndAudioSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Quality, crossfade, silence skip, queue, alarms & playback'**
  String get playerAndAudioSubtitle;

  /// No description provided for @paSectionQualityEffects.
  ///
  /// In en, this message translates to:
  /// **'AUDIO QUALITY & EFFECTS'**
  String get paSectionQualityEffects;

  /// No description provided for @paAudioQualityTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Quality'**
  String get paAudioQualityTitle;

  /// No description provided for @paQualityAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get paQualityAuto;

  /// No description provided for @paQualityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get paQualityLow;

  /// No description provided for @paQualityNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get paQualityNormal;

  /// No description provided for @paQualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get paQualityHigh;

  /// No description provided for @paQualityHighestOpus.
  ///
  /// In en, this message translates to:
  /// **'Highest (Opus)'**
  String get paQualityHighestOpus;

  /// No description provided for @paCrossfadeTitle.
  ///
  /// In en, this message translates to:
  /// **'Crossfade'**
  String get paCrossfadeTitle;

  /// No description provided for @paCrossfadeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Smoothly blend between consecutive tracks ({seconds}s)'**
  String paCrossfadeSubtitle(int seconds);

  /// No description provided for @paHistoryDurationTitle.
  ///
  /// In en, this message translates to:
  /// **'History Duration'**
  String get paHistoryDurationTitle;

  /// No description provided for @paHistoryDurationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Minimum listen threshold before logging play history ({seconds}s)'**
  String paHistoryDurationSubtitle(int seconds);

  /// No description provided for @paSkipSilenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip Silence'**
  String get paSkipSilenceTitle;

  /// No description provided for @paSkipSilenceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically trim quiet gaps in audio playback'**
  String get paSkipSilenceSubtitle;

  /// No description provided for @paInstantSkipSilenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Instant Skip Silence'**
  String get paInstantSkipSilenceTitle;

  /// No description provided for @paInstantSkipSilenceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Jump immediately past silent passages without fade delay'**
  String get paInstantSkipSilenceSubtitle;

  /// No description provided for @paNormalizationTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Normalization'**
  String get paNormalizationTitle;

  /// No description provided for @paNormalizationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Maintain consistent loudness across different albums'**
  String get paNormalizationSubtitle;

  /// No description provided for @paLoudnessLevelTitle.
  ///
  /// In en, this message translates to:
  /// **'Loudness Level'**
  String get paLoudnessLevelTitle;

  /// No description provided for @paLoudnessQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet (-18 dB)'**
  String get paLoudnessQuiet;

  /// No description provided for @paLoudnessBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced (-14 dB)'**
  String get paLoudnessBalanced;

  /// No description provided for @paLoudnessLoud.
  ///
  /// In en, this message translates to:
  /// **'Loud (-11 dB)'**
  String get paLoudnessLoud;

  /// No description provided for @paAudioOffloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Audio Offload'**
  String get paAudioOffloadTitle;

  /// No description provided for @paAudioOffloadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Offload decoding to low-power audio DSP hardware when supported'**
  String get paAudioOffloadSubtitle;

  /// No description provided for @paVarispeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Varispeed'**
  String get paVarispeedTitle;

  /// No description provided for @paVarispeedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow independent tempo and pitch speed adjustments'**
  String get paVarispeedSubtitle;

  /// No description provided for @paHardwareProcessingTitle.
  ///
  /// In en, this message translates to:
  /// **'Hardware Audio Processing'**
  String get paHardwareProcessingTitle;

  /// No description provided for @paHardwareProcessingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use native device audio pipeline effects when available'**
  String get paHardwareProcessingSubtitle;

  /// No description provided for @paProgressiveSeekTitle.
  ///
  /// In en, this message translates to:
  /// **'Progressive Seek'**
  String get paProgressiveSeekTitle;

  /// No description provided for @paProgressiveSeekSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Incrementally step forward/backward by +5 seconds per tap'**
  String get paProgressiveSeekSubtitle;

  /// No description provided for @paSectionSleepAlarm.
  ///
  /// In en, this message translates to:
  /// **'SLEEP TIMER & ALARM'**
  String get paSectionSleepAlarm;

  /// No description provided for @paAutoSleepTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto Sleep Timer'**
  String get paAutoSleepTimerTitle;

  /// No description provided for @paAutoSleepTimerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start a {minutes}m sleep timer automatically during late sessions'**
  String paAutoSleepTimerSubtitle(int minutes);

  /// No description provided for @paSleepRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get paSleepRepeatTitle;

  /// No description provided for @paSleepRepeatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Re-arm sleep timer automatically for the next session'**
  String get paSleepRepeatSubtitle;

  /// No description provided for @paStopAtEndTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop at End of Current Song'**
  String get paStopAtEndTitle;

  /// No description provided for @paStopAtEndSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Finish the active song before pausing when timer expires'**
  String get paStopAtEndSubtitle;

  /// No description provided for @paFadeOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Fade Out'**
  String get paFadeOutTitle;

  /// No description provided for @paFadeOutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Gradually lower volume before sleep timer pauses playback'**
  String get paFadeOutSubtitle;

  /// No description provided for @paMusicAlarmTitle.
  ///
  /// In en, this message translates to:
  /// **'Music Alarm'**
  String get paMusicAlarmTitle;

  /// No description provided for @paMusicAlarmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Schedule automatic playlist playback at chosen times'**
  String get paMusicAlarmSubtitle;

  /// No description provided for @paAddAlarmButton.
  ///
  /// In en, this message translates to:
  /// **'Add Alarm'**
  String get paAddAlarmButton;

  /// No description provided for @paNoAlarmsLabel.
  ///
  /// In en, this message translates to:
  /// **'No music alarms scheduled yet'**
  String get paNoAlarmsLabel;

  /// No description provided for @paBatteryReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable Battery Optimization'**
  String get paBatteryReminderTitle;

  /// No description provided for @paBatteryReminderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow Neodym to run unrestricted so scheduled music alarms fire reliably'**
  String get paBatteryReminderSubtitle;

  /// No description provided for @paSectionQueue.
  ///
  /// In en, this message translates to:
  /// **'QUEUE'**
  String get paSectionQueue;

  /// No description provided for @paPersistentQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Persistent Queue'**
  String get paPersistentQueueTitle;

  /// No description provided for @paAutoLoadMoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-load More Songs'**
  String get paAutoLoadMoreTitle;

  /// No description provided for @paAutoRadioQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto Radio Queue'**
  String get paAutoRadioQueueTitle;

  /// No description provided for @paAutoplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Autoplay'**
  String get paAutoplayTitle;

  /// No description provided for @paDisableAutoLoadRepeatAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable Auto-load in Repeat All'**
  String get paDisableAutoLoadRepeatAllTitle;

  /// No description provided for @paAutoDownloadLikedTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-download When Liked'**
  String get paAutoDownloadLikedTitle;

  /// No description provided for @paEnableSimilarContentTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Similar Content'**
  String get paEnableSimilarContentTitle;

  /// No description provided for @paPersistentShuffleTitle.
  ///
  /// In en, this message translates to:
  /// **'Persistent Shuffle'**
  String get paPersistentShuffleTitle;

  /// No description provided for @paRememberShuffleRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Remember Shuffle & Repeat State'**
  String get paRememberShuffleRepeatTitle;

  /// No description provided for @paShufflePlaylistFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle Playlist/Album First'**
  String get paShufflePlaylistFirstTitle;

  /// No description provided for @paPreventDuplicatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Prevent Duplicate Songs in Queue'**
  String get paPreventDuplicatesTitle;

  /// No description provided for @paAutoSkipErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-skip on Error'**
  String get paAutoSkipErrorTitle;

  /// No description provided for @paSectionOthers.
  ///
  /// In en, this message translates to:
  /// **'OTHERS'**
  String get paSectionOthers;

  /// No description provided for @paStopOnTaskRemovalTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop Music on Task Removal'**
  String get paStopOnTaskRemovalTitle;

  /// No description provided for @paPauseWhenMutedTitle.
  ///
  /// In en, this message translates to:
  /// **'Pause Music When Media Muted'**
  String get paPauseWhenMutedTitle;

  /// No description provided for @paResumeBluetoothTitle.
  ///
  /// In en, this message translates to:
  /// **'Resume on Bluetooth Connect'**
  String get paResumeBluetoothTitle;

  /// No description provided for @paKeepScreenOnTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep Screen On'**
  String get paKeepScreenOnTitle;

  /// No description provided for @paKeepScreenOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prevent the display from turning off while the music player is open'**
  String get paKeepScreenOnSubtitle;

  /// No description provided for @contentSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get contentSettingsTitle;

  /// No description provided for @contentSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Regional language & country, search filters & playlist rules'**
  String get contentSettingsSubtitle;

  /// No description provided for @contentSectionRegional.
  ///
  /// In en, this message translates to:
  /// **'REGIONAL & DISCOVERY'**
  String get contentSectionRegional;

  /// No description provided for @contentLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Default Content Language'**
  String get contentLanguageTitle;

  /// No description provided for @contentCountryTitle.
  ///
  /// In en, this message translates to:
  /// **'Default Content Country'**
  String get contentCountryTitle;

  /// No description provided for @contentSystemDetected.
  ///
  /// In en, this message translates to:
  /// **'System Default ({value})'**
  String contentSystemDetected(String value);

  /// No description provided for @contentSearchRegionHint.
  ///
  /// In en, this message translates to:
  /// **'Search language or country...'**
  String get contentSearchRegionHint;

  /// No description provided for @contentSectionFilters.
  ///
  /// In en, this message translates to:
  /// **'ONLINE SEARCH FILTERS'**
  String get contentSectionFilters;

  /// No description provided for @contentHideExplicitTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide Explicit Content'**
  String get contentHideExplicitTitle;

  /// No description provided for @contentHideMusicVideosTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide Music Videos'**
  String get contentHideMusicVideosTitle;

  /// No description provided for @contentHideShortsTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide YouTube Shorts'**
  String get contentHideShortsTitle;

  /// No description provided for @contentSectionPlaylistArtist.
  ///
  /// In en, this message translates to:
  /// **'PLAYLIST & ARTIST'**
  String get contentSectionPlaylistArtist;

  /// No description provided for @contentAddPositionTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist Position'**
  String get contentAddPositionTitle;

  /// No description provided for @contentPositionTop.
  ///
  /// In en, this message translates to:
  /// **'Top of playlist'**
  String get contentPositionTop;

  /// No description provided for @contentPositionBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom of playlist'**
  String get contentPositionBottom;

  /// No description provided for @contentShowArtistDescTitle.
  ///
  /// In en, this message translates to:
  /// **'Show Artist Description'**
  String get contentShowArtistDescTitle;

  /// No description provided for @backupAndRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get backupAndRestoreTitle;

  /// No description provided for @backupAndRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export or restore playlists, liked songs, history & settings'**
  String get backupAndRestoreSubtitle;

  /// No description provided for @backupSummaryHeading.
  ///
  /// In en, this message translates to:
  /// **'LOCAL DATA SNAPSHOT'**
  String get backupSummaryHeading;

  /// No description provided for @backupExportZipButton.
  ///
  /// In en, this message translates to:
  /// **'Export Backup (.zip)'**
  String get backupExportZipButton;

  /// No description provided for @backupExportJsonButton.
  ///
  /// In en, this message translates to:
  /// **'Export Backup (.json)'**
  String get backupExportJsonButton;

  /// No description provided for @backupRestoreButton.
  ///
  /// In en, this message translates to:
  /// **'Restore from Backup (.zip / .json)'**
  String get backupRestoreButton;

  /// No description provided for @backupExportSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'Backup saved to: {path}'**
  String backupExportSuccessSnack(String path);

  /// No description provided for @backupRestoreSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'Backup restored! ({playlists} playlists, {likes} liked songs)'**
  String backupRestoreSuccessSnack(int playlists, int likes);

  /// No description provided for @backupFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Backup/Restore action could not be completed'**
  String get backupFailedSnack;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @moodAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get moodAll;

  /// No description provided for @searchTabOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get searchTabOnline;

  /// No description provided for @searchTabDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get searchTabDevice;

  /// No description provided for @searchOnlineIdleTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore 5 Music Ecosystems'**
  String get searchOnlineIdleTitle;

  /// No description provided for @searchOnlineIdleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Search YT Music, Spotify, Apple Music, Deezer & SoundCloud — or paste a public link to stream 100% ad-free.'**
  String get searchOnlineIdleSubtitle;

  /// No description provided for @searchDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Filter songs stored on this device...'**
  String get searchDeviceHint;

  /// No description provided for @trendingNewReleases.
  ///
  /// In en, this message translates to:
  /// **'Trending & New Releases'**
  String get trendingNewReleases;

  /// No description provided for @offlineBannerText.
  ///
  /// In en, this message translates to:
  /// **'Offline Mode — Showing Device Music'**
  String get offlineBannerText;

  /// No description provided for @tabPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get tabPlaylists;

  /// No description provided for @tabOffline.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get tabOffline;

  /// No description provided for @deviceSongsHeading.
  ///
  /// In en, this message translates to:
  /// **'On This Device'**
  String get deviceSongsHeading;

  /// No description provided for @platformAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get platformAll;

  /// No description provided for @platformYtMusic.
  ///
  /// In en, this message translates to:
  /// **'YT Music'**
  String get platformYtMusic;

  /// No description provided for @platformSpotify.
  ///
  /// In en, this message translates to:
  /// **'Spotify'**
  String get platformSpotify;

  /// No description provided for @platformAppleMusic.
  ///
  /// In en, this message translates to:
  /// **'Apple Music'**
  String get platformAppleMusic;

  /// No description provided for @platformDeezer.
  ///
  /// In en, this message translates to:
  /// **'Deezer'**
  String get platformDeezer;

  /// No description provided for @platformSoundCloud.
  ///
  /// In en, this message translates to:
  /// **'SoundCloud'**
  String get platformSoundCloud;

  /// No description provided for @shareCardImageButton.
  ///
  /// In en, this message translates to:
  /// **'Share PNG Card'**
  String get shareCardImageButton;

  /// No description provided for @shareCardThemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Card Theme'**
  String get shareCardThemeLabel;

  /// No description provided for @shareCardWatermark.
  ///
  /// In en, this message translates to:
  /// **'Listening on Neodym'**
  String get shareCardWatermark;

  /// No description provided for @shareCardGeneratingLabel.
  ///
  /// In en, this message translates to:
  /// **'Rendering PNG...'**
  String get shareCardGeneratingLabel;

  /// No description provided for @radioStartedBasedOnSnack.
  ///
  /// In en, this message translates to:
  /// **'Radio started based on \"{title}\" ({count} songs)'**
  String radioStartedBasedOnSnack(String title, int count);

  /// No description provided for @overlayPermTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Dynamic Island on Home Screen'**
  String get overlayPermTitle;

  /// No description provided for @overlayPermBody.
  ///
  /// In en, this message translates to:
  /// **'Allow \"Display over other apps\" so Neodym\'s floating Dynamic Island capsule stays visible on your phone Home Screen while music plays.'**
  String get overlayPermBody;

  /// No description provided for @overlayPermAllowButton.
  ///
  /// In en, this message translates to:
  /// **'Allow Overlay'**
  String get overlayPermAllowButton;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'id',
    'ja',
    'ko',
    'pt',
    'ru',
    'th',
    'tr',
    'vi',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'id':
      return AppLocalizationsId();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'th':
      return AppLocalizationsTh();
    case 'tr':
      return AppLocalizationsTr();
    case 'vi':
      return AppLocalizationsVi();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
