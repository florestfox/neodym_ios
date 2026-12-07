import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/services/lyrics_translation_service.dart';
import 'package:neodym/services/online_music_service.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/state/neodym_controller.dart';

enum AiResponseKind {
  songInfo,
  generatedPlaylist,
  viralPlaylists,
  generalMusic,
}

/// Interactive playlist draft produced by [NeodymAiService] that can be
/// previewed, played, shuffled, or saved straight into Neodym's Library.
class AiPlaylistDraft {
  const AiPlaylistDraft({
    required this.title,
    required this.description,
    required this.tracks,
  });

  final String title;
  final String description;
  final List<NeodymTrack> tracks;
}

/// Single chat message in [NeodymAiScreen].
class AiAssistantMessage {
  const AiAssistantMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.kind = AiResponseKind.generalMusic,
    this.featuredTrack,
    this.artistProfile,
    this.playlistDraft,
    this.viralPlaylists = const [],
    this.followUpChips = const [],
    this.savedPlaylistId,
  });

  final String id;
  final bool isUser;
  final String text;
  final AiResponseKind kind;
  final NeodymTrack? featuredTrack;
  final OnlineArtistProfile? artistProfile;
  final AiPlaylistDraft? playlistDraft;
  final List<OnlineCatalogItem> viralPlaylists;
  final List<String> followUpChips;
  final String? savedPlaylistId;

  AiAssistantMessage copyWith({String? savedPlaylistId}) {
    return AiAssistantMessage(
      id: id,
      isUser: isUser,
      text: text,
      kind: kind,
      featuredTrack: featuredTrack,
      artistProfile: artistProfile,
      playlistDraft: playlistDraft,
      viralPlaylists: viralPlaylists,
      followUpChips: followUpChips,
      savedPlaylistId: savedPlaylistId ?? this.savedPlaylistId,
    );
  }
}

class _AiPlan {
  const _AiPlan({
    required this.intent,
    this.reply = '',
    this.playlistTitle = '',
    this.queries = const [],
    this.songQuery = '',
    this.viralQuery = '',
  });

  final String intent;
  final String reply;
  final String playlistTitle;
  final List<String> queries;
  final String songQuery;
  final String viralQuery;
}

class _ExternalAiCallOutcome {
  const _ExternalAiCallOutcome({
    this.plan,
    this.errorMessage,
    this.usedModel,
  });

  final _AiPlan? plan;
  final String? errorMessage;
  final String? usedModel;
}

/// Multi-Provider Music AI Assistant powering **Neodym AI**:
/// - **Built-In Neodym Smart (Gratis / Free)**: conversational music assistant
///   handling greetings, questions, mood talks, live YouTube Music song & viral
///   playlist search, Wikipedia artist profiles, and LRCLIB lyrics knowledge.
/// - **Optional Multi-Provider External AI**: supports **Google Gemini**
///   (automatic fallback `gemini-2.5-flash` -> `gemini-2.0-flash` ->
///   `gemini-2.0-flash-lite` -> `gemini-1.5-flash`), **ChatGPT (OpenAI)**,
///   **Claude (Anthropic)**, and **DeepSeek AI** with multi-turn chat memory
///   and live connection testing.
class NeodymAiService {
  NeodymAiService._();

  static final NeodymAiService instance = NeodymAiService._();

  int _exampleCounter = 0;

  static String _newId() =>
      'ai_${DateTime.now().microsecondsSinceEpoch}_${math.Random().nextInt(9999)}';

  /// Live API Key connection tester for Gemini, ChatGPT, Claude, and DeepSeek.
  Future<({bool ok, String message})> testProviderConnection({
    required AiProviderType provider,
    required String apiKey,
    String customModel = '',
    required bool isId,
    http.Client? httpClient,
  }) async {
    if (provider == AiProviderType.freeBuiltIn) {
      return (
        ok: true,
        message: isId
            ? 'Neodym Smart aktif 100% gratis tanpa API Key.'
            : 'Neodym Smart is active 100% free with no API key.',
      );
    }
    final key = apiKey.trim();
    if (key.isEmpty) {
      return (
        ok: false,
        message: isId
            ? 'Masukkan API Key terlebih dahulu.'
            : 'Please enter an API key first.',
      );
    }

    final outcome = await _callExternalAiProvider(
      provider: provider,
      apiKey: key,
      customModel: customModel.trim(),
      prompt: 'Reply with short JSON: {"intent":"chat_only","reply":"OK"}',
      isId: isId,
      activeTrack: null,
      history: const [],
      httpClient: httpClient,
    );

    if (outcome.plan != null) {
      final modelLabel = (outcome.usedModel?.isNotEmpty ?? false)
          ? ' (${outcome.usedModel})'
          : '';
      return (
        ok: true,
        message: isId
            ? 'Terhubung ke ${provider.localizedLabel(isId: true)}$modelLabel!'
            : 'Connected to ${provider.localizedLabel(isId: false)}$modelLabel!',
      );
    }
    return (
      ok: false,
      message: outcome.errorMessage ??
          (isId
              ? 'Gagal terhubung ke ${provider.localizedLabel(isId: true)}. Periksa API Key & koneksi internet.'
              : 'Failed to reach ${provider.localizedLabel(isId: false)}. Check your API key & internet.'),
    );
  }

  /// Processes any natural-language Indonesian or English prompt and returns a
  /// grounded [AiAssistantMessage] (precise chat reply, song info, playable
  /// custom playlist, or real viral playlists).
  Future<AiAssistantMessage> sendPrompt(
    String rawPrompt, {
    required NeodymController controller,
    required bool isId,
    List<AiAssistantMessage> history = const [],
    http.Client? httpClient,
  }) async {
    final prompt = rawPrompt.trim();
    final prefs = controller.playerPrefs;
    final activeTrack = controller.audioHandler.currentTrack;

    // Resolve active external AI provider (supporting legacy Gemini key seamlessly)
    var provider = prefs.aiProvider;
    var apiKey = prefs.activeAiApiKey.trim();
    if (provider == AiProviderType.freeBuiltIn &&
        prefs.aiLyricsGeminiApiKey.trim().isNotEmpty &&
        apiKey.isEmpty) {
      // Only use Gemini when explicitly selected or migrated on load
      apiKey = '';
    }

    _AiPlan? aiPlan;
    String? externalErrorNotice;

    if (provider != AiProviderType.freeBuiltIn && apiKey.isNotEmpty) {
      final outcome = await _callExternalAiProvider(
        provider: provider,
        apiKey: apiKey,
        customModel: prefs.aiCustomModel.trim(),
        prompt: prompt,
        isId: isId,
        activeTrack: activeTrack,
        history: history,
        httpClient: httpClient,
      );
      aiPlan = outcome.plan;
      if (aiPlan == null && outcome.errorMessage != null) {
        externalErrorNotice = isId
            ? '\n\n⚠️ ${provider.localizedLabel(isId: true)}: ${outcome.errorMessage}. (Dijawab dengan Neodym Smart bawaan)'
            : '\n\n⚠️ ${provider.localizedLabel(isId: false)}: ${outcome.errorMessage}. (Answered via built-in Neodym Smart)';
      }
    }

    final intent = _resolveIntent(prompt, aiPlan);
    AiAssistantMessage response;

    switch (intent) {
      case 'chat_only':
        response = _handleConversationalReply(
          prompt: prompt,
          controller: controller,
          isId: isId,
          aiPlan: aiPlan,
        );
      case 'viral_playlists':
        response = await _handleViralPlaylists(
          prompt: prompt,
          controller: controller,
          isId: isId,
          aiPlan: aiPlan,
        );
      case 'create_playlist':
        response = await _handleCreatePlaylist(
          prompt: prompt,
          controller: controller,
          isId: isId,
          aiPlan: aiPlan,
        );
      case 'song_info':
        response = await _handleSongInfo(
          prompt: prompt,
          controller: controller,
          isId: isId,
          aiPlan: aiPlan,
          httpClient: httpClient,
        );
      default:
        response = await _handleGeneralOrRecommend(
          prompt: prompt,
          controller: controller,
          isId: isId,
          aiPlan: aiPlan,
        );
    }

    if (externalErrorNotice != null && externalErrorNotice.isNotEmpty) {
      return AiAssistantMessage(
        id: response.id,
        isUser: response.isUser,
        text: '${response.text}$externalErrorNotice',
        kind: response.kind,
        featuredTrack: response.featuredTrack,
        artistProfile: response.artistProfile,
        playlistDraft: response.playlistDraft,
        viralPlaylists: response.viralPlaylists,
        followUpChips: response.followUpChips,
        savedPlaylistId: response.savedPlaylistId,
      );
    }
    return response;
  }

