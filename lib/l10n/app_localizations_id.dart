// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'Neodym';

  @override
  String get navHome => 'Beranda';

  @override
  String get navLibrary => 'Pustaka';

  @override
  String get navPlaylists => 'Playlist';

  @override
  String get navSettings => 'Pengaturan';

  @override
  String get backTooltip => 'Kembali';

  @override
  String get close => 'Tutup';

  @override
  String get cancel => 'Batal';

  @override
  String get create => 'Buat';

  @override
  String get remove => 'Hapus';

  @override
  String get open => 'Buka';

  @override
  String get copy => 'Salin';

  @override
  String libraryStatsSubtitle(int songCount, int hiResCount) {
    return '$songCount lagu • $hiResCount Hi-Res/Lossless';
  }

  @override
  String get liquidGlassEngineSubtitle => 'Mesin Hi-Res Liquid Glass';

  @override
  String get tooltipEqualizerDirect => 'Equalizer & Mode Direct';

  @override
  String get tooltipThemeAppearance => 'Tema & Tampilan';

  @override
  String get tooltipRescanAudio => 'Pindai Ulang Audio';

  @override
  String get smartListsHeading => 'DAFTAR PINTAR';

  @override
  String get likedSongs => 'Lagu Disukai';

  @override
  String get recentlyPlayed => 'Baru Diputar';

  @override
  String get recentlyAdded => 'Baru Ditambahkan';

  @override
  String get mostPlayed => 'Paling Sering Diputar';

  @override
  String get seeAll => 'Lihat Semua';

  @override
  String get shufflePlay => 'Putar Acak';

  @override
  String songCountLabel(int count) {
    return '$count lagu';
  }

  @override
  String trackCountLabel(int count) {
    return '$count trek';
  }

  @override
  String get hiResVaultTitle => 'Brankas Hi-Res & Lossless';

  @override
  String hiResVaultSubtitle(int count, String status) {
    return '$count trek lossless (FLAC/WAV/ALAC) • $status';
  }

  @override
  String get directBitPerfectOn => 'Direct Bit-Perfect AKTIF';

  @override
  String get tapToFilter => 'Ketuk untuk saring';

  @override
  String get emptyLibraryTitle => 'Pustaka Audio Masih Kosong';

  @override
  String get emptyLibrarySubtitle =>
      'Tambahkan file FLAC, WAV, ALAC, MP3, atau M4A di perangkat lalu pindai ulang.';

  @override
  String get searchHint => 'Cari lagu, artis, album, folder, atau codec...';

  @override
  String get filterHiResLossless => 'Hi-Res / Lossless';

  @override
  String get filterAll => 'Semua';

  @override
  String get tabSongs => 'Lagu';

  @override
  String get tabAlbums => 'Album';

  @override
  String get tabFolders => 'Folder';

  @override
  String get shuffleAll => 'Acak Semua';

  @override
  String get noSongsFoundTitle => 'Tidak Ada Lagu Ditemukan';

  @override
  String get noHiResFoundSubtitle =>
      'Tidak ada file Hi-Res / Lossless (FLAC, WAV, ALAC) yang cocok dengan filter saat ini.';

  @override
  String get noSongsFoundSubtitle =>
      'Pastikan perangkat memiliki file audio lokal lalu pindai ulang.';

  @override
  String get noAlbumsTitle => 'Belum Ada Album';

  @override
  String get noAlbumsSubtitle =>
      'Album dikelompokkan otomatis dari metadata audio lokal Anda.';

  @override
  String get noFoldersTitle => 'Belum Ada Folder Audio';

  @override
  String get noFoldersSubtitle =>
      'Folder penyimpanan lokal yang berisi file audio akan muncul di sini.';

  @override
  String folderHiResSuffix(int count) {
    return ' • $count Hi-Res/Lossless';
  }

  @override
  String get createNewPlaylist => 'Buat Playlist Baru';

  @override
  String get createPlaylistSubtitle =>
      'Tanpa batas • Dukung drag-and-drop urutan lagu';

  @override
  String get smartListLabel => 'Smart List';

  @override
  String get devicePlaylistLabel => 'Perangkat';

  @override
  String get dragAndDropLabel => 'Drag & Drop';

  @override
  String get deletePlaylistTooltip => 'Hapus Playlist';

  @override
  String get categoryAlbum => 'ALBUM';

  @override
  String get categoryFolder => 'FOLDER';

  @override
  String get categorySmartList => 'DAFTAR PINTAR';

  @override
  String get categoryPlaylist => 'PLAYLIST';

  @override
  String get smartCollectionAuto => 'Koleksi Pintar • Otomatis';

  @override
  String get devicePlaylistFull => 'Playlist Perangkat';

  @override
  String get dragDropReorderHint => 'Drag & drop ikon ≡ untuk ubah urutan';

  @override
  String get playAll => 'Putar Semua';

  @override
  String get shuffle => 'Acak';

  @override
  String get emptyCollectionHint =>
      'Belum ada lagu di koleksi ini.\nTambahkan lagu melalui menu titik tiga pada daftar lagu.';

  @override
  String get removeFromPlaylistTooltip => 'Hapus dari Playlist';

  @override
  String get collectionDefaultTitle => 'Koleksi';

  @override
  String get permissionTitle => 'Akses Perpustakaan Audio';

  @override
  String get permissionDescription =>
      'Neodym memerlukan izin akses audio/penyimpanan untuk memindai file Hi-Res & lokal (FLAC, WAV, ALAC, MP3, M4A) berdasarkan Lagu, Album, Folder, dan Daftar Pintar.';

  @override
  String get openAppSettings => 'Buka Pengaturan Aplikasi';

  @override
  String get allowAudioAccess => 'Izinkan Akses Audio';

  @override
  String get recheckPermission => 'Periksa Izin Kembali';

  @override
  String get scanningLibrary => 'Memindai audio lokal & metadata Hi-Res...';

  @override
  String get audioAndStudioHeading => 'AUDIO & STUDIO';

  @override
  String get hiResDirectOutputMode => 'Hi-Res Direct Output Mode';

  @override
  String get hiResDirectActiveShort =>
      'Aktif — EQ & DSP di-bypass (Bit-Perfect)';

  @override
  String get hiResDirectInactiveShort => 'Nonaktif — EQ & efek suara aktif';

  @override
  String get equalizerAndEffectsTitle => 'Equalizer & Efek Suara';

  @override
  String get equalizerLockedSubtitle => 'Terkunci (Hi-Res Direct Output aktif)';

  @override
  String equalizerActiveSubtitle(String preset) {
    return 'Preset $preset • Bass, Reverb, Virtualizer';
  }

  @override
  String get themeAndAppearanceTitle => 'Tema & Tampilan';

  @override
  String get displayAndPerformanceHeading => 'TAMPILAN & PERFORMA';

  @override
  String get highRefreshRateTitle => 'High Refresh Rate (120fps)';

  @override
  String get ultraSmoothAnimations => 'Animasi ultra-halus';

  @override
  String get powerSavingMode => 'Mode hemat daya';

  @override
  String get languageHeading => 'BAHASA / LANGUAGE';

  @override
  String get languageSettingTitle => 'Language / Bahasa';

  @override
  String get languageEnglishOption => 'English (Default)';

  @override
  String get languageIndonesianOption => 'Bahasa Indonesia';

  @override
  String languageUpdatedMessage(String language) {
    return 'Bahasa diubah ke $language';
  }

  @override
  String get appInfoHeading => 'INFORMASI APLIKASI';

  @override
  String get aboutNeodymTitle => 'Tentang Neodym';

  @override
  String aboutCreatedByShort(String version, String creator) {
    return 'v$version • Dibuat oleh $creator';
  }

  @override
  String get liquidGlassPreview => 'Pratinjau Langsung Liquid Glass';

  @override
  String get colorModeHeading => 'MODE WARNA';

  @override
  String get adaptiveAlbumGlowTitle => 'Warna Dinamis Thumbnail';

  @override
  String get adaptiveAlbumGlowSubtitle =>
      'Sesuaikan warna aksen & pendar antarmuka otomatis mengikuti warna thumbnail lagu';

  @override
  String get glassControlsHeading => 'KONTROL KACA (LIQUID GLASS)';

  @override
  String get glassBlurIntensity => 'Intensitas Blur Kaca';

  @override
  String get panelTransparency => 'Tingkat Transparansi Panel';

  @override
  String get visualizerStyleHeading => 'GAYA VISUALIZER NOW PLAYING';

  @override
  String get visualizerWaveDesc => 'Gelombang neon cair bercahaya';

  @override
  String get visualizerBarsDesc => 'Batang spektrum frekuensi futuristik';

  @override
  String get visualizerPulseDesc => 'Denyut cincin energi konsentris';

  @override
  String get equalizerScreenTitle => 'Equalizer & Hi-Res DSP';

  @override
  String get hiResDirectActiveDesc =>
      'Bit-perfect aktif — Equalizer & DSP otomatis di-bypass';

  @override
  String get hiResDirectInactiveDesc =>
      'Bypass seluruh EQ & DSP demi kemurnian sinyal 24-bit/192kHz';

  @override
  String outputRouteLabel(String route) {
    return 'Rute Output: $route';
  }

  @override
  String get disableDirectToAdjustEq =>
      'Nonaktifkan Hi-Res Direct Output untuk mengatur EQ & Efek';

  @override
  String get equalizerPresetsHeading => 'PRESET EQUALIZER';

  @override
  String get fiveBandGraphicEq => '5-Band Graphic EQ';

  @override
  String get soundAndSpatialEffects => 'Efek Suara & Ruang';

  @override
  String get bassBoost => 'Bass Boost';

  @override
  String get reverb => 'Reverb';

  @override
  String get virtualizer => 'Virtualizer';

  @override
  String get aboutTagline =>
      'Pemutar musik lintas platform (Android & iOS) bergaya Liquid Glass dengan dukungan Hi-Res Audio lossless, Direct Output Mode, Equalizer 5-Band, dan Smart Lists otomatis.';

  @override
  String get hiResAudioEngineTitle => 'Mesin Hi-Res Audio';

  @override
  String get specPlaybackPipeline => 'Pipeline Pemutaran';

  @override
  String get specAudioResolution => 'Resolusi Audio';

  @override
  String get specAudioResolutionValue =>
      'Hingga 24-bit / 96kHz – 192kHz Lossless';

  @override
  String get specSupportedCodecs => 'Codec Didukung';

  @override
  String get specOutputDevices => 'Perangkat Output';

  @override
  String get specOutputDevicesValue =>
      'USB DAC Eksternal, Hi-Res Bluetooth & Direct Bypass';

  @override
  String get developerCreditsHeading => 'KREDIT PENGEMBANG';

  @override
  String get createdBy => 'Dibuat oleh';

  @override
  String discordCopiedMessage(String username) {
    return 'Username Discord \"$username\" berhasil disalin!';
  }

  @override
  String cannotOpenLinkMessage(String url) {
    return 'Tidak dapat membuka tautan: $url';
  }

  @override
  String failedOpenLinkMessage(String url) {
    return 'Gagal membuka tautan: $url';
  }

  @override
  String get nowPlayingHeading => 'SEDANG DIPUTAR';

  @override
  String get noTrackPlaying => 'Tidak ada lagu yang sedang diputar';

  @override
  String get queueTooltip => 'Antrean Lagu';

  @override
  String get bitPerfectDirectChip => 'BIT-PERFECT DIRECT';

  @override
  String get dspActiveChip => 'DSP AKTIF';

  @override
  String get addToLikedTooltip => 'Simpan ke Lagu Disukai';

  @override
  String get removeFromLikedTooltip => 'Hapus dari Lagu Disukai';

  @override
  String get playNext => 'Putar Berikutnya';

  @override
  String playNextSnack(String title) {
    return '\"$title\" akan diputar berikutnya';
  }

  @override
  String get addToPlaylist => 'Tambah ke Playlist';

  @override
  String addedToPlaylistSnack(String playlist) {
    return 'Ditambahkan ke \"$playlist\"';
  }

  @override
  String alreadyInPlaylistSnack(String playlist) {
    return 'Lagu sudah ada di \"$playlist\"';
  }

  @override
  String get newPlaylistDialogTitle => 'Playlist Baru';

  @override
  String get newPlaylistHint => 'Contoh: Late Night Hi-Res';

  @override
  String playlistCreatedSnack(String name) {
    return 'Playlist \"$name\" dibuat';
  }

  @override
  String get upNextHeading => 'BERIKUTNYA';

  @override
  String get eqShort => 'EQ';

  @override
  String get directShort => 'Direct';

  @override
  String get playlistShort => 'Playlist';

  @override
  String queueShort(int count) {
    return 'Antrean ($count)';
  }

  @override
  String get previousTooltip => 'Sebelumnya';

  @override
  String get nextTooltip => 'Berikutnya';

  @override
  String get playTooltip => 'Putar';

  @override
  String get pauseTooltip => 'Jeda';

  @override
  String get shuffleTooltip => 'Acak';

  @override
  String repeatTooltip(String mode) {
    return 'Ulangi ($mode)';
  }

  @override
  String get supportDeveloperHeading => 'DUKUNG DEVELOPER';

  @override
  String get supportDeveloperTitle => 'Dukung Developer';

  @override
  String get supportDeveloperDescription =>
      'Suka dengan Neodym? Dukung Nanda_18 agar terus menghadirkan update audio Hi-Res dan fitur baru!';

  @override
  String get supportViaSaweria => 'Dukung via Saweria';

  @override
  String get copySaweriaLinkTooltip => 'Salin tautan Saweria';

  @override
  String get saweriaLinkCopied => 'Tautan Saweria berhasil disalin!';

  @override
  String get settingsCatAppearancePerf => 'TAMPILAN & PERFORMA';

  @override
  String get settingsCatAudioHiRes => 'AUDIO & HI-RES';

  @override
  String get settingsCatStorageCache => 'PENYIMPANAN & CACHE';

  @override
  String get settingsCatAboutNeodym => 'TENTANG NEODYM';

  @override
  String get glassBlurEffectTitle => 'Efek Blur Kaca';

  @override
  String get glassBlurEffectSubtitle =>
      'Matikan jika animasi terasa berat di perangkat';

  @override
  String get searchFilterAll => 'Semua';

  @override
  String get searchFilterOnline => 'Online';

  @override
  String get searchFilterLocal => 'Lokal';

  @override
  String get searchOnlineHint =>
      'Cari lagu, artis, atau tempel tautan Spotify...';

  @override
  String get searchOnlineAction => 'Cari';

  @override
  String get spotifyImportAction => 'Impor Spotify';

  @override
  String get searchingOnlineLabel => 'Mencari di YouTube Music & Spotify...';

  @override
  String get resolvingStreamLabel => 'Memuat stream audio...';

  @override
  String get streamFailedSnack =>
      'Gagal memuat stream online. Periksa koneksi internet Anda.';

  @override
  String get streamPreviewFallbackSnack =>
      'Memutar pratinjau audio 30 detik (stream penuh sedang sibuk).';

  @override
  String spotifyImportedSnack(int count) {
    return 'Berhasil mencocokkan $count lagu dari Spotify';
  }

  @override
  String get spotifyNotFoundSnack =>
      'Tidak dapat membaca tautan publik Spotify';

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
  String get continueListening => 'Lanjutkan Mendengarkan';

  @override
  String get quickPicks => 'Pilihan Cepat';

  @override
  String get loadingMoodPicks => 'Memuat rekomendasi...';

  @override
  String get offlineDownloadsTitle => 'Unduhan Offline';

  @override
  String get downloadForOffline => 'Unduh Offline';

  @override
  String get downloadedOffline => 'Tersimpan Offline';

  @override
  String get removeOfflineDownload => 'Hapus File Offline';

  @override
  String downloadSuccessSnack(String title) {
    return '\"$title\" disimpan untuk putar offline';
  }

  @override
  String get downloadFailedSnack => 'Unduhan gagal. Silakan coba lagi.';

  @override
  String get storageAndCacheTitle => 'Penyimpanan & Cache';

  @override
  String storageCacheSummary(String cacheSize, int offlineCount) {
    return '$cacheSize cache • $offlineCount offline';
  }

  @override
  String get enableAudioCacheTitle => 'Aktifkan Cache Lagu';

  @override
  String get enableAudioCacheSubtitle =>
      'Simpan sementara lagu streaming agar cepat diputar ulang';

  @override
  String get maxAudioCacheLabel => 'Batas Maksimal Cache Lagu';

  @override
  String get maxImageCacheLabel => 'Batas Maksimal Cache Gambar';

  @override
  String get currentUsageHeading => 'PEMAKAIAN SAAT INI';

  @override
  String get audioCacheUsageLabel => 'Cache Lagu';

  @override
  String get imageCacheUsageLabel => 'Cache Gambar';

  @override
  String get offlineDownloadsUsageLabel => 'Unduhan Offline';

  @override
  String get clearCacheButton => 'Bersihkan Cache';

  @override
  String get cacheClearedSnack => 'Cache lagu & gambar berhasil dibersihkan';

  @override
  String get noOfflineDownloadsHint =>
      'Belum ada lagu offline.\nKetuk Unduh pada lagu online mana saja untuk menyimpannya di sini.';

  @override
  String appVersionLabel(String version) {
    return 'Versi $version';
  }

  @override
  String get badgeHiResLossless => 'HI-RES LOSSLESS';

  @override
  String get badgeHqStream => 'HQ STREAM';

  @override
  String get shortcutLyrics => 'Lirik';

  @override
  String get shortcutQueue => 'Antrean';

  @override
  String get shortcutShare => 'Bagikan';

  @override
  String get shortcutSleepTimer => 'Waktu Tidur';

  @override
  String get sleepTimerTitle => 'Waktu Tidur';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes menit';
  }

  @override
  String sleepTimerActiveLabel(String time) {
    return 'Berhenti dalam $time';
  }

  @override
  String get sleepTimerCancel => 'Matikan Timer';

  @override
  String sleepTimerSetSnack(int minutes) {
    return 'Waktu tidur diatur $minutes menit';
  }

  @override
  String get sleepTimerCancelledSnack => 'Waktu tidur dimatikan';

  @override
  String get lyricsNotFound =>
      'Lirik tertanam tidak ditemukan untuk lagu ini.\nFile lokal MP3/FLAC yang memiliki lirik ID3/USLT akan otomatis muncul di sini.';

  @override
  String get shareTrackCopiedSnack => 'Info lagu disalin untuk dibagikan!';

  @override
  String get songOptionsTooltip => 'Opsi Lagu';

  @override
  String get actionStartRadio => 'Mulai Radio';

  @override
  String get actionCopyLink => 'Salin Link';

  @override
  String get actionShareSongCard => 'Bagikan Kartu Lagu';

  @override
  String get actionViewArtist => 'Lihat Artis';

  @override
  String get actionAddToLibrary => 'Tambah ke Pustaka';

  @override
  String get actionSavedInLibrary => 'Sudah di Pustaka';

  @override
  String get actionPinToSpeedDial => 'Sematkan ke Beranda';

  @override
  String get actionUnpinSpeedDial => 'Lepas dari Beranda';

  @override
  String get actionDownload => 'Unduh';

  @override
  String get actionLocalFileReady => 'Tersimpan Lokal di Perangkat';

  @override
  String get actionDetails => 'Rincian';

  @override
  String get actionEqualizer => 'Ekualiser';

  @override
  String get actionSystemEqualizer => 'Ekualiser Sistem';

  @override
  String get actionAdvanced => 'Lanjutan';

  @override
  String radioStartedSnack(int count) {
    return 'Radio dimulai dengan $count lagu';
  }

  @override
  String get radioUnavailableSnack =>
      'Tidak dapat memuat antrean radio saat ini';

  @override
  String get linkCopiedSnack => 'Link lagu berhasil disalin!';

  @override
  String pinnedSpeedDialSnack(String title) {
    return '\"$title\" disematkan ke Beranda';
  }

  @override
  String unpinnedSpeedDialSnack(String title) {
    return '\"$title\" dilepas dari Beranda';
  }

  @override
  String get systemEqUnavailableSnack =>
      'Ekualiser sistem tidak tersedia di perangkat ini';

  @override
  String get speedDialHeading => 'SEMATAN BERANDA';

  @override
  String get trackDetailsTitle => 'Rincian Lagu';

  @override
  String get detailCodec => 'Codec';

  @override
  String get detailBitDepth => 'Kedalaman Bit';

  @override
  String get detailSampleRate => 'Sample Rate';

  @override
  String get detailBitrate => 'Bitrate';

  @override
  String get detailDuration => 'Durasi';

  @override
  String get detailSource => 'Sumber / Lokasi File';

  @override
  String get advancedAudioTitle => 'Audio Lanjutan';

  @override
  String get tempoLabel => 'Tempo (Kecepatan)';

  @override
  String get pitchLabel => 'Nada (Pitch)';

  @override
  String get resetDefaults => 'Reset';

  @override
  String get shareCardSubtitle => 'Mendengarkan di Neodym Hi-Res Audio';

  @override
  String get copyCardText => 'Salin Kartu Lagu';

  @override
  String get lyricsSyncedBadge => 'SINKRON';

  @override
  String get lyricsStaticBadge => 'TEKS';

  @override
  String get lyricsSourceLocalLrc => 'File .LRC Lokal';

  @override
  String get lyricsSourceCached => 'Cache Offline';

  @override
  String get lyricsSourceLrclib => 'LRCLIB';

  @override
  String get lyricsSourceEmbedded => 'Tag Tertanam';

  @override
  String get lyricsLoading => 'Mencari lirik sinkron...';

  @override
  String get lyricsEmptyTitle => 'Lirik Tidak Ditemukan';

  @override
  String get lyricsEmptySubtitle =>
      'Letakkan file .lrc di folder lagu Anda atau hubungkan ke internet untuk mengambil lirik sinkron otomatis dari LRCLIB.';

  @override
  String get lyricsRetryButton => 'Cari Ulang';

  @override
  String get lyricsTapToSeekHint => 'Ketuk baris untuk melompat';

  @override
  String get lyricsResyncButton => 'Sinkronkan';

  @override
  String get shareLyricsButton => 'Bagikan Lirik';

  @override
  String get shareLyricsCancel => 'Batal';

  @override
  String shareLyricsPrompt(int count) {
    return 'Pilih 1–4 baris lirik ($count/4)';
  }

  @override
  String get shareLyricsMaxReachedSnack =>
      'Maksimal 4 baris lirik dapat dipilih';

  @override
  String shareLyricsContinueButton(int count) {
    return 'Bagikan Kartu ($count)';
  }

  @override
  String get settingsCatSocial => 'SOSIAL & SINKRONISASI';

  @override
  String get listenTogetherTitle => 'Dengar Bersama';

  @override
  String get listenTogetherMenuSubtitle =>
      'Dengarkan musik bersama teman secara real time';

  @override
  String get listenTogetherSubtitle =>
      'Dengarkan musik bersama teman Anda secara real time. Buat ruangan untuk menjadi host, atau bergabung ke ruangan yang ada dengan kode';

  @override
  String get ltStatusDisconnected => 'Terputus';

  @override
  String get ltStatusConnecting => 'Menghubungkan...';

  @override
  String get ltStatusConnected => 'Terhubung';

  @override
  String get ltRoleHost => 'Host';

  @override
  String get ltRoleGuest => 'Tamu';

  @override
  String get ltConnectButton => 'Hubungkan';

  @override
  String get ltCreateRoomButton => 'Buat Ruangan';

  @override
  String get ltLeaveRoomButton => 'Keluar Ruangan';

  @override
  String get ltSessionCodeHeading => 'KODE SESI';

  @override
  String get ltCopyCodeTooltip => 'Salin kode sesi';

  @override
  String ltCodeCopiedSnack(String code) {
    return 'Kode sesi $code berhasil disalin!';
  }

  @override
  String ltPeersOnlineLabel(int count) {
    return '$count mendengarkan';
  }

  @override
  String ltPingLabel(int ms) {
    return 'Ping $ms mdtk';
  }

  @override
  String get ltIdentityCardTitle => 'IDENTITAS & SESI';

  @override
  String get ltUsernameLabel => 'Nama pengguna';

  @override
  String get ltUsernameHint => 'Masukkan nama tampilan Anda';

  @override
  String get ltSessionCodeLabel => 'Kode sesi';

  @override
  String get ltSessionCodeHint => 'Kode 6 karakter (mis. ND8K2X)';

  @override
  String get ltInvalidCodeSnack =>
      'Masukkan kode sesi 6 karakter yang valid, atau ketuk Buat Ruangan untuk menjadi host.';

  @override
  String get ltSuggestCurrentSongButton => 'Sarankan Lagu Saat Ini ke Host';

  @override
  String get ltSongSuggestedSnack => 'Saran lagu dikirim ke host';

  @override
  String get ltSettingsCardTitle => 'Pengaturan';

  @override
  String get ltSettingsCardSubtitle =>
      'URL server, persetujuan, sinkronisasi volume & log';

  @override
  String get ltSettingsPageTitle => 'Pengaturan Dengar Bersama';

  @override
  String get ltBlockedUsersTitle => 'Pengguna yang diblokir';

  @override
  String get ltNoBlockedUsers => 'Tidak ada pengguna yang diblokir';

  @override
  String get ltUnblockButton => 'Buka blokir';

  @override
  String get ltBlockUserAction => 'Blokir';

  @override
  String ltUserBlockedSnack(String username) {
    return '$username diblokir';
  }

  @override
  String ltUserUnblockedSnack(String username) {
    return 'Blokir $username dibuka';
  }

  @override
  String get ltServerUrlTitle => 'URL Server';

  @override
  String get ltServerPresetCloud => 'Relay Cloud Default (WebSocket)';

  @override
  String get ltServerPresetLocal => 'Wi-Fi Lokal / Hotspot Langsung';

  @override
  String get ltServerPresetCustom => 'URL WebSocket Kustom';

  @override
  String get ltServerCustomHint => 'wss://server-sinkronisasi-anda.contoh/ws';

  @override
  String get ltAutoApproveJoinsTitle => 'Setujui otomatis permintaan bergabung';

  @override
  String get ltAutoApproveJoinsSubtitle =>
      'Izinkan tamu masuk tanpa konfirmasi manual host';

  @override
  String get ltAutoApproveSuggestionsTitle => 'Setujui otomatis saran lagu';

  @override
  String get ltAutoApproveSuggestionsSubtitle =>
      'Izinkan tamu menambahkan lagu langsung ke antrean host';

  @override
  String get ltSyncHostVolumeTitle => 'Sinkronkan volume host';

  @override
  String get ltSyncHostVolumeSubtitle =>
      'Sesuaikan volume tamu mengikuti level volume host';

  @override
  String get ltViewLogsTitle => 'Lihat log';

  @override
  String get ltViewLogsSubtitle =>
      'Riwayat koneksi, status ping & pesan sinkronisasi';

  @override
  String get ltLogsPageTitle => 'Log Sinkronisasi';

  @override
  String get ltCopyLogsButton => 'Salin Log';

  @override
  String get ltClearLogsButton => 'Bersihkan';

  @override
  String get ltLogsCopiedSnack => 'Log sinkronisasi disalin ke papan klip';

  @override
  String get ltLogsEmpty => 'Belum ada riwayat sinkronisasi tercatat.';

  @override
  String get ltJoinRequestDialogTitle => 'Permintaan Bergabung';

  @override
  String ltJoinRequestDialogBody(String username) {
    return '$username ingin bergabung ke ruangan Dengar Bersama Anda.';
  }

  @override
  String get ltApproveButton => 'Setujui';

  @override
  String get ltRejectButton => 'Tolak';

  @override
  String get ltSongSuggestionDialogTitle => 'Saran Lagu';

  @override
  String ltSongSuggestionDialogBody(
    String username,
    String title,
    String artist,
  ) {
    return '$username menyarankan \"$title\" oleh $artist.';
  }

  @override
  String get ltWaitingHostApproval => 'Menunggu persetujuan host...';

  @override
  String get ltJoinRejectedSnack => 'Permintaan bergabung ditolak oleh host';

  @override
  String get ltConnectedParticipantsHeading => 'PESERTA';

  @override
  String ltLocalHostAddressHint(String url) {
    return 'URL LAN Langsung: $url';
  }

  @override
  String get uiStyleHeading => 'GAYA ANTARMUKA';

  @override
  String get uiStyleLiquidGlass => 'Liquid Glass';

  @override
  String get uiStyleLiquidGlassDesc =>
      'Tampilan kaca modern dengan gradasi transparan & border kilau halus';

  @override
  String get uiStyleAmoled => 'AMOLED Pure Black';

  @override
  String get uiStyleAmoledDesc =>
      'Latar hitam pekat #000000 dengan outline tipis untuk hemat baterai OLED';

  @override
  String get uiStyleMaterialTonal => 'Material Tonal';

  @override
  String get uiStyleMaterialTonalDesc =>
      'Kartu solid Material 3 lembut yang menyesuaikan warna sampul album aktif';

  @override
  String get uiStyleMinimalist => 'Clean Minimalist';

  @override
  String get uiStyleMinimalistDesc =>
      'Tampilan datar bersih dengan kontras tajam dan beban GPU paling ringan';

  @override
  String get dynamicIslandTitle => 'Dynamic Island Player';

  @override
  String get dynamicIslandSubtitle =>
      'Tampilkan kapsul interaktif di bagian atas layar saat musik diputar.';

  @override
  String get animatedArtworkTitle => 'Sampul Animasi / Canvas';

  @override
  String get animatedArtworkSubtitle =>
      'Tampilkan animasi lembut pada sampul Now Playing (matikan untuk hemat baterai)';

  @override
  String get languageSystemDefault => 'Ikuti Bahasa Perangkat (System Default)';

  @override
  String languageSystemSubtitle(String code) {
    return 'Menyesuaikan bahasa sistem HP secara otomatis ($code)';
  }

  @override
  String get languageSearchHint => 'Cari bahasa dunia...';

  @override
  String get importPlaylistTitle => 'Impor Playlist';

  @override
  String get importPlaylistBannerTitle => 'Bawa playlist dari Spotify';

  @override
  String get importPlaylistBannerSubtitle =>
      'Tempel tautan playlist/album Spotify atau Apple Music, dan Neodym akan menyusun playlist yang sama di Pustaka Anda.';

  @override
  String get importPlaylistUrlHint =>
      'Tempel URL playlist/album Spotify atau Apple Music...';

  @override
  String get importPlaylistPasteButton => 'Tempel';

  @override
  String get importPlaylistStartButton => 'Impor ke Pustaka';

  @override
  String importPlaylistMatchingProgress(int done, int total, String title) {
    return 'Mencocokkan $done dari $total: $title';
  }

  @override
  String importPlaylistSuccessSnack(String name, int count) {
    return 'Berhasil mengimpor \"$name\" ($count lagu) ke Pustaka!';
  }

  @override
  String get importPlaylistEmptySnack =>
      'Tidak dapat membaca lagu dari tautan tersebut. Pastikan URL playlist/album Spotify atau Apple Music bersifat publik.';

  @override
  String get spotifyTokenOptionalTitle =>
      'Hubungkan Sesi / Token OAuth Spotify (Opsional)';

  @override
  String get spotifyTokenHint =>
      'Token Bearer opsional untuk playlist Spotify besar atau metadata Canvas';

  @override
  String get playerAndAudioTitle => 'Pemutar dan Audio';

  @override
  String get playerAndAudioSubtitle =>
      'Kualitas, transisi silang, lewati keheningan, antrean & alarm';

  @override
  String get paSectionQualityEffects => 'KUALITAS & EFEK SUARA';

  @override
  String get paAudioQualityTitle => 'Kualitas Audio';

  @override
  String get paQualityAuto => 'Otomatis';

  @override
  String get paQualityLow => 'Rendah';

  @override
  String get paQualityNormal => 'Normal';

  @override
  String get paQualityHigh => 'Tinggi';

  @override
  String get paQualityHighestOpus => 'Tertinggi (Opus)';

  @override
  String get paCrossfadeTitle => 'Transisi Silang';

  @override
  String paCrossfadeSubtitle(int seconds) {
    return 'Padukan pergantian antar lagu secara halus ($seconds dtk)';
  }

  @override
  String get paHistoryDurationTitle => 'Durasi Riwayat';

  @override
  String paHistoryDurationSubtitle(int seconds) {
    return 'Batas minimal pemutaran sebelum dicatat ke riwayat ($seconds dtk)';
  }

  @override
  String get paSkipSilenceTitle => 'Lewati Keheningan';

  @override
  String get paSkipSilenceSubtitle =>
      'Potong jeda hening otomatis saat pemutaran audio';

  @override
  String get paInstantSkipSilenceTitle => 'Lewati Keheningan Seketika';

  @override
  String get paInstantSkipSilenceSubtitle =>
      'Langsung lompati bagian hening tanpa penundaan';

  @override
  String get paNormalizationTitle => 'Normalisasi Audio';

  @override
  String get paNormalizationSubtitle =>
      'Jaga tingkat volume tetap seimbang antar album';

  @override
  String get paLoudnessLevelTitle => 'Tingkat Kekerasan Suara';

  @override
  String get paLoudnessQuiet => 'Tenang (-18 dB)';

  @override
  String get paLoudnessBalanced => 'Seimbang (-14 dB)';

  @override
  String get paLoudnessLoud => 'Keras (-11 dB)';

  @override
  String get paAudioOffloadTitle => 'Aktifkan Audio Offload';

  @override
  String get paAudioOffloadSubtitle =>
      'Gunakan perangkat keras DSP hemat daya bila didukung';

  @override
  String get paVarispeedTitle => 'Aktifkan Varispeed';

  @override
  String get paVarispeedSubtitle =>
      'Izinkan pengaturan tempo dan nada secara bebas';

  @override
  String get paHardwareProcessingTitle => 'Pemrosesan Audio Perangkat Keras';

  @override
  String get paHardwareProcessingSubtitle =>
      'Gunakan pipeline efek audio bawaan perangkat';

  @override
  String get paProgressiveSeekTitle => 'Lompatan Progresif';

  @override
  String get paProgressiveSeekSubtitle =>
      'Lompatan maju/mundur bertahap +5 detik per ketukan';

  @override
  String get paSectionSleepAlarm => 'WAKTU TIDUR & ALARM';

  @override
  String get paAutoSleepTimerTitle => 'Pengatur Waktu Tidur Otomatis';

  @override
  String paAutoSleepTimerSubtitle(int minutes) {
    return 'Aktifkan waktu tidur $minutes menit otomatis untuk sesi malam';
  }

  @override
  String get paSleepRepeatTitle => 'Ulangi';

  @override
  String get paSleepRepeatSubtitle =>
      'Aktifkan kembali pengatur waktu tidur pada sesi berikutnya';

  @override
  String get paStopAtEndTitle => 'Berhenti di Akhir Lagu Saat Ini';

  @override
  String get paStopAtEndSubtitle =>
      'Selesaikan lagu yang sedang diputar sebelum jeda';

  @override
  String get paFadeOutTitle => 'Memudar';

  @override
  String get paFadeOutSubtitle =>
      'Turunkan volume perlahan sebelum pemutaran dijeda';

  @override
  String get paMusicAlarmTitle => 'Alarm Musik';

  @override
  String get paMusicAlarmSubtitle =>
      'Jadwalkan pemutaran playlist otomatis pada jam tertentu';

  @override
  String get paAddAlarmButton => 'Tambah Alarm';

  @override
  String get paNoAlarmsLabel => 'Belum ada jadwal alarm musik';

  @override
  String get paBatteryReminderTitle => 'Nonaktifkan Hemat Daya';

  @override
  String get paBatteryReminderSubtitle =>
      'Izinkan Neodym berjalan tanpa batasan baterai agar alarm berbunyi tepat waktu';

  @override
  String get paSectionQueue => 'ANTREAN';

  @override
  String get paPersistentQueueTitle => 'Antrean Persisten';

  @override
  String get paAutoLoadMoreTitle => 'Memuat Lebih Banyak Lagu Secara Otomatis';

  @override
  String get paAutoRadioQueueTitle => 'Antrean Radio Otomatis';

  @override
  String get paAutoplayTitle => 'Putar Otomatis';

  @override
  String get paDisableAutoLoadRepeatAllTitle =>
      'Nonaktifkan Muat Otomatis dalam Mode Ulangi Semua';

  @override
  String get paAutoDownloadLikedTitle => 'Unduh Otomatis Saat Disukai';

  @override
  String get paEnableSimilarContentTitle => 'Aktifkan Konten Serupa';

  @override
  String get paPersistentShuffleTitle => 'Acak Persisten';

  @override
  String get paRememberShuffleRepeatTitle => 'Ingat Status Acak dan Ulang';

  @override
  String get paShufflePlaylistFirstTitle =>
      'Acak Playlist atau Album Terlebih Dahulu';

  @override
  String get paPreventDuplicatesTitle => 'Cegah Lagu yang Sama di Antrean';

  @override
  String get paAutoSkipErrorTitle =>
      'Lewati Secara Otomatis ke Lagu Berikutnya Ketika Terjadi Kesalahan';

  @override
  String get paSectionOthers => 'LAINNYA';

  @override
  String get paStopOnTaskRemovalTitle => 'Hentikan Musik Saat Menghapus Tugas';

  @override
  String get paPauseWhenMutedTitle => 'Jeda Musik Saat Media Dibisukan';

  @override
  String get paResumeBluetoothTitle =>
      'Lanjutkan Saat Koneksi Bluetooth Tersambung';

  @override
  String get paKeepScreenOnTitle =>
      'Jaga Layar Tetap Menyala Saat Pemutar Musik Dibuka';

  @override
  String get paKeepScreenOnSubtitle =>
      'Mencegah layar mati otomatis saat layar pemutar terbuka';

  @override
  String get contentSettingsTitle => 'Konten';

  @override
  String get contentSettingsSubtitle =>
      'Bahasa & negara wilayah, filter pencarian & aturan playlist';

  @override
  String get contentSectionRegional => 'WILAYAH & REKOMENDASI';

  @override
  String get contentLanguageTitle => 'Bahasa Konten Bawaan';

  @override
  String get contentCountryTitle => 'Negara Konten Bawaan';

  @override
  String contentSystemDetected(String value) {
    return 'Bawaan Perangkat ($value)';
  }

  @override
  String get contentSearchRegionHint => 'Cari bahasa atau negara...';

  @override
  String get contentSectionFilters => 'FILTER PENCARIAN ONLINE';

  @override
  String get contentHideExplicitTitle => 'Sembunyikan Konten Eksplisit';

  @override
  String get contentHideMusicVideosTitle => 'Sembunyikan Video Musik';

  @override
  String get contentHideShortsTitle => 'Sembunyikan YouTube Shorts';

  @override
  String get contentSectionPlaylistArtist => 'PLAYLIST & ARTIS';

  @override
  String get contentAddPositionTitle => 'Tambahkan ke Posisi Daftar Putar';

  @override
  String get contentPositionTop => 'Awal daftar putar';

  @override
  String get contentPositionBottom => 'Akhir daftar putar';

  @override
  String get contentShowArtistDescTitle => 'Tampilkan Deskripsi Artis';

  @override
  String get backupAndRestoreTitle => 'Pencadangan & Pemulihan';

  @override
  String get backupAndRestoreSubtitle =>
      'Ekspor atau pulihkan playlist, lagu disukai, riwayat & pengaturan';

  @override
  String get backupSummaryHeading => 'RINGKASAN DATA LOKAL';

  @override
  String get backupExportZipButton => 'Ekspor Cadangan (.zip)';

  @override
  String get backupExportJsonButton => 'Ekspor Cadangan (.json)';

  @override
  String get backupRestoreButton => 'Pulihkan Cadangan (.zip / .json)';

  @override
  String backupExportSuccessSnack(String path) {
    return 'Cadangan tersimpan di: $path';
  }

  @override
  String backupRestoreSuccessSnack(int playlists, int likes) {
    return 'Cadangan dipulihkan! ($playlists playlist, $likes lagu disukai)';
  }

  @override
  String get backupFailedSnack => 'Gagal memproses cadangan/pemulihan';

  @override
  String get navSearch => 'Cari';

  @override
  String get moodAll => 'Semua';

  @override
  String get searchTabOnline => 'Online';

  @override
  String get searchTabDevice => 'Lokal';

  @override
  String get searchOnlineIdleTitle => 'Jelajahi 5 Ekosistem Musik';

  @override
  String get searchOnlineIdleSubtitle =>
      'Cari di YT Music, Spotify, Apple Music, Deezer & SoundCloud — atau tempel tautan publik untuk diputar 100% bebas iklan.';

  @override
  String get searchDeviceHint => 'Saring lagu di penyimpanan perangkat...';

  @override
  String get trendingNewReleases => 'Tren & Rilis Baru';

  @override
  String get offlineBannerText => 'Mode Offline — Menampilkan Musik Perangkat';

  @override
  String get tabPlaylists => 'Playlist';

  @override
  String get tabOffline => 'Unduhan';

  @override
  String get deviceSongsHeading => 'Lagu Perangkat';

  @override
  String get platformAll => 'Semua';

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
  String get shareCardImageButton => 'Bagikan Kartu PNG';

  @override
  String get shareCardThemeLabel => 'Warna Kartu';

  @override
  String get shareCardWatermark => 'Mendengarkan di Neodym';

  @override
  String get shareCardGeneratingLabel => 'Menyiapkan PNG...';

  @override
  String radioStartedBasedOnSnack(String title, int count) {
    return 'Radio dimulai berdasarkan \"$title\" ($count lagu)';
  }

  @override
  String get overlayPermTitle => 'Aktifkan Dynamic Island di Layar Utama';

  @override
  String get overlayPermBody =>
      'Izinkan \"Tampilkan di atas aplikasi lain\" agar kapsul Dynamic Island Neodym tetap muncul di Home Screen HP saat musik berjalan.';

  @override
  String get overlayPermAllowButton => 'Izinkan Overlay';
}
