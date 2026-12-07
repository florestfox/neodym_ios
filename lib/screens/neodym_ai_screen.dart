import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/models/online_catalog_models.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/screens/artist_detail_screen.dart';
import 'package:neodym/screens/collection_detail_screen.dart';
import 'package:neodym/screens/online_collection_screen.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/neodym_ai_service.dart';
import 'package:neodym/services/player_preferences_service.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/widgets/artwork_box.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// Interactive **Neodym AI** music assistant screen:
/// - Ask anything about songs, artists, lyrics, or the currently playing track
/// - Generate custom & example playable playlists (1-tap Save to Library / Play / Shuffle)
/// - Discover real viral & community playlists (browse, play, or copy to Library)
/// - Works 100% free out of the box, with optional Gemini 2.0 Flash API key upgrade.
class NeodymAiScreen extends StatefulWidget {
  const NeodymAiScreen({super.key, required this.controller});

  final NeodymController controller;

  @override
  State<NeodymAiScreen> createState() => _NeodymAiScreenState();
}

class _NeodymAiScreenState extends State<NeodymAiScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();

  final List<AiAssistantMessage> _messages = <AiAssistantMessage>[];
  final Set<String> _savingDraftIds = <String>{};
  final Set<String> _savingViralIds = <String>{};
  final Map<String, String> _savedViralPlaylistIds = <String, String>{};

  bool _initialized = false;
  bool _isSending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _resetConversation(notify: false);
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  bool get _isId => Localizations.localeOf(context).languageCode == 'id';

  void _resetConversation({bool notify = true}) {
    final isId = _isId;
    final greeting = AiAssistantMessage(
      id: 'welcome_${DateTime.now().microsecondsSinceEpoch}',
      isUser: false,
      text: isId
          ? 'Halo! Aku Neodym AI, asisten musik pintarmu. Tanyakan tentang lagu atau artis favoritmu, minta aku buatkan playlist kustom/contoh playlist, atau cari playlist viral terbaru—semuanya bisa langsung diputar dan disimpan ke Pustaka!'
          : 'Hi! I am Neodym AI, your smart music assistant. Ask me about any song or artist, let me build custom or example playlists for you, or find trending viral playlists—ready to play and save straight to your Library!',
      kind: AiResponseKind.generalMusic,
      followUpChips: isId
          ? const [
              '✨ Buatkan contoh playlist santai malam',
              '🔥 Cari playlist viral terbaru',
              '🎵 Info lagu yang sedang diputar',
              '💔 Bikinin playlist lagu galau 12 lagu',
              '⚡ Bikinin playlist semangat olahraga',
            ]
          : const [
              '✨ Create an example chill night playlist',
              '🔥 Find viral playlists',
              '🎵 About current playing song',
              '💔 Make a sad acoustic playlist',
              '⚡ Make an upbeat workout playlist',
            ],
    );
    if (notify) {
      setState(() {
        _messages
          ..clear()
          ..add(greeting);
        _savingDraftIds.clear();
        _savingViralIds.clear();
        _savedViralPlaylistIds.clear();
      });
    } else {
      _messages
        ..clear()
        ..add(greeting);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final settled = _scrollController.position.maxScrollExtent;
        if ((settled - _scrollController.offset).abs() > 1.0) {
          _scrollController.animateTo(
            settled,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
          );
        }
      });
    });
  }

  Future<void> _sendPrompt(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;
    final isId = _isId;

    _inputController.clear();
    _inputFocusNode.unfocus();

    final priorHistory = List<AiAssistantMessage>.from(_messages);
    setState(() {
      _messages.add(
        AiAssistantMessage(
          id: 'user_${DateTime.now().microsecondsSinceEpoch}',
          isUser: true,
          text: text,
        ),
      );
      _isSending = true;
    });
    _scrollToBottom();

    try {
      final reply = await NeodymAiService.instance.sendPrompt(
        text,
        controller: widget.controller,
        isId: isId,
        history: priorHistory,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(reply);
        _isSending = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          AiAssistantMessage(
            id: 'err_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text: isId
                ? 'Maaf, Neodym AI mengalami gangguan sementara. Coba kirim permintaanmu sekali lagi ya!'
                : 'Sorry, Neodym AI hit a temporary hiccup. Please try your request again!',
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
    }
  }

  void _showAiSnack(String message, {SnackBarAction? action}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 108),
        duration: const Duration(seconds: 3),
        content: Text(message),
        action: action,
      ),
    );
  }

  Future<void> _playTracks(
    List<NeodymTrack> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
    String? sourceName,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = context.l10n;
    final ok = await widget.controller.playTracks(
      tracks,
      initialIndex: initialIndex,
      shuffle: shuffle,
      sourceName: sourceName,
    );
    if (!mounted) return;
    if (!ok) {
      _showAiSnack(l10n.streamFailedSnack);
    }
  }

  Future<void> _savePlaylistDraft(int messageIndex) async {
    final message = _messages[messageIndex];
    final draft = message.playlistDraft;
    if (draft == null || draft.tracks.isEmpty) return;

    if (message.savedPlaylistId != null) {
      _openLibraryPlaylist(message.savedPlaylistId!);
      return;
    }
    if (_savingDraftIds.contains(message.id)) return;

    setState(() => _savingDraftIds.add(message.id));
    try {
      final created = await widget.controller.createPlaylist(
        draft.title,
        initial: draft.tracks,
      );
      if (!mounted) return;
      final isId = _isId;
      setState(() {
        _savingDraftIds.remove(message.id);
        if (messageIndex < _messages.length &&
            _messages[messageIndex].id == message.id) {
          _messages[messageIndex] = _messages[messageIndex].copyWith(
            savedPlaylistId: created.id,
          );
        }
      });
      _showAiSnack(
        isId
            ? 'Playlist "${created.name}" disimpan ke Pustaka (${draft.tracks.length} lagu)'
            : 'Playlist "${created.name}" saved to Library (${draft.tracks.length} tracks)',
        action: SnackBarAction(
          label: isId ? 'Buka' : 'Open',
          onPressed: () => _openLibraryPlaylist(created.id),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _savingDraftIds.remove(message.id));
    }
  }

  Future<void> _saveViralPlaylist(OnlineCatalogItem item) async {
    final existingId = _savedViralPlaylistIds[item.id];
    if (existingId != null) {
      _openLibraryPlaylist(existingId);
      return;
    }
    if (_savingViralIds.contains(item.id)) return;

    setState(() => _savingViralIds.add(item.id));
    final isId = _isId;
    try {
      final detail = await widget.controller.onlineMusicService
          .fetchOnlineCollection(
            browseId: item.id,
            playlistId: item.playlistId,
            fallbackTitle: item.title,
            fallbackArtist: item.artistName,
            fallbackArtworkUrl: item.artworkUrl,
            kind: item.kind,
          );
      if (!mounted) return;
      if (detail.tracks.isEmpty) {
        setState(() => _savingViralIds.remove(item.id));
        _showAiSnack(
          isId
              ? 'Daftar lagu playlist belum tersedia saat ini.'
              : 'Playlist tracks are currently unavailable.',
        );
        return;
      }
      final created = await widget.controller.createPlaylist(
        detail.title.trim().isNotEmpty ? detail.title.trim() : item.title,
        initial: detail.tracks,
      );
      if (!mounted) return;
      setState(() {
        _savingViralIds.remove(item.id);
        _savedViralPlaylistIds[item.id] = created.id;
      });
      _showAiSnack(
        isId
            ? 'Salinan "${created.name}" disimpan ke Pustaka (${detail.tracks.length} lagu)'
            : 'Saved "${created.name}" to Library (${detail.tracks.length} tracks)',
        action: SnackBarAction(
          label: isId ? 'Buka' : 'Open',
          onPressed: () => _openLibraryPlaylist(created.id),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _savingViralIds.remove(item.id));
    }
  }

  Future<void> _playViralPlaylist(OnlineCatalogItem item) async {
    final l10n = context.l10n;
    final ok = await widget.controller.playOnlineCatalogItem(item);
    if (!mounted) return;
    if (!ok) {
      _showAiSnack(l10n.streamFailedSnack);
    }
  }

  void _openLibraryPlaylist(String playlistId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionDetailScreen.playlist(
          controller: widget.controller,
          playlistId: playlistId,
        ),
      ),
    );
  }

  Future<void> _openAiProviderDialog() async {
    final palette = NeodymThemeScope.paletteOf(context);
    final prefs = widget.controller.playerPrefs;
    final isId = _isId;

    var selectedProvider = prefs.aiProvider;
    final keyController = TextEditingController(
      text: prefs.apiKeyForProvider(selectedProvider),
    );
    final modelController = TextEditingController(text: prefs.aiCustomModel);
    var obscureKey = true;
    var testing = false;
    String? testStatusMsg;
    bool? testStatusOk;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isFree = selectedProvider == AiProviderType.freeBuiltIn;
            return AlertDialog(
              backgroundColor: palette.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: palette.borderSubtle),
              ),
              title: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: palette.primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isId ? 'Pengaturan Mesin AI' : 'AI Engine Settings',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isId
                          ? 'Pilih mesin AI favoritmu (Gratis tanpa kunci, atau pakai API Key Gemini, ChatGPT, Claude, maupun DeepSeek):'
                          : 'Choose your AI engine (Free built-in, or bring your own Gemini, ChatGPT, Claude, or DeepSeek API key):',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12.2,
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
                            selected: selectedProvider == p,
                            onSelected: (_) {
                              setDialogState(() {
                                selectedProvider = p;
                                keyController.text = prefs.apiKeyForProvider(p);
                                testStatusMsg = null;
                                testStatusOk = null;
                              });
                            },
                          ),
                      ],
                    ),
                    if (!isFree) ...[
                      const SizedBox(height: 12),
                      Text(
                        '${selectedProvider.localizedLabel(isId: isId)} API Key',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: keyController,
                        obscureText: obscureKey,
                        style: TextStyle(color: palette.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: selectedProvider.apiKeyHint,
                          hintStyle: TextStyle(color: palette.textMuted),
                          filled: true,
                          fillColor: palette.backgroundMid.withValues(alpha: 0.7),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          suffixIcon: IconButton(
                            tooltip: obscureKey
                                ? (isId ? 'Tampilkan' : 'Show')
                                : (isId ? 'Sembunyikan' : 'Hide'),
                            onPressed: () =>
                                setDialogState(() => obscureKey = !obscureKey),
                            icon: Icon(
                              obscureKey
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.borderSubtle),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.borderSubtle),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.primary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: modelController,
                        style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
                        decoration: InputDecoration(
                          labelText: isId
                              ? 'Model Kustom (Opsional)'
                              : 'Custom Model (Optional)',
                          labelStyle: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                          hintText: selectedProvider.defaultModelHint,
                          hintStyle: TextStyle(color: palette.textMuted),
                          filled: true,
                          fillColor: palette.backgroundMid.withValues(alpha: 0.55),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.borderSubtle),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.borderSubtle),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: testing
                                ? null
                                : () async {
                                    setDialogState(() {
                                      testing = true;
                                      testStatusMsg = null;
                                    });
                                    final res = await NeodymAiService.instance
                                        .testProviderConnection(
                                          provider: selectedProvider,
                                          apiKey: keyController.text.trim(),
                                          customModel: modelController.text.trim(),
                                          isId: isId,
                                        );
                                    if (!ctx.mounted) return;
                                    setDialogState(() {
                                      testing = false;
                                      testStatusOk = res.ok;
                                      testStatusMsg = res.message;
                                    });
                                  },
                            icon: testing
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
                              style: TextStyle(
                                color: palette.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (keyController.text.trim().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            TextButton(
                              onPressed: () {
                                setDialogState(() {
                                  keyController.clear();
                                  testStatusMsg = null;
                                  testStatusOk = null;
                                });
                              },
                              child: Text(
                                isId ? 'Hapus' : 'Clear',
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (testStatusMsg != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          testStatusMsg!,
                          style: TextStyle(
                            color: testStatusOk == true
                                ? const Color(0xFF22C55E)
                                : const Color(0xFFEF4444),
                            fontSize: 11.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(
                    isId ? 'Batal' : 'Cancel',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                  ),
                  onPressed: () async {
                    await prefs.setAiProvider(selectedProvider);
                    if (!isFree) {
                      await prefs.setApiKeyForProvider(
                        selectedProvider,
                        keyController.text.trim(),
                      );
                      await prefs.setAiCustomModel(modelController.text.trim());
                    }
                    if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                  },
                  child: Text(isId ? 'Simpan' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
    keyController.dispose();
    modelController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final isId = _isId;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: palette.surface.withValues(alpha: 0.94),
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.backTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        titleSpacing: 0,
        title: ListenableBuilder(
          listenable: widget.controller.playerPrefs,
          builder: (context, _) {
            final prefs = widget.controller.playerPrefs;
            final activeExternal = prefs.hasActiveExternalAi;
            final providerLabel = prefs.aiProvider.localizedLabel(isId: isId);
            return Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.asset(
                    'assets/images/neodym.png',
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Neodym AI',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: palette.primary,
                          ),
                        ],
                      ),
                      Text(
                        activeExternal
                            ? '$providerLabel • ${isId ? 'Aktif' : 'Active'}'
                            : (isId
                                  ? 'Neodym Smart • Gratis'
                                  : 'Neodym Smart • Free'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: activeExternal
                              ? palette.primary
                              : palette.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            tooltip: isId ? 'Pilih AI & API Key' : 'AI Provider & API Key',
            onPressed: _openAiProviderDialog,
            icon: Icon(
              Icons.vpn_key_outlined,
              color: palette.textSecondary,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: isId ? 'Percakapan baru' : 'New chat',
            onPressed: _isSending ? null : () => _resetConversation(),
            icon: Icon(
              Icons.refresh_rounded,
              color: palette.textSecondary,
              size: 21,
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: Column(
          children: [
            // Live Now-Playing quick prompt banner
            StreamBuilder<NeodymTrack?>(
              stream: widget.controller.audioHandler.currentTrackStream,
              initialData: widget.controller.audioHandler.currentTrack,
              builder: (context, snapshot) {
                final track = snapshot.data;
                if (track == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                  child: LiquidGlassContainer(
                    borderRadius: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    onTap: () => _sendPrompt(
                      isId
                          ? 'Info lagu yang sedang diputar'
                          : 'About current playing song',
                    ),
                    child: Row(
                      children: [
                        NeodymArtwork(
                          id: track.id,
                          artworkUrl: track.artworkUrl,
                          localArtworkPath: track.localArtworkPath,
                          size: 32,
                          borderRadius: 8,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isId
                                    ? 'Tanya lagu yang sedang diputar:'
                                    : 'Ask about now playing:',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${track.title} • ${track.artist}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: palette.textSecondary,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // Chat message stream
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
                itemCount: _messages.length + (_isSending ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_isSending && index == _messages.length) {
                    return _buildThinkingBubble(palette, isId);
                  }
                  return _buildMessageItem(index, _messages[index], palette, isId);
                },
              ),
            ),

            // Quick shortcuts + composer
            _buildComposer(palette, isId),
          ],
        ),
      ),
    );
  }

  Widget _buildThinkingBubble(NeodymPalette palette, bool isId) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12, right: 40),
        child: LiquidGlassContainer(
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  isId
                      ? 'Neodym AI sedang meracik musik...'
                      : 'Neodym AI is curating music...',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageItem(
    int index,
    AiAssistantMessage message,
    NeodymPalette palette,
    bool isId,
  ) {
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.only(bottom: 12, left: 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(palette.geometry.fabRadius.clamp(8.0, 20.0)),
              topRight: Radius.circular(palette.geometry.fabRadius.clamp(8.0, 20.0)),
              bottomLeft: Radius.circular(palette.geometry.fabRadius.clamp(8.0, 20.0)),
              bottomRight: const Radius.circular(4),
            ),
          ),
          child: Text(
            message.text,
            style: TextStyle(
              color: palette.onPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.38,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AI text bubble
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(top: 2, right: 8),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 14,
                  color: palette.primary,
                ),
              ),
              Expanded(
                child: LiquidGlassContainer(
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  child: Text(
                    message.text,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 13.2,
                      height: 1.44,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Featured song / artist card
          if (message.featuredTrack != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: _buildFeaturedSongCard(
                message.featuredTrack!,
                message.artistProfile,
                palette,
                isId,
              ),
            ),
          ],

          // Generated playable playlist draft card
          if (message.playlistDraft != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: _buildPlaylistDraftCard(
                index,
                message,
                message.playlistDraft!,
                palette,
                isId,
              ),
            ),
          ],

          // Viral & community playlists carousel
          if (message.viralPlaylists.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: _buildViralPlaylistsStrip(
                message.viralPlaylists,
                palette,
                isId,
              ),
            ),
          ],

          // Follow-up suggestion chips
          if (message.followUpChips.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final chip in message.followUpChips)
                    InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: _isSending ? null : () => _sendPrompt(chip),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: palette.primary.withValues(alpha: 0.34),
                          ),
                        ),
                        child: Text(
                          chip,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFeaturedSongCard(
    NeodymTrack track,
    OnlineArtistProfile? artistProfile,
    NeodymPalette palette,
    bool isId,
  ) {
    return LiquidGlassContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(10),
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NeodymArtwork(
                id: track.id,
                artworkUrl: track.artworkUrl,
                localArtworkPath: track.localArtworkPath,
                size: 48,
                borderRadius: 10,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _CompactActionButton(
                icon: Icons.play_arrow_rounded,
                label: isId ? 'Putar' : 'Play',
                filled: true,
                palette: palette,
                onTap: () => _playTracks([track], sourceName: 'Neodym AI'),
              ),
              _CompactActionButton(
                icon: Icons.person_outline_rounded,
                label: isId ? 'Artis' : 'Artist',
                filled: false,
                palette: palette,
                onTap: () => ArtistDetailScreen.open(
                  context,
                  controller: widget.controller,
                  artistName: artistProfile?.name ?? track.artist,
                  browseId: artistProfile?.browseId,
                  initialAvatarUrl: artistProfile?.avatarUrl ?? track.artworkUrl,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistDraftCard(
    int messageIndex,
    AiAssistantMessage message,
    AiPlaylistDraft draft,
    NeodymPalette palette,
    bool isId,
  ) {
    final isSaved = message.savedPlaylistId != null;
    final isSaving = _savingDraftIds.contains(message.id);
    final previewTracks = draft.tracks.take(5).toList(growable: false);

    return LiquidGlassContainer(
      borderRadius: 18,
      padding: const EdgeInsets.all(12),
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _PlaylistMosaicThumb(tracks: draft.tracks, size: 54),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isId
                          ? '${draft.tracks.length} lagu • Siap diputar & disimpan'
                          : '${draft.tracks.length} tracks • Ready to play & save',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Track preview list (top 5)
          for (var i = 0; i < previewTracks.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _playTracks(
                draft.tracks,
                initialIndex: i,
                sourceName: draft.title,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: palette.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    NeodymArtwork(
                      id: previewTracks[i].id,
                      artworkUrl: previewTracks[i].artworkUrl,
                      localArtworkPath: previewTracks[i].localArtworkPath,
                      size: 34,
                      borderRadius: 7,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            previewTracks[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            previewTracks[i].artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.play_circle_outline_rounded,
                      size: 18,
                      color: palette.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          if (draft.tracks.length > 5)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 20),
              child: Text(
                isId
                    ? '+${draft.tracks.length - 5} lagu lainnya'
                    : '+${draft.tracks.length - 5} more tracks',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _CompactActionButton(
                icon: Icons.play_arrow_rounded,
                label: isId ? 'Putar Semua' : 'Play All',
                filled: true,
                palette: palette,
                onTap: () => _playTracks(draft.tracks, sourceName: draft.title),
              ),
              _CompactActionButton(
                icon: Icons.shuffle_rounded,
                label: isId ? 'Acak' : 'Shuffle',
                filled: false,
                palette: palette,
                onTap: () => _playTracks(
                  draft.tracks,
                  shuffle: true,
                  sourceName: draft.title,
                ),
              ),
              _CompactActionButton(
                icon: isSaved
                    ? Icons.library_music_rounded
                    : (isSaving
                          ? Icons.hourglass_top_rounded
                          : Icons.playlist_add_rounded),
                label: isSaved
                    ? (isId ? 'Buka di Pustaka' : 'Open in Library')
                    : (isId ? 'Simpan Playlist' : 'Save Playlist'),
                filled: false,
                accentOutline: true,
                palette: palette,
                onTap: isSaving ? null : () => _savePlaylistDraft(messageIndex),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildViralPlaylistsStrip(
    List<OnlineCatalogItem> playlists,
    NeodymPalette palette,
    bool isId,
  ) {
    return SizedBox(
      height: 224,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: playlists.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = playlists[index];
          final isSaving = _savingViralIds.contains(item.id);
          final isSaved = _savedViralPlaylistIds.containsKey(item.id);
          return SizedBox(
            width: 152,
            child: LiquidGlassContainer(
              borderRadius: 16,
              padding: const EdgeInsets.all(8),
              onTap: () => OnlineCollectionScreen.open(
                context,
                controller: widget.controller,
                item: item,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: NeodymArtwork(
                      id: item.id.hashCode.abs(),
                      artworkUrl: item.artworkUrl,
                      size: 112,
                      borderRadius: 11,
                      icon: Icons.queue_music_rounded,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    item.subtitle.isNotEmpty
                        ? item.subtitle
                        : (item.artistName ?? 'YouTube Music'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 10.5,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _playViralPlaylist(item),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: palette.primary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            size: 17,
                            color: palette.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: isSaving ? null : () => _saveViralPlaylist(item),
                          child: Container(
                            height: 28,
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            decoration: BoxDecoration(
                              color: isSaved
                                  ? palette.primary.withValues(alpha: 0.18)
                                  : palette.surface.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSaved
                                    ? palette.primary
                                    : palette.borderSubtle,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isSaved
                                  ? (isId ? 'Tersimpan' : 'Saved')
                                  : (isSaving
                                        ? '...'
                                        : (isId ? '+ Simpan' : '+ Save')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSaved
                                    ? palette.primary
                                    : palette.textPrimary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildComposer(NeodymPalette palette, bool isId) {
    final quickPrompts = isId
        ? const [
            ('✨ Contoh Playlist', 'Buatkan contoh playlist santai malam'),
            ('🔥 Playlist Viral', 'Cari playlist viral terbaru'),
            ('🎵 Lagu Ini', 'Info lagu yang sedang diputar'),
            ('💔 Lagu Galau', 'Bikinin playlist lagu galau 12 lagu'),
          ]
        : const [
            ('✨ Example Mix', 'Create an example chill night playlist'),
            ('🔥 Viral Lists', 'Find viral playlists'),
            ('🎵 This Song', 'About current playing song'),
            ('💔 Sad Mix', 'Make a sad acoustic playlist'),
          ];

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        decoration: BoxDecoration(
          color: palette.surface.withValues(alpha: 0.92),
          border: Border(top: BorderSide(color: palette.borderSubtle, width: 0.8)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: quickPrompts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final entry = quickPrompts[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: _isSending ? null : () => _sendPrompt(entry.$2),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.backgroundMid.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: palette.borderSubtle),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        entry.$1,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            LiquidGlassContainer(
              borderRadius: 22,
              padding: const EdgeInsets.only(left: 14, right: 6, top: 2, bottom: 2),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      focusNode: _inputFocusNode,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 3,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: isId
                            ? 'Tanya lagu, bikin playlist, atau cari viral...'
                            : 'Ask about a song, make a playlist, or find viral...',
                        hintStyle: TextStyle(
                          color: palette.textMuted,
                          fontSize: 13,
                        ),
                      ),
                      onSubmitted: _sendPrompt,
                    ),
                  ),
                  IconButton(
                    tooltip: isId ? 'Kirim' : 'Send',
                    onPressed: _isSending
                        ? null
                        : () => _sendPrompt(_inputController.text),
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _isSending
                            ? palette.surface
                            : palette.primary,
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Icon(
                        Icons.send_rounded,
                        size: 17,
                        color: _isSending
                            ? palette.textMuted
                            : palette.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactActionButton extends StatelessWidget {
  const _CompactActionButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.palette,
    required this.onTap,
    this.accentOutline = false,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final bool accentOutline;
  final NeodymPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = filled
        ? palette.primary
        : (accentOutline
              ? palette.primary.withValues(alpha: 0.14)
              : palette.surface.withValues(alpha: 0.82));
    final fg = filled
        ? palette.onPrimary
        : (accentOutline ? palette.primary : palette.textPrimary);
    final border = filled
        ? Colors.transparent
        : (accentOutline ? palette.primary.withValues(alpha: 0.65) : palette.borderSubtle);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistMosaicThumb extends StatelessWidget {
  const _PlaylistMosaicThumb({required this.tracks, this.size = 54});

  final List<NeodymTrack> tracks;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) {
      return NeodymArtwork(
        id: 0,
        size: size,
        borderRadius: 12,
        icon: Icons.queue_music_rounded,
      );
    }
    if (tracks.length < 4) {
      final first = tracks.first;
      return NeodymArtwork(
        id: first.id,
        artworkUrl: first.artworkUrl,
        localArtworkPath: first.localArtworkPath,
        size: size,
        borderRadius: 12,
      );
    }
    final tile = size / 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                NeodymArtwork(
                  id: tracks[0].id,
                  artworkUrl: tracks[0].artworkUrl,
                  localArtworkPath: tracks[0].localArtworkPath,
                  size: tile,
                  borderRadius: 0,
                ),
                NeodymArtwork(
                  id: tracks[1].id,
                  artworkUrl: tracks[1].artworkUrl,
                  localArtworkPath: tracks[1].localArtworkPath,
                  size: tile,
                  borderRadius: 0,
                ),
              ],
            ),
            Row(
              children: [
                NeodymArtwork(
                  id: tracks[2].id,
                  artworkUrl: tracks[2].artworkUrl,
                  localArtworkPath: tracks[2].localArtworkPath,
                  size: tile,
                  borderRadius: 0,
                ),
                NeodymArtwork(
                  id: tracks[3].id,
                  artworkUrl: tracks[3].artworkUrl,
                  localArtworkPath: tracks[3].localArtworkPath,
                  size: tile,
                  borderRadius: 0,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