  String _resolveIntent(String prompt, _AiPlan? aiPlan) {
    final lower = prompt.toLowerCase().trim();

    final wantsCreate =
        lower.contains('bikin') ||
        lower.contains('buatkan') ||
        lower.contains('buat playlist') ||
        lower.contains('buatin') ||
        lower.contains('contoh playlist') ||
        lower.contains('example playlist') ||
        lower.contains('create playlist') ||
        lower.contains('create an example') ||
        lower.contains('make a playlist') ||
        lower.contains('make playlist') ||
        lower.contains('build a playlist') ||
        lower.contains('generate playlist') ||
        lower.contains('playlist untuk') ||
        lower.contains('playlist buat');

    final wantsViral =
        lower.contains('viral') ||
        lower.contains('tiktok') ||
        lower.contains('trending playlist') ||
        lower.contains('cari playlist') ||
        lower.contains('cariin playlist') ||
        lower.contains('find playlist') ||
        lower.contains('find viral') ||
        lower.contains('playlist populer') ||
        lower.contains('playlist hits');

    final wantsSongInfo =
        lower.contains('lagu ini') ||
        lower.contains('sedang diputar') ||
        lower.contains('lagi diputar') ||
        lower.contains('current song') ||
        lower.contains('playing now') ||
        lower.contains('makna lagu') ||
        lower.contains('arti lagu') ||
        lower.contains('tentang lagu') ||
        lower.contains('info lagu') ||
        lower.contains('siapa penyanyi') ||
        lower.contains('siapa yang nyanyi') ||
        lower.contains('ceritakan lagu') ||
        lower.contains('jelaskan lagu') ||
        lower.contains('tell me about') ||
        lower.contains('about current') ||
        lower.contains('who sings') ||
        lower.contains('meaning of') ||
        lower.contains('lyrics of') ||
        lower.contains('lirik lagu');

    // When an external LLM (Gemini / ChatGPT / Claude / DeepSeek) succeeded,
    // trust its intent unless the user gave an explicit playlist/viral command!
    if (aiPlan != null) {
      if (wantsViral && !wantsCreate) return 'viral_playlists';
      if (wantsCreate) return 'create_playlist';
      if (const {
        'chat_only',
        'song_info',
        'create_playlist',
        'viral_playlists',
      }.contains(aiPlan.intent)) {
        return aiPlan.intent;
      }
      if (aiPlan.queries.isEmpty &&
          aiPlan.songQuery.isEmpty &&
          aiPlan.viralQuery.isEmpty &&
          aiPlan.reply.isNotEmpty) {
        return 'chat_only';
      }
    }

    if (wantsViral && !wantsCreate) return 'viral_playlists';
    if (wantsCreate) return 'create_playlist';
    if (wantsSongInfo) return 'song_info';

    // Handle conversational greetings, small talk, & knowledge questions cleanly
    // BEFORE any music-search fallback (so "hai" NEVER searches YouTube!).
    if (_isConversationalOnlyPrompt(lower)) {
      return 'chat_only';
    }

    if (lower.contains('playlist') ||
        lower.contains('mix') ||
        lower.contains('rekomendasi lagu') ||
        lower.contains('recommend songs') ||
        lower.contains('carikan lagu') ||
        lower.contains('cariin lagu')) {
      return 'create_playlist';
    }
    if (lower.contains('lagu') ||
        lower.contains('song') ||
        lower.contains('artis') ||
        lower.contains('artist')) {
      return 'song_info';
    }

    // Check if user shared a music mood ("lagi galau", "butuh semangat", etc.)
    if (_matchesMoodExpression(lower)) {
      return 'general';
    }

    return 'chat_only';
  }

  static bool _isConversationalOnlyPrompt(String lower) {
    final normalized = lower
        .replaceAll(RegExp(r'[^\w\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) return true;

    const exactGreetings = <String>{
      'hai',
      'halo',
      'hallo',
      'helo',
      'hello',
      'hi',
      'hey',
      'hei',
      'yo',
      'oy',
      'oi',
      'p',
      'pp',
      'ping',
      'tes',
      'test',
      'pagi',
      'selamat pagi',
      'siang',
      'selamat siang',
      'sore',
      'selamat sore',
      'malam',
      'selamat malam',
      'assalamualaikum',
      'assalamu alaikum',
      'ok',
      'oke',
      'okey',
      'sip',
      'siap',
      'mantap',
      'keren',
      'bagus',
      'nice',
      'cool',
      'thanks',
      'thank you',
      'terima kasih',
      'makasih',
      'thx',
      'bye',
      'dadah',
    };
    if (exactGreetings.contains(normalized)) return true;

    final greetingPrefix = RegExp(
      r'^(hai|halo|hallo|helo|hello|hi|hey|selamat pagi|selamat siang|selamat sore|selamat malam|assalamualaikum)\b',
    );
    if (greetingPrefix.hasMatch(normalized) && normalized.split(' ').length <= 4) {
      return true;
    }

    const conversationalPhrases = <String>[
      'apa kabar',
      'gimana kabar',
      'how are you',
      'siapa kamu',
      'kamu siapa',
      'lu siapa',
      'who are you',
      'kamu bisa apa',
      'bisa ngapain',
      'what can you do',
      'fitur apa',
      'cara pakai',
      'bantuan',
      'terima kasih',
      'makasih',
      'apa itu flac',
      'apa itu hi res',
      'apa itu hires',
      'apa itu lossless',
      'beda flac',
      'equalizer',
      'setting eq',
      'hemat kuota',
      'hemat data',
      'api key',
      'gemini',
      'claude',
      'chatgpt',
      'deepseek',
      'cara download',
      'cara simpan',
    ];
    for (final phrase in conversationalPhrases) {
      if (normalized.contains(phrase)) return true;
    }
    return false;
  }

  static bool _matchesMoodExpression(String lower) {
    return lower.contains('galau') ||
        lower.contains('sedih') ||
        lower.contains('santai') ||
        lower.contains('chill') ||
        lower.contains('semangat') ||
        lower.contains('workout') ||
        lower.contains('olahraga') ||
        lower.contains('fokus') ||
        lower.contains('tidur') ||
        lower.contains('romantis') ||
        lower.contains('capek') ||
        lower.contains('pusing') ||
        lower.contains('bosan');
  }

  AiAssistantMessage _handleConversationalReply({
    required String prompt,
    required NeodymController controller,
    required bool isId,
    _AiPlan? aiPlan,
  }) {
    final activeTrack = controller.audioHandler.currentTrack;

    // 1. If an external LLM (Gemini / ChatGPT / Claude / DeepSeek) generated a reply,
    //    return its exact conversational answer!
    if (aiPlan != null && aiPlan.reply.trim().isNotEmpty) {
      return AiAssistantMessage(
        id: _newId(),
        isUser: false,
        text: aiPlan.reply.trim(),
        kind: AiResponseKind.generalMusic,
        followUpChips: isId
            ? const [
                '✨ Buatkan contoh playlist santai malam',
                '🔥 Cari playlist viral terbaru',
                '🎵 Info lagu yang sedang diputar',
              ]
            : const [
                '✨ Create an example chill night playlist',
                '🔥 Find viral playlists',
                '🎵 About current playing song',
              ],
      );
    }

    // 2. Smart built-in conversational responder (precise, friendly, zero bogus songs!)
    final lower = prompt
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    String reply;
    if (RegExp(
      r'^(hai|halo|hallo|helo|hello|hi|hey|hei|yo|oy|oi|p|pp|ping|tes|test|pagi|siang|sore|malam|selamat|assalamualaikum)',
    ).hasMatch(lower)) {
      final nowPlayingHint = activeTrack != null
          ? (isId
                ? ' Lagi dengerin "${activeTrack.title}" dari ${activeTrack.artist} ya?'
                : ' Listening to "${activeTrack.title}" by ${activeTrack.artist}?')
          : '';
      reply = isId
          ? 'Hai juga! 👋 Aku Neodym AI, asisten musik pribadimu.$nowPlayingHint Mau aku bantu apa hari ini—tanya info lagu, cari playlist viral, atau bikinin playlist sesuai mood kamu?'
          : 'Hey there! 👋 I am Neodym AI, your personal music assistant.$nowPlayingHint How can I help today—song info, trending viral playlists, or a custom mood mix?';
    } else if (lower.contains('apa kabar') ||
        lower.contains('gimana kabar') ||
        lower.contains('how are you')) {
      reply = isId
          ? 'Kabar baik dan siap muter musik keren buat kamu! 🎧 Kamu sendiri lagi pengen suasana musik yang kayak gimana hari ini—santai, galau, fokus kerja, atau yang bikin semangat?'
          : 'Doing great and ready to spin some great music for you! 🎧 What vibe are you in the mood for today—chill, focus, sad ballads, or upbeat energy?';
    } else if (lower.contains('siapa kamu') ||
        lower.contains('kamu siapa') ||
        lower.contains('lu siapa') ||
        lower.contains('who are you') ||
        lower.contains('bisa ngapain') ||
        lower.contains('kamu bisa apa') ||
        lower.contains('what can you do') ||
        lower.contains('fitur apa') ||
        lower.contains('bantuan') ||
        lower.contains('cara pakai')) {
      reply = isId
          ? 'Aku Neodym AI! Aku bisa membantumu:\n'
                '• Menjawab pertanyaan soal musik, audio Hi-Res, EQ, atau lagu & artis favoritmu\n'
                '• Membuatkan playlist kustom sesuai mood/genre dan menyimpannya langsung ke Pustaka\n'
                '• Mencari playlist viral & komunitas terbaru dari YouTube Music\n\n'
                'Kamu juga bisa menghubungkan API Key Gemini, ChatGPT, Claude, atau DeepSeek lewat ikon kunci 🔑 di pojok kanan atas untuk obrolan AI yang lebih bebas!'
          : 'I am Neodym AI! I can help you:\n'
                '• Answer questions about music, Hi-Res audio, EQ, or any song & artist\n'
                '• Build custom mood/genre playlists ready to save straight to your Library\n'
                '• Discover real viral & community playlists\n\n'
                'You can also connect a Gemini, ChatGPT, Claude, or DeepSeek API key via the 🔑 icon at the top right for full LLM chat!';
    } else if (lower.contains('terima kasih') ||
        lower.contains('makasih') ||
        lower.contains('thanks') ||
        lower.contains('thank you') ||
        lower.contains('thx')) {
      reply = isId
          ? 'Sama-sama! 😊 Selamat menikmati musikmu—kabari saja kapan pun butuh rekomendasi lagu atau playlist baru.'
          : 'You are very welcome! 😊 Enjoy your music—just let me know whenever you want another song lookup or fresh playlist.';
    } else if (lower.contains('flac') ||
        lower.contains('hi res') ||
        lower.contains('hires') ||
        lower.contains('lossless') ||
        lower.contains('mp3')) {
      reply = isId
          ? 'FLAC & ALAC adalah format audio lossless (tanpa kehilangan detail dari master studio), sedangkan Hi-Res memiliki resolusi di atas kualitas CD (>16-bit / >44.1kHz, seperti 24-bit/96kHz). MP3/AAC/Opus adalah format terkompresi yang jauh lebih hemat kuota dan penyimpanan—cocok untuk streaming seluler!'
          : 'FLAC & ALAC are lossless formats preserving studio-master detail, while Hi-Res exceeds CD quality (>16-bit / >44.1kHz, e.g. 24-bit/96kHz). MP3/AAC/Opus are compressed formats that save huge bandwidth and storage—ideal for mobile streaming!';
    } else if (lower.contains('equalizer') ||
        lower.contains('setting eq') ||
        lower.contains('bass')) {
      reply = isId
          ? 'Tips cepat Equalizer di Neodym (buka Pengaturan → Equalizer):\n'
                '• Bass nendang: naikkan 60Hz (+4 dB) & 230Hz (+2 dB), aktifkan Bass Boost 30–50%\n'
                '• Vokal jernih: naikkan 910Hz (+2 dB) & 3.6kHz (+3 dB)\n'
                '• Detail bersih: naikkan 14kHz (+2.5 dB) tanpa berlebihan agar tidak tajam.'
          : 'Quick Neodym Equalizer tips (Settings → Equalizer):\n'
                '• Punchy bass: boost 60Hz (+4 dB) & 230Hz (+2 dB), set Bass Boost 30–50%\n'
                '• Clear vocals: lift 910Hz (+2 dB) & 3.6kHz (+3 dB)\n'
                '• Crisp treble: gently lift 14kHz (+2.5 dB).';
    } else if (lower.contains('hemat kuota') ||
        lower.contains('hemat data') ||
        lower.contains('kuota')) {
      reply = isId
          ? 'Untuk menghemat kuota internet di Neodym:\n'
                '1. Aktifkan "Mode Hemat Kuota" (Otomatis di Data Seluler) di Pengaturan → Pemutar & Audio atau Penyimpanan & Cache.\n'
                '2. Biarkan Kualitas Audio di "Otomatis" agar otomatis turun ke bitrate hemat saat memakai data seluler.\n'
                '3. Unduh lagu favorit saat tersambung Wi-Fi agar pemutaran berikutnya 0 KB!'
          : 'To conserve mobile data in Neodym:\n'
                '1. Enable "Mobile Data Saver" (Auto on Cellular) in Settings → Player & Audio or Storage & Cache.\n'
                '2. Keep Audio Quality on "Auto" so cellular playback uses data-friendly bitrates.\n'
                '3. Download favorite songs on Wi-Fi for 0 KB offline playback!';
    } else if (lower.contains('api key') ||
        lower.contains('gemini') ||
        lower.contains('claude') ||
        lower.contains('chatgpt') ||
        lower.contains('deepseek')) {
      reply = isId
          ? 'Neodym AI mendukung 5 pilihan mesin: Neodym Smart (Gratis), Google Gemini, ChatGPT (OpenAI), Claude (Anthropic), dan DeepSeek AI! Ketuk ikon kunci 🔑 di pojok kanan atas untuk memilih penyedia AI, memasukkan API Key, lalu tekan "Tes Koneksi" untuk memastikan kunci aktif.'
          : 'Neodym AI supports 5 engines: Neodym Smart (Free), Google Gemini, ChatGPT (OpenAI), Claude (Anthropic), and DeepSeek AI! Tap the 🔑 key icon at the top right to choose your provider, enter your API key, and tap "Test Key" to verify connectivity.';
    } else if (lower.contains('download') || lower.contains('simpan')) {
      reply = isId
          ? 'Kamu bisa menyimpan lagu untuk diputar offline lewat tombol panah unduh (↓) pada baris lagu, atau ketuk tombol "Simpan Playlist" di kartu playlist Neodym AI untuk langsung menambahkannya ke Pustaka → Playlist!'
          : 'You can save songs offline via the download icon (↓) on any online track, or tap "Save Playlist" on any Neodym AI playlist card to add it straight to Library → Playlists!';
    } else if (const {'ok', 'oke', 'okey', 'sip', 'siap', 'mantap', 'keren', 'bagus', 'nice', 'cool'}.contains(lower)) {
      reply = isId
          ? 'Siap! 👍 Kalau butuh cari lagu, tanya makna lirik, atau bikin playlist baru, tinggal ketik saja di sini ya.'
          : 'Awesome! 👍 Whenever you want song details, lyrics info, or a fresh playlist, just type it right here.';
    } else {
      reply = isId
          ? 'Pertanyaan menarik! Untuk pertanyaan bebas di luar pencarian lagu/playlist, kamu bisa mengaktifkan API Key Gemini, ChatGPT, Claude, atau DeepSeek lewat ikon kunci 🔑 di kanan atas agar aku bisa menjawab topik apa pun secara mendalam. Sementara itu, aku juga siap mencari info lagu, playlist viral, atau meracik playlist musik buatmu!'
          : 'Great question! For open-ended questions beyond music search & playlists, connect a Gemini, ChatGPT, Claude, or DeepSeek API key via the 🔑 icon at the top right so I can answer anything in depth. Meanwhile, I can look up any song, find viral playlists, or curate custom music mixes right away!';
    }

    return AiAssistantMessage(
      id: _newId(),
      isUser: false,
      text: reply,
      kind: AiResponseKind.generalMusic,
      followUpChips: isId
          ? const [
              '✨ Buatkan contoh playlist santai malam',
              '🔥 Cari playlist viral terbaru',
              '🎵 Info lagu yang sedang diputar',
            ]
          : const [
              '✨ Create an example chill night playlist',
              '🔥 Find viral playlists',
              '🎵 About current playing song',
            ],
    );
  }

  Future<AiAssistantMessage> _handleViralPlaylists({
    required String prompt,
    required NeodymController controller,
    required bool isId,
    _AiPlan? aiPlan,
  }) async {
    final hl = isId ? 'id' : 'en';
    final gl = controller.playerPrefs.effectiveContentCountryCode;

    var query = aiPlan?.viralQuery.trim() ?? '';
    if (query.isEmpty) {
      query = _cleanCommandNoise(prompt);
      if (query.length < 3 ||
          query.toLowerCase() == 'viral' ||
          query.toLowerCase() == 'playlist viral' ||
          query.toLowerCase() == 'viral playlists') {
        query = isId
            ? 'playlist viral tiktok indonesia hits terbaru'
            : 'viral trending hits playlist';
      } else if (!query.toLowerCase().contains('playlist') &&
          !query.toLowerCase().contains('viral')) {
        query = '$query viral playlist';
      }
    }

    List<OnlineCatalogItem> playlists = const [];
    try {
      playlists = await controller.onlineMusicService.searchCommunityPlaylists(
        query,
        hl: hl,
        gl: gl,
        limit: 8,
      );
    } catch (_) {}

    if (playlists.isNotEmpty) {
      final reply = (aiPlan?.reply.trim().isNotEmpty ?? false)
          ? aiPlan!.reply.trim()
          : (isId
                ? 'Ini dia ${playlists.length} playlist viral & komunitas yang paling relevan untuk "$query". Ketuk kartu untuk melihat daftar lagunya, tekan ▶ untuk langsung putar, atau simpan salinannya ke Pustaka!'
                : 'Found ${playlists.length} trending & viral playlists for "$query". Tap any playlist to browse its tracks, hit ▶ to play right away, or save a copy to your Library!');
      return AiAssistantMessage(
        id: _newId(),
        isUser: false,
        text: reply,
        kind: AiResponseKind.viralPlaylists,
        viralPlaylists: playlists,
        followUpChips: isId
            ? const [
                '✨ Buatkan contoh playlist galau malam',
                '🔥 Cari playlist viral TikTok Indo',
                '🎵 Info lagu yang sedang diputar',
              ]
            : const [
                '✨ Create an example chill night playlist',
                '🔥 Find viral workout playlists',
                '🎵 About current playing song',
              ],
      );
    }

    // Offline/empty fallback: build a playable viral mix draft from search/pool
    final fallbackTracks = await _gatherTracks(
      queries: [query, isId ? 'lagu viral indonesia hits' : 'viral top hits'],
      targetCount: 14,
      controller: controller,
    );
    final title = isId ? 'Pilihan Viral Neodym AI' : 'Neodym AI Viral Mix';
    return AiAssistantMessage(
      id: _newId(),
      isUser: false,
      text: isId
          ? 'Playlist komunitas sedang tidak terjangkau, jadi aku langsung meracikkan playlist viral berisi ${fallbackTracks.length} lagu siap putar untukmu!'
          : 'Community playlists are currently unreachable, so I curated a playable viral mix of ${fallbackTracks.length} songs for you right away!',
      kind: AiResponseKind.generatedPlaylist,
      playlistDraft: fallbackTracks.isEmpty
          ? null
          : AiPlaylistDraft(
              title: title,
              description: isId
                  ? 'Racikan hits viral pilihan Neodym AI'
                  : 'Viral hits curated by Neodym AI',
              tracks: fallbackTracks,
            ),
      followUpChips: isId
          ? const [
              '✨ Buatkan contoh playlist santai',
              '⚡ Bikinin playlist semangat gym',
            ]
          : const [
              '✨ Create an example chill playlist',
              '⚡ Make an upbeat workout playlist',
            ],
    );
  }

  Future<AiAssistantMessage> _handleCreatePlaylist({
    required String prompt,
    required NeodymController controller,
    required bool isId,
    _AiPlan? aiPlan,
  }) async {
    final lower = prompt.toLowerCase();
    final countMatch = RegExp(
      r'\b(\d{1,2})\s*(?:lagu|songs?|tracks?)\b',
      caseSensitive: false,
    ).firstMatch(prompt);
    final targetCount =
        (countMatch != null ? int.tryParse(countMatch.group(1)!) : null)
            ?.clamp(6, 25) ??
        14;

    final isGenericExample =
        (lower.contains('contoh') || lower.contains('example')) &&
        _cleanCommandNoise(prompt).length < 4;

    String title = aiPlan?.playlistTitle.trim() ?? '';
    List<String> queries = List<String>.from(aiPlan?.queries ?? const []);
    String vibeNote = '';

    if (queries.isEmpty || title.isEmpty) {
      final preset = _deriveMoodPreset(
        prompt: prompt,
        isId: isId,
        isGenericExample: isGenericExample,
      );
      if (title.isEmpty) title = preset.$1;
      if (queries.isEmpty) queries = preset.$2;
      vibeNote = preset.$3;
    }

    final tracks = await _gatherTracks(
      queries: queries,
      targetCount: targetCount,
      controller: controller,
    );

    if (tracks.isEmpty) {
      return AiAssistantMessage(
        id: _newId(),
        isUser: false,
        text: isId
            ? 'Maaf, aku belum menemukan lagu yang cocok saat ini (pastikan koneksi internet aktif atau ada lagu lokal di Pustaka). Coba sebutkan nama artis atau genre lain ya!'
            : 'I could not find matching songs right now (check your connection or local Library). Try naming a specific mood, genre, or artist!',
        kind: AiResponseKind.generalMusic,
      );
    }

    final reply = (aiPlan?.reply.trim().isNotEmpty ?? false)
        ? aiPlan!.reply.trim()
        : (isId
              ? 'Siap! Aku sudah membuatkan playlist "$title" berisi ${tracks.length} lagu pilihan.${vibeNote.isNotEmpty ? ' $vibeNote' : ''}\nKetuk "Simpan Playlist" untuk langsung menyimpannya ke tab Pustaka → Playlist, atau tekan "Putar Semua" untuk langsung mendengarkan!'
              : 'Done! I built the playlist "$title" with ${tracks.length} handpicked tracks.${vibeNote.isNotEmpty ? ' $vibeNote' : ''}\nTap "Save Playlist" to add it straight to your Library, or hit "Play All" to listen immediately!');

    return AiAssistantMessage(
      id: _newId(),
      isUser: false,
      text: reply,
      kind: AiResponseKind.generatedPlaylist,
      playlistDraft: AiPlaylistDraft(
        title: title,
        description: vibeNote.isNotEmpty
            ? vibeNote
            : (isId ? 'Dibuat otomatis oleh Neodym AI' : 'Curated by Neodym AI'),
        tracks: tracks,
      ),
      followUpChips: isId
          ? const [
              '🔥 Cari playlist viral terbaru',
              '✨ Buatkan contoh playlist lain',
              '🎵 Info lagu yang sedang diputar',
            ]
          : const [
              '🔥 Find latest viral playlists',
              '✨ Create another example playlist',
              '🎵 About current playing song',
            ],
    );
  }

  Future<AiAssistantMessage> _handleSongInfo({
    required String prompt,
    required NeodymController controller,
    required bool isId,
    _AiPlan? aiPlan,
    http.Client? httpClient,
  }) async {
    final lower = prompt.toLowerCase();
    final refersToCurrent =
        lower.contains('lagu ini') ||
        lower.contains('sedang diputar') ||
        lower.contains('lagi diputar') ||
        lower.contains('sekarang') ||
        lower.contains('current song') ||
        lower.contains('this song') ||
        lower.contains('playing now');

    NeodymTrack? targetTrack;
    if (refersToCurrent) {
      targetTrack = controller.audioHandler.currentTrack;
    }

    final queryTopic = (aiPlan?.songQuery.trim().isNotEmpty ?? false)
        ? aiPlan!.songQuery.trim()
        : _cleanCommandNoise(prompt);

    if (targetTrack == null && queryTopic.isNotEmpty) {
      final qLow = queryTopic.toLowerCase();
      for (final t in [
        ...controller.allSongs,
        ...controller.recentlyPlayed,
        ...controller.quickPicks,
      ]) {
        if (t.title.toLowerCase().contains(qLow) ||
            t.artist.toLowerCase().contains(qLow)) {
          targetTrack = t;
          break;
        }
      }
      if (targetTrack == null) {
        try {
          final hits = await controller.onlineMusicService.searchOnline(
            queryTopic,
            limit: 4,
          );
          if (hits.isNotEmpty) targetTrack = hits.first;
        } catch (_) {}
      }
    }

    targetTrack ??= controller.audioHandler.currentTrack;

    if (targetTrack == null) {
      return AiAssistantMessage(
        id: _newId(),
        isUser: false,
        text: (aiPlan?.reply.trim().isNotEmpty ?? false)
            ? aiPlan!.reply.trim()
            : (isId
                  ? 'Belum ada lagu yang sedang diputar atau cocok dengan pertanyaanmu. Coba sebutkan judul lagu atau nama artisnya, misalnya: "Jelaskan lagu Snooze SZA"!'
                  : 'No song is playing right now and I could not match a specific title. Try asking with a song or artist name, e.g. "Tell me about Snooze by SZA"!'),
        kind: AiResponseKind.songInfo,
      );
    }

    final primaryArtist = ArtistDetailScreen.primaryArtistName(
      targetTrack.artist,
    );
    OnlineArtistProfile? profile;
    try {
      profile = await controller.onlineMusicService.fetchArtistProfile(
        artistName: primaryArtist,
        fallbackAvatarUrl: targetTrack.artworkUrl,
      );
    } catch (_) {}

    String lyricExcerpt = '';
    try {
      final lyrics = await controller.lyricsService
          .getLyricsForTrack(targetTrack)
          .timeout(const Duration(seconds: 2));
      if (!lyrics.isEmpty) {
        final lines = lyrics.allDisplayLines
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .take(3)
            .toList();
        if (lines.isNotEmpty) {
          lyricExcerpt = lines.join('\n');
        }
      }
    } catch (_) {}

    String? bio = profile?.description?.trim();
    if (bio != null && bio.length > 260) {
      bio = '${bio.substring(0, 257).trim()}...';
    }
    if (isId &&
        bio != null &&
        bio.isNotEmpty &&
        !_looksIndonesian(bio) &&
        httpClient == null) {
      try {
        final prefs = controller.playerPrefs;
        final translated = await LyricsTranslationService.instance
            .translateLines(
              [bio],
              targetLang: 'id',
              provider: prefs.aiProvider,
              apiKey: prefs.activeAiApiKey,
              geminiApiKey: prefs.aiLyricsGeminiApiKey,
              customModel: prefs.aiCustomModel,
            )
            .timeout(const Duration(seconds: 3));
        if (translated != null && translated.isNotEmpty) {
          bio = translated.first;
        }
      } catch (_) {}
    }

    final buf = StringBuffer();
    if (aiPlan?.reply.trim().isNotEmpty ?? false) {
      buf.writeln(aiPlan!.reply.trim());
    } else if (isId) {
      final durText = targetTrack.duration.inSeconds > 0
          ? '${targetTrack.duration.inMinutes}:${(targetTrack.duration.inSeconds % 60).toString().padLeft(2, '0')}'
          : '-';
      buf.writeln('🎵 ${targetTrack.title} — ${targetTrack.artist}');
      if (targetTrack.album.isNotEmpty &&
          targetTrack.album.toLowerCase() != 'single' &&
          targetTrack.album.toLowerCase() != 'youtube music') {
        buf.writeln('Album: ${targetTrack.album} • Durasi: $durText');
      } else {
        buf.writeln('Durasi: $durText • Kualitas: ${targetTrack.technicalSummary}');
      }
      if (bio != null && bio.isNotEmpty) {
        buf.writeln('\nTentang $primaryArtist:\n$bio');
      }
      if (lyricExcerpt.isNotEmpty) {
        buf.writeln('\nCuplikan lirik:\n"$lyricExcerpt"');
      }
    } else {
      final durText = targetTrack.duration.inSeconds > 0
          ? '${targetTrack.duration.inMinutes}:${(targetTrack.duration.inSeconds % 60).toString().padLeft(2, '0')}'
          : '-';
      buf.writeln('🎵 ${targetTrack.title} — ${targetTrack.artist}');
      buf.writeln(
        'Album: ${targetTrack.album.isNotEmpty ? targetTrack.album : 'Single'} • Duration: $durText',
      );
      if (bio != null && bio.isNotEmpty) {
        buf.writeln('\nAbout $primaryArtist:\n$bio');
      }
      if (lyricExcerpt.isNotEmpty) {
        buf.writeln('\nLyric highlight:\n"$lyricExcerpt"');
      }
    }

    return AiAssistantMessage(
      id: _newId(),
      isUser: false,
      text: buf.toString().trim(),
      kind: AiResponseKind.songInfo,
      featuredTrack: targetTrack,
      artistProfile: profile,
      followUpChips: isId
          ? [
              '✨ Bikinin playlist mirip ${targetTrack.artist}',
              '🔥 Cari playlist viral terbaru',
            ]
          : [
              '✨ Create a playlist like ${targetTrack.artist}',
              '🔥 Find viral playlists',
            ],
    );
  }

  Future<AiAssistantMessage> _handleGeneralOrRecommend({
    required String prompt,
    required NeodymController controller,
    required bool isId,
    _AiPlan? aiPlan,
  }) async {
    final preset = _deriveMoodPreset(
      prompt: prompt,
      isId: isId,
      isGenericExample: false,
    );
    final queries = (aiPlan != null && aiPlan.queries.isNotEmpty)
        ? aiPlan.queries
        : preset.$2;

    final tracks = await _gatherTracks(
      queries: queries,
      targetCount: 10,
      controller: controller,
    );

    final reply = (aiPlan?.reply.trim().isNotEmpty ?? false)
        ? aiPlan!.reply.trim()
        : (isId
              ? 'Aku paham suasana hatimu! ${preset.$3} Ini sudah aku pilihkan ${tracks.length} lagu yang pas buat menemani harimu:'
              : 'Got your vibe! ${preset.$3} Here are ${tracks.length} tracks curated to match your mood:');

    return AiAssistantMessage(
      id: _newId(),
      isUser: false,
      text: reply,
      kind: tracks.isNotEmpty
          ? AiResponseKind.generatedPlaylist
          : AiResponseKind.generalMusic,
      playlistDraft: tracks.isEmpty
          ? null
          : AiPlaylistDraft(
              title: (aiPlan?.playlistTitle.trim().isNotEmpty ?? false)
                  ? aiPlan!.playlistTitle.trim()
                  : preset.$1,
              description: preset.$3,
              tracks: tracks,
            ),
      followUpChips: isId
          ? const [
              '✨ Buatkan contoh playlist santai malam',
              '🔥 Cari playlist viral terbaru',
              '🎵 Info lagu yang sedang diputar',
            ]
          : const [
              '✨ Create an example chill night playlist',
              '🔥 Find viral playlists',
              '🎵 About current playing song',
            ],
    );
  }

  Future<List<NeodymTrack>> _gatherTracks({
    required List<String> queries,
    required int targetCount,
    required NeodymController controller,
  }) async {
    final collected = <NeodymTrack>[];
    final seenIds = <int>{};
    final seenTitleKey = <String>{};

    void addTrack(NeodymTrack t) {
      if (collected.length >= targetCount) return;
      final key =
          '${t.title.toLowerCase().trim()}|${t.artist.toLowerCase().trim()}';
      if (seenIds.add(t.id) && seenTitleKey.add(key)) {
        collected.add(t);
      }
    }

    final perQueryLimit = (targetCount / math.max(1, queries.length)).ceil() + 4;
    for (final q in queries.take(3)) {
      if (collected.length >= targetCount) break;
      final trimmed = q.trim();
      if (trimmed.isEmpty) continue;
      try {
        final found = await controller.onlineMusicService.searchOnline(
          trimmed,
          limit: perQueryLimit.clamp(6, 18),
        );
        for (final t in found) {
          addTrack(t);
        }
      } catch (_) {}
    }

    if (collected.length < math.min(6, targetCount)) {
      final pool = <NeodymTrack>[
        ...controller.quickPicks,
        ...controller.trendingReleases,
        ...controller.allSongs,
      ];
      for (final t in pool) {
        addTrack(t);
      }
    }

    return collected;
  }

  (String title, List<String> queries, String vibeNote) _deriveMoodPreset({
    required String prompt,
    required bool isId,
    required bool isGenericExample,
  }) {
    final lower = prompt.toLowerCase();

    if (isGenericExample) {
      final examples = isId
          ? <(String, List<String>, String)>[
              (
                'Senja & Kopi Santai',
                ['indie pop indonesia santai', 'acoustic chill coffee songs'],
                'Perpaduan pop akustik & indie hangat untuk menemani waktu santai.',
              ),
              (
                'Night Drive Neon',
                ['synthwave r&b night drive hits', 'the weeknd sza chill'],
                'Atmosfer R&B dan pop malam hari yang halus untuk berkendara.',
              ),
              (
                'Fokus & Produktif',
                ['lofi beats study focus', 'instrumental chill hip hop'],
                'Irama lembut bebas distraksi untuk belajar dan bekerja.',
              ),
            ]
          : <(String, List<String>, String)>[
              (
                'Midnight Chill & Coffee',
                ['chill indie acoustic night', 'lo-fi r&b relax songs'],
                'Warm acoustic and late-night chill picks to unwind.',
              ),
              (
                'Neon Night Drive',
                ['the weeknd synthpop night drive', 'dreamy pop hits'],
                'Smooth R&B and neon pop built for midnight cruising.',
              ),
              (
                'Deep Focus Flow',
                ['lofi beats study focus', 'ambient instrumental chill'],
                'Steady distraction-free grooves for deep work and study.',
              ),
            ];
      return examples[(_exampleCounter++) % examples.length];
    }

    if (lower.contains('galau') ||
        lower.contains('sedih') ||
        lower.contains('sad') ||
        lower.contains('patah hati')) {
      return (
        isId ? 'Galau Tengah Malam' : 'Midnight Heartbreak',
        isId
            ? ['lagu galau indonesia terpopuler', 'ballad sedih akustik indo']
            : ['sad acoustic heartbreak songs', 'emotional pop ballads'],
        isId
            ? 'Lagu ballad & akustik penuh perasaan untuk menemani suasana hati.'
            : 'Emotional acoustic and ballad tracks for reflective moments.',
      );
    }

    if (lower.contains('gym') ||
        lower.contains('olahraga') ||
        lower.contains('lari') ||
        lower.contains('workout') ||
        lower.contains('semangat') ||
        lower.contains('energi') ||
        lower.contains('upbeat')) {
      return (
        isId ? 'Energi & Workout Boost' : 'High-Energy Workout Boost',
        ['workout pump hip hop rock hits', 'upbeat energetic pop gym music'],
        isId
            ? 'Beat cepat & penuh adrenalin untuk menjaga ritme olahragamu.'
            : 'High-tempo adrenaline tracks to power through your workout.',
      );
    }

    if (lower.contains('fokus') ||
        lower.contains('belajar') ||
        lower.contains('kerja') ||
        lower.contains('lofi') ||
        lower.contains('study') ||
        lower.contains('focus')) {
      return (
        isId ? 'Fokus & Lo-Fi Kerja' : 'Deep Focus & Lo-Fi Flow',
        ['lofi chill beats study focus', 'calm instrumental piano acoustic'],
        isId
            ? 'Alunan tenang dan stabil supaya tetap produktif.'
            : 'Calm, steady soundscapes designed for deep concentration.',
      );
    }

    if (lower.contains('tidur') ||
        lower.contains('sleep') ||
        lower.contains('santai') ||
        lower.contains('chill') ||
        lower.contains('malam') ||
        lower.contains('hujan') ||
        lower.contains('kopi') ||
        lower.contains('senja') ||
        lower.contains('capek') ||
        lower.contains('pusing')) {
      return (
        isId ? 'Santai Malam & Senja' : 'Late Night Chill Vibes',
        isId
            ? ['lagu santai malam akustik', 'chill r&b indie relax']
            : ['chill late night r&b acoustic', 'relaxing indie vibes'],
        isId
            ? 'Nuansa santai dan menenangkan untuk melepas lelah.'
            : 'Laid-back tracks tailored for winding down.',
      );
    }

    if (lower.contains('cinta') ||
        lower.contains('romantis') ||
        lower.contains('romance') ||
        lower.contains('love')) {
      return (
        isId ? 'Romansa & Jatuh Cinta' : 'Romantic Favorites',
        isId
            ? ['lagu romantis cinta indonesia', 'romantic love pop r&b']
            : ['romantic love songs r&b pop', 'sweet acoustic love ballads'],
        isId
            ? 'Deretan lagu romantis manis untuk momen spesial.'
            : 'Sweet, heartfelt love songs for warm moments.',
      );
    }

    if (lower.contains('jalan') ||
        lower.contains('mobil') ||
        lower.contains('road') ||
        lower.contains('drive') ||
        lower.contains('commute')) {
      return (
        isId ? 'Teman Perjalanan & Road Trip' : 'Road Trip & Night Drive',
        ['road trip sing along hits', 'night drive pop r&b chill'],
        isId
            ? 'Lagu asyik untuk dinyanyikan sepanjang perjalanan.'
            : 'Feel-good sing-along tracks built for the open road.',
      );
    }

    final cleaned = _cleanCommandNoise(prompt);
    final pretty = cleaned.isNotEmpty
        ? _titleCase(cleaned.length > 32 ? cleaned.substring(0, 32) : cleaned)
        : (isId ? 'Mix Spesial Neodym AI' : 'Neodym AI Custom Mix');
    final qBase = cleaned.isNotEmpty ? cleaned : 'top music hits';
    return (
      isId ? 'Mix $pretty' : '$pretty Mix',
      ['$qBase songs', '$qBase similar hits'],
      isId
          ? 'Diracik khusus sesuai topik "$pretty".'
          : 'Custom-tailored around "$pretty".',
    );
  }

  String _cleanCommandNoise(String input) {
    var s = input;
    const patterns = <String>[
      r'\b(tolong|coba|dong|yuk|bisa|apakah|aku|saya|gue|gw|lu|kamu)\b',
      r'\b(bikinin|buatkan|buatin|bikin|buat|cariin|carikan|cari|carilah|rekomendasiin|rekomendasikan)\b',
      r'\b(playlist|daftar putar|contoh|example|create|make|build|find|search|generate)\b',
      r'\b(tentang|info|jelaskan|ceritakan|makna|arti|siapa|penyanyi|lagu|artis|musik)\b',
      r'\b(tell me about|what is|who sings|meaning of|about|songs?|tracks?|music|for|me|a|an|the|please)\b',
      r'\b(untuk|buat|yang|dari|di|dan|dengan|terbaru|dong|ya|nih)\b',
      r'\b\d{1,2}\b',
    ];
    for (final p in patterns) {
      s = s.replaceAll(RegExp(p, caseSensitive: false), ' ');
    }
    return s
        .replaceAll(RegExp(r'[^\w\s&\-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _titleCase(String s) {
    return s
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  bool _looksIndonesian(String text) {
    final lower = text.toLowerCase();
    return lower.contains(' adalah ') ||
        lower.contains(' merupakan ') ||
        lower.contains(' penyanyi ') ||
        lower.contains(' lagu ');
  }

  String _buildSystemInstruction({
    required bool isId,
    required NeodymTrack? activeTrack,
  }) {
    final nowPlayingCtx = activeTrack != null
        ? 'Currently playing track: "${activeTrack.title}" by "${activeTrack.artist}" (Album: "${activeTrack.album}").'
        : 'No track is currently playing.';
    final langName = isId ? 'Indonesian' : 'English';
    return 'You are Neodym AI, a smart, warm, concise assistant inside the Neodym music app. '
        'Answer user questions directly, accurately, and naturally in $langName. '
        'Return valid JSON matching this schema (no markdown fences): '
        '{"intent":"chat_only"|"song_info"|"create_playlist"|"viral_playlists",'
        '"reply":"direct, helpful, natural answer in $langName",'
        '"playlistTitle":"short title ONLY when intent is create_playlist",'
        '"queries":["2-3 clean music search queries ONLY when intent is create_playlist"],'
        '"songQuery":"song/artist search query ONLY when intent is song_info",'
        '"viralQuery":"viral playlist query ONLY when intent is viral_playlists"}. '
        'IMPORTANT: Use intent="chat_only" for greetings (like "hai"/"hello"), casual conversation, general questions, music theory/EQ questions, or anything that does NOT ask to fetch songs or playlists. '
        '$nowPlayingCtx';
  }

  _AiPlan? _parseAiPlanFromRawText(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;

    var cleaned = trimmed
        .replaceAll(RegExp(r'^```(?:json)?\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\s*```$', multiLine: true), '')
        .trim();

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start != -1 && end > start) {
      try {
        final candidate = cleaned.substring(start, end + 1);
        final parsed = jsonDecode(candidate);
        if (parsed is Map<String, dynamic>) {
          final queriesRaw = parsed['queries'];
          final queries = <String>[
            if (queriesRaw is List)
              for (final q in queriesRaw)
                if (q != null && q.toString().trim().isNotEmpty)
                  q.toString().trim(),
          ];
          final intent = parsed['intent']?.toString().trim() ?? 'chat_only';
          final reply = parsed['reply']?.toString().trim() ?? '';
          return _AiPlan(
            intent: intent,
            reply: reply,
            playlistTitle: parsed['playlistTitle']?.toString().trim() ?? '',
            queries: queries,
            songQuery: parsed['songQuery']?.toString().trim() ?? '',
            viralQuery: parsed['viralQuery']?.toString().trim() ?? '',
          );
        }
      } catch (_) {}
    }

    // If the LLM responded in plain natural text instead of JSON, never discard it!
    return _AiPlan(intent: 'chat_only', reply: cleaned);
  }

  String _formatHttpError(int statusCode, String body, bool isId) {
    final lowerBody = body.toLowerCase();
    if (statusCode == 401 ||
        statusCode == 403 ||
        lowerBody.contains('api_key_invalid') ||
        lowerBody.contains('invalid_api_key') ||
        lowerBody.contains('incorrect api key') ||
        lowerBody.contains('authentication_error')) {
      return isId
          ? 'API Key tidak valid atau ditolak (HTTP $statusCode)'
          : 'Invalid or unauthorized API key (HTTP $statusCode)';
    }
    if (statusCode == 429 ||
        lowerBody.contains('quota') ||
        lowerBody.contains('rate_limit') ||
        lowerBody.contains('insufficient_quota') ||
        lowerBody.contains('credit balance')) {
      return isId
          ? 'Kuota/saldo API habis atau terkena batas limit (HTTP $statusCode)'
          : 'API quota/credits exceeded or rate limited (HTTP $statusCode)';
    }
    if (statusCode == 404) {
      return isId
          ? 'Model AI tidak tersedia untuk kunci ini (HTTP 404)'
          : 'AI model unavailable for this key (HTTP 404)';
    }
    return isId ? 'Server AI error (HTTP $statusCode)' : 'AI server error (HTTP $statusCode)';
  }

  Future<_ExternalAiCallOutcome> _callExternalAiProvider({
    required AiProviderType provider,
    required String apiKey,
    required String customModel,
    required String prompt,
    required bool isId,
    required NeodymTrack? activeTrack,
    required List<AiAssistantMessage> history,
    http.Client? httpClient,
  }) async {
    final ownsClient = httpClient == null;
    final client = httpClient ?? http.Client();
    final sysInstruction = _buildSystemInstruction(
      isId: isId,
      activeTrack: activeTrack,
    );
    final recentTurns = history
        .where((m) => !m.id.startsWith('welcome_') && m.text.trim().isNotEmpty)
        .toList();
    final trimmedHistory = recentTurns.length > 6
        ? recentTurns.sublist(recentTurns.length - 6)
        : recentTurns;

    try {
      switch (provider) {
        case AiProviderType.freeBuiltIn:
          return const _ExternalAiCallOutcome();
        case AiProviderType.gemini:
          return await _callGemini(
            client: client,
            apiKey: apiKey,
            customModel: customModel,
            sysInstruction: sysInstruction,
            history: trimmedHistory,
            prompt: prompt,
            isId: isId,
          );
        case AiProviderType.openai:
          return await _callOpenAiCompatible(
            client: client,
            endpoint: 'https://api.openai.com/v1/chat/completions',
            apiKey: apiKey,
            models: [
              if (customModel.isNotEmpty) customModel,
              'gpt-4o-mini',
              'gpt-4o',
            ],
            sysInstruction: sysInstruction,
            history: trimmedHistory,
            prompt: prompt,
            isId: isId,
          );
        case AiProviderType.deepseek:
          return await _callOpenAiCompatible(
            client: client,
            endpoint: 'https://api.deepseek.com/chat/completions',
            apiKey: apiKey,
            models: [
              if (customModel.isNotEmpty) customModel,
              'deepseek-chat',
            ],
            sysInstruction: sysInstruction,
            history: trimmedHistory,
            prompt: prompt,
            isId: isId,
          );
        case AiProviderType.claude:
          return await _callClaude(
            client: client,
            apiKey: apiKey,
            customModel: customModel,
            sysInstruction: sysInstruction,
            history: trimmedHistory,
            prompt: prompt,
            isId: isId,
          );
      }
    } catch (_) {
      return _ExternalAiCallOutcome(
        errorMessage: isId
            ? 'Koneksi ke server AI timeout atau terputus'
            : 'Connection to AI server timed out or failed',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<_ExternalAiCallOutcome> _callGemini({
    required http.Client client,
    required String apiKey,
    required String customModel,
    required String sysInstruction,
    required List<AiAssistantMessage> history,
    required String prompt,
    required bool isId,
  }) async {
    final models = <String>{
      if (customModel.isNotEmpty) customModel,
      'gemini-2.5-flash',
      'gemini-2.0-flash',
      'gemini-2.0-flash-lite',
      'gemini-1.5-flash',
    };
    final contents = <Map<String, dynamic>>[
      for (final msg in history)
        {
          'role': msg.isUser ? 'user' : 'model',
          'parts': [
            {'text': msg.text},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': prompt},
        ],
      },
    ];

    String? lastError;
    for (final model in models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=${Uri.encodeQueryComponent(apiKey)}',
        );
        final res = await client
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'systemInstruction': {
                  'parts': [
                    {'text': sysInstruction},
                  ],
                },
                'contents': contents,
                'generationConfig': {'temperature': 0.5},
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final rawText =
              decoded?['candidates']?[0]?['content']?['parts']?[0]?['text']
                  ?.toString()
                  .trim() ??
              '';
          final plan = _parseAiPlanFromRawText(rawText);
          if (plan != null) {
            return _ExternalAiCallOutcome(plan: plan, usedModel: model);
          }
          continue;
        }

        final bodyStr = utf8.decode(res.bodyBytes, allowMalformed: true);
        lastError = _formatHttpError(res.statusCode, bodyStr, isId);
        // If API key itself is invalid, stop immediately instead of retrying other models
        if (res.statusCode == 401 ||
            res.statusCode == 403 ||
            (res.statusCode == 400 &&
                bodyStr.toLowerCase().contains('api_key_invalid'))) {
          break;
        }
      } catch (_) {
        lastError ??= isId
            ? 'Gagal menghubungi server Gemini'
            : 'Failed to reach Gemini servers';
      }
    }
    return _ExternalAiCallOutcome(errorMessage: lastError);
  }

  Future<_ExternalAiCallOutcome> _callOpenAiCompatible({
    required http.Client client,
    required String endpoint,
    required String apiKey,
    required List<String> models,
    required String sysInstruction,
    required List<AiAssistantMessage> history,
    required String prompt,
    required bool isId,
  }) async {
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': sysInstruction},
      for (final msg in history)
        {'role': msg.isUser ? 'user' : 'assistant', 'content': msg.text},
      {'role': 'user', 'content': prompt},
    ];

    String? lastError;
    for (final model in models.toSet()) {
      try {
        final res = await client
            .post(
              Uri.parse(endpoint),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $apiKey',
              },
              body: jsonEncode({
                'model': model,
                'temperature': 0.5,
                'messages': messages,
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final rawText =
              decoded?['choices']?[0]?['message']?['content']
                  ?.toString()
                  .trim() ??
              '';
          final plan = _parseAiPlanFromRawText(rawText);
          if (plan != null) {
            return _ExternalAiCallOutcome(plan: plan, usedModel: model);
          }
          continue;
        }

        final bodyStr = utf8.decode(res.bodyBytes, allowMalformed: true);
        lastError = _formatHttpError(res.statusCode, bodyStr, isId);
        if (res.statusCode == 401 || res.statusCode == 403) {
          break;
        }
      } catch (_) {
        lastError ??= isId
            ? 'Gagal menghubungi server AI'
            : 'Failed to reach AI server';
      }
    }
    return _ExternalAiCallOutcome(errorMessage: lastError);
  }

  Future<_ExternalAiCallOutcome> _callClaude({
    required http.Client client,
    required String apiKey,
    required String customModel,
    required String sysInstruction,
    required List<AiAssistantMessage> history,
    required String prompt,
    required bool isId,
  }) async {
    final models = <String>{
      if (customModel.isNotEmpty) customModel,
      'claude-3-5-haiku-latest',
      'claude-3-7-sonnet-latest',
      'claude-3-haiku-20240307',
    };
    final messages = <Map<String, String>>[
      for (final msg in history)
        {'role': msg.isUser ? 'user' : 'assistant', 'content': msg.text},
      {'role': 'user', 'content': prompt},
    ];

    String? lastError;
    for (final model in models) {
      try {
        final res = await client
            .post(
              Uri.parse('https://api.anthropic.com/v1/messages'),
              headers: {
                'Content-Type': 'application/json',
                'x-api-key': apiKey,
                'anthropic-version': '2023-06-01',
              },
              body: jsonEncode({
                'model': model,
                'max_tokens': 800,
                'temperature': 0.5,
                'system': sysInstruction,
                'messages': messages,
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final content = decoded?['content'];
          if (content is List && content.isNotEmpty) {
            final rawText = content.first?['text']?.toString().trim() ?? '';
            final plan = _parseAiPlanFromRawText(rawText);
            if (plan != null) {
              return _ExternalAiCallOutcome(plan: plan, usedModel: model);
            }
          }
          continue;
        }

        final bodyStr = utf8.decode(res.bodyBytes, allowMalformed: true);
        lastError = _formatHttpError(res.statusCode, bodyStr, isId);
        if (res.statusCode == 401 || res.statusCode == 403) {
          break;
        }
      } catch (_) {
        lastError ??= isId
            ? 'Gagal menghubungi server Claude'
            : 'Failed to reach Claude servers';
      }
    }
    return _ExternalAiCallOutcome(errorMessage: lastError);
  }
}
