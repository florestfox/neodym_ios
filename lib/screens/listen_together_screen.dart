import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/listen_together_service.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:neodym/theme/neodym_theme.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';

/// Main "Listen Together / Dengar Bersama" screen:
/// - Header with back button, group icon, title & localized subtitle
/// - Status & Connection card (Disconnected / Connected green dot, 6-char Host
///   Session Code with Copy button, wide pill Connect / Create Room / Leave Room)
/// - Identity & Session rounded input card (Username & Session Code)
/// - Bottom "Settings / Pengaturan" shortcut card opening [ListenTogetherSettingsScreen]
class ListenTogetherScreen extends StatefulWidget {
  const ListenTogetherScreen({
    super.key,
    required this.controller,
  });

  final NeodymController controller;

  @override
  State<ListenTogetherScreen> createState() => _ListenTogetherScreenState();
}

class _ListenTogetherScreenState extends State<ListenTogetherScreen> {
  late final TextEditingController _usernameController;
  late final TextEditingController _codeController;
  StreamSubscription<PendingJoinRequest>? _joinSub;
  StreamSubscription<PendingSongSuggestion>? _suggestSub;
  StreamSubscription<String>? _noticeSub;

  ListenTogetherService get _lt => widget.controller.listenTogetherService;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: _lt.username);
    _codeController = TextEditingController(
      text: _lt.isGuest ? _lt.sessionCode : '',
    );

    _joinSub = _lt.onJoinRequestPrompt.listen((req) {
      if (mounted) _showJoinApprovalDialog(req);
    });
    _suggestSub = _lt.onSongSuggestionPrompt.listen((suggestion) {
      if (mounted) _showSongSuggestionDialog(suggestion);
    });
    _noticeSub = _lt.onSessionNotice.listen((event) {
      if (event == 'rejected' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.ltJoinRejectedSnack)),
        );
      }
    });
  }

  @override
  void dispose() {
    _joinSub?.cancel();
    _suggestSub?.cancel();
    _noticeSub?.cancel();
    _usernameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _saveUsernameIfChanged() async {
    final name = _usernameController.text.trim();
    if (name.isNotEmpty && name != _lt.username) {
      await _lt.setUsername(name);
    }
  }

  Future<void> _handleConnectGuest() async {
    await _saveUsernameIfChanged();
    final code = _codeController.text.trim().toUpperCase();
    if (code.length != 6) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.ltInvalidCodeSnack)),
      );
      return;
    }
    final ok = await _lt.joinRoom(code);
    if (!mounted) return;
    if (!ok) {
      final detail = _lt.lastConnectionError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            detail != null && detail.isNotEmpty
                ? '${context.l10n.ltStatusDisconnected}: $detail'
                : context.l10n.ltStatusDisconnected,
          ),
        ),
      );
    }
  }

  Future<void> _handleCreateRoom() async {
    await _saveUsernameIfChanged();
    final ok = await _lt.createRoom();
    if (!mounted) return;
    if (!ok) {
      final detail = _lt.lastConnectionError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            detail != null && detail.isNotEmpty
                ? '${context.l10n.ltStatusDisconnected}: $detail'
                : context.l10n.ltStatusDisconnected,
          ),
        ),
      );
    }
  }

  void _showJoinApprovalDialog(PendingJoinRequest req) {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.ltJoinRequestDialogTitle),
          content: Text(l10n.ltJoinRequestDialogBody(req.username)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _lt.rejectJoinRequest(req, alsoBlock: true);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(l10n.ltUserBlockedSnack(req.username)),
                  ),
                );
              },
              child: Text(
                l10n.ltBlockUserAction,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _lt.rejectJoinRequest(req);
              },
              child: Text(l10n.ltRejectButton),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _lt.approveJoinRequest(req);
              },
              child: Text(l10n.ltApproveButton),
            ),
          ],
        );
      },
    );
  }

  void _showSongSuggestionDialog(PendingSongSuggestion suggestion) {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.ltSongSuggestionDialogTitle),
          content: Text(
            l10n.ltSongSuggestionDialogBody(
              suggestion.username,
              suggestion.title,
              suggestion.artist,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _lt.rejectSongSuggestion(suggestion);
              },
              child: Text(l10n.ltRejectButton),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _lt.approveSongSuggestion(suggestion);
              },
              child: Text(l10n.ltApproveButton),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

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
          l10n.listenTogetherTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: _lt,
            builder: (context, _) {
              // Keep username field synced if edited from Settings sub-screen
              if (_usernameController.text != _lt.username &&
                  !FocusScope.of(context).hasFocus) {
                _usernameController.text = _lt.username;
              }

              final status = _lt.status;
              final isConnected = status == ListenTogetherStatus.connected;
              final isConnecting = status == ListenTogetherStatus.connecting;
              final isActive = isConnected || isConnecting;

              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 48),
                children: [
                  // Group Icon + Title + Subtitle Header
                  Center(
                    child: LiquidGlassContainer(
                      width: 72,
                      height: 72,
                      borderRadius: 36,
                      highlighted: true,
                      child: Center(
                        child: Icon(
                          Icons.groups_rounded,
                          size: 36,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.listenTogetherTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      l10n.listenTogetherSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 13.2,
                        height: 1.48,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 1. Status & Connection Card
                  LiquidGlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(18),
                    highlighted: isConnected,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _StatusDot(status: status),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                switch (status) {
                                  ListenTogetherStatus.connected =>
                                    l10n.ltStatusConnected,
                                  ListenTogetherStatus.connecting =>
                                    l10n.ltStatusConnecting,
                                  ListenTogetherStatus.disconnected =>
                                    l10n.ltStatusDisconnected,
                                },
                                style: TextStyle(
                                  color: isConnected
                                      ? const Color(0xFF2EE59D)
                                      : palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (isConnected) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: palette.primary.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '${_lt.isHost ? l10n.ltRoleHost : l10n.ltRoleGuest} • ${l10n.ltPeersOnlineLabel(_lt.participants.length)}',
                                  style: TextStyle(
                                    color: palette.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),

                        // Isolated Ping indicator (zero parent rebuilds!)
                        if (isConnected)
                          RepaintBoundary(
                            child: ValueListenableBuilder<int?>(
                              valueListenable: _lt.pingMs,
                              builder: (context, ms, _) {
                                if (ms == null) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    l10n.ltPingLabel(ms),
                                    style: TextStyle(
                                      color: palette.textMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                        // 6-Character Session Code Card when Host
                        if (isConnected && _lt.isHost) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: palette.backgroundMid.withValues(
                                alpha: 0.52,
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: palette.primary.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.ltSessionCodeHeading,
                                        style: TextStyle(
                                          color: palette.textMuted,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _lt.sessionCode.split('').join(' '),
                                        style: TextStyle(
                                          color: palette.textPrimary,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 2.0,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      if (_lt.localDirectUrl != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          l10n.ltLocalHostAddressHint(
                                            _lt.localDirectUrl!,
                                          ),
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontSize: 11,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.ltCopyCodeTooltip,
                                  onPressed: () async {
                                    final code = _lt.sessionCode;
                                    await Clipboard.setData(
                                      ClipboardData(text: code),
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l10n.ltCodeCopiedSnack(code),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  icon: Icon(
                                    Icons.copy_rounded,
                                    color: palette.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        if (isConnected &&
                            _lt.isGuest &&
                            _lt.waitingForHostApproval) ...[
                          const SizedBox(height: 12),
                          Text(
                            l10n.ltWaitingHostApproval,
                            style: TextStyle(
                              color: palette.secondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                        const SizedBox(height: 16),

                        // Wide Pill Action Buttons
                        if (!isActive) ...[
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: _handleConnectGuest,
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.primary,
                                foregroundColor: palette.onPrimary,
                                shape: const StadiumBorder(),
                              ),
                              icon: const Icon(Icons.link_rounded, size: 20),
                              label: Text(
                                l10n.ltConnectButton,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed: _handleCreateRoom,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.textPrimary,
                                side: BorderSide(
                                  color: palette.primary.withValues(alpha: 0.6),
                                ),
                                shape: const StadiumBorder(),
                              ),
                              icon: Icon(
                                Icons.podcasts_rounded,
                                size: 19,
                                color: palette.primary,
                              ),
                              label: Text(
                                l10n.ltCreateRoomButton,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          if (_lt.isGuest &&
                              !_lt.waitingForHostApproval &&
                              widget.controller.audioHandler.currentTrack !=
                                  null) ...[
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  final track = widget
                                      .controller
                                      .audioHandler
                                      .currentTrack;
                                  if (track != null) {
                                    _lt.suggestTrackToHost(track);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          l10n.ltSongSuggestedSnack,
                                        ),
                                      ),
                                    );
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: palette.primary,
                                  side: BorderSide(
                                    color: palette.primary.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                icon: const Icon(
                                  Icons.queue_music_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  l10n.ltSuggestCurrentSongButton,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: _lt.leaveRoom,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.redAccent.withValues(
                                  alpha: 0.88,
                                ),
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                              ),
                              icon: const Icon(
                                Icons.logout_rounded,
                                size: 19,
                              ),
                              label: Text(
                                l10n.ltLeaveRoomButton,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. Identity & Session Input Card
                  LiquidGlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.ltIdentityCardTitle,
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 10.8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.ltUsernameLabel,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _usernameController,
                          onSubmitted: (_) => _saveUsernameIfChanged(),
                          onEditingComplete: _saveUsernameIfChanged,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.ltUsernameHint,
                            hintStyle: TextStyle(color: palette.textMuted),
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              color: palette.primary,
                              size: 20,
                            ),
                            filled: true,
                            fillColor: palette.backgroundMid.withValues(
                              alpha: 0.45,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(
                                color: palette.borderSubtle,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(
                                color: palette.borderSubtle,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: palette.primary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.ltSessionCodeLabel,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _codeController,
                          enabled: !isActive,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: 6,
                          onSubmitted: (_) => _handleConnectGuest(),
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: l10n.ltSessionCodeHint,
                            hintStyle: TextStyle(
                              color: palette.textMuted,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w500,
                            ),
                            prefixIcon: Icon(
                              Icons.tag_rounded,
                              color: palette.primary,
                              size: 20,
                            ),
                            filled: true,
                            fillColor: palette.backgroundMid.withValues(
                              alpha: 0.45,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(
                                color: palette.borderSubtle,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(
                                color: palette.borderSubtle,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: palette.primary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Connected Participants Card (when in active session)
                  if (isConnected && _lt.participants.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    LiquidGlassContainer(
                      borderRadius: 22,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.ltConnectedParticipantsHeading,
                            style: TextStyle(
                              color: palette.primary,
                              fontSize: 10.8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final member in _lt.participants)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  Icon(
                                    member.isHost
                                        ? Icons.stars_rounded
                                        : Icons.headphones_rounded,
                                    size: 19,
                                    color: member.isHost
                                        ? NeodymColors.hiResGold
                                        : palette.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      member.username,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 13.8,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (_lt.isHost && !member.isHost)
                                    TextButton(
                                      onPressed: () {
                                        _lt.blockUser(member.username);
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              l10n.ltUserBlockedSnack(
                                                member.username,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      child: Text(
                                        l10n.ltBlockUserAction,
                                        style: const TextStyle(
                                          color: Colors.redAccent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // 3. Bottom Shortcut Card: "Settings / Pengaturan"
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(16),
                    onTap: () async {
                      await _saveUsernameIfChanged();
                      if (!context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ListenTogetherSettingsScreen(
                            service: _lt,
                          ),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            color: palette.primary.withValues(alpha: 0.16),
                            border: Border.all(
                              color: palette.primary.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            color: palette.primary,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.ltSettingsCardTitle,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.ltSettingsCardSubtitle,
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
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final ListenTogetherStatus status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      ListenTogetherStatus.connected => const Color(0xFF2EE59D),
      ListenTogetherStatus.connecting => const Color(0xFFFFB74D),
      ListenTogetherStatus.disconnected => const Color(0xFF7D8597),
    };

    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: status == ListenTogetherStatus.connected
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.65),
                  blurRadius: 10,
                  spreadRadius: 1.5,
                ),
              ]
            : null,
      ),
    );
  }
}

/// Sub-screen: "Listen Together Settings / Pengaturan Dengar Bersama":
/// a. Blocked users (default "No blocked users", with Unblock action)
/// b. Server URL (Default Cloud Relay / Local Wi-Fi Direct / Custom URL)
/// c. Username (persisted via shared_preferences)
/// d. Auto-approve join requests (default off)
/// e. Auto-approve song suggestions
/// f. Sync host volume (default on)
/// g. View logs (opens [ListenTogetherLogsScreen])
class ListenTogetherSettingsScreen extends StatelessWidget {
  const ListenTogetherSettingsScreen({
    super.key,
    required this.service,
  });

  final ListenTogetherService service;

  void _showBlockedUsersSheet(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: palette.borderSubtle),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: service,
            builder: (context, _) {
              final blocked = service.blockedUsers;
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.ltBlockedUsersTitle,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (blocked.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          l10n.ltNoBlockedUsers,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                      )
                    else
                      for (final user in blocked)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.person_off_outlined,
                            color: palette.textSecondary,
                          ),
                          title: Text(
                            user,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          trailing: TextButton(
                            onPressed: () {
                              service.unblockUser(user);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.ltUserUnblockedSnack(user),
                                  ),
                                ),
                              );
                            },
                            child: Text(l10n.ltUnblockButton),
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showServerUrlDialog(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final urlController = TextEditingController(text: service.customServerUrl);
    var selectedPreset = service.serverPreset;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(l10n.ltServerUrlTitle),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioGroup<ListenTogetherServerPreset>(
                      groupValue: selectedPreset,
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedPreset = val);
                        }
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RadioListTile<ListenTogetherServerPreset>(
                            contentPadding: EdgeInsets.zero,
                            value: ListenTogetherServerPreset.cloudRelay,
                            title: Text(
                              l10n.ltServerPresetCloud,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                          ),
                          RadioListTile<ListenTogetherServerPreset>(
                            contentPadding: EdgeInsets.zero,
                            value: ListenTogetherServerPreset.localDirect,
                            title: Text(
                              l10n.ltServerPresetLocal,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                          ),
                          RadioListTile<ListenTogetherServerPreset>(
                            contentPadding: EdgeInsets.zero,
                            value: ListenTogetherServerPreset.custom,
                            title: Text(
                              l10n.ltServerPresetCustom,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectedPreset !=
                        ListenTogetherServerPreset.cloudRelay) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: urlController,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 13,
                          fontFamily: 'monospace',
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.ltServerCustomHint,
                          hintStyle: TextStyle(color: palette.textMuted),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () async {
                    await service.setServerPreset(selectedPreset);
                    await service.setCustomServerUrl(urlController.text);
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(urlController.dispose);
  }

  void _showUsernameDialog(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final nameCtrl = TextEditingController(text: service.username);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.ltUsernameLabel),
          content: TextField(
            controller: nameCtrl,
            autofocus: true,
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.ltUsernameHint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () async {
                await service.setUsername(nameCtrl.text);
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    ).whenComplete(nameCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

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
          l10n.ltSettingsPageTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: service,
            builder: (context, _) {
              final blockedSummary = service.blockedUsers.isEmpty
                  ? l10n.ltNoBlockedUsers
                  : service.blockedUsers.join(', ');

              final serverSubtitle = switch (service.serverPreset) {
                ListenTogetherServerPreset.cloudRelay =>
                  l10n.ltServerPresetCloud,
                ListenTogetherServerPreset.localDirect =>
                  l10n.ltServerPresetLocal,
                ListenTogetherServerPreset.custom =>
                  service.customServerUrl.isNotEmpty
                      ? service.customServerUrl
                      : l10n.ltServerPresetCustom,
              };

              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 48),
                children: [
                  // Card 1: Account, Blocked Users & Server URL
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        _LtSettingRow(
                          icon: Icons.block_rounded,
                          title: l10n.ltBlockedUsersTitle,
                          subtitle: blockedSummary,
                          onTap: () => _showBlockedUsersSheet(context),
                        ),
                        _LtDivider(),
                        _LtSettingRow(
                          icon: Icons.dns_outlined,
                          title: l10n.ltServerUrlTitle,
                          subtitle: serverSubtitle,
                          onTap: () => _showServerUrlDialog(context),
                        ),
                        _LtDivider(),
                        _LtSettingRow(
                          icon: Icons.person_outline_rounded,
                          title: l10n.ltUsernameLabel,
                          subtitle: service.username,
                          onTap: () => _showUsernameDialog(context),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Card 2: Sync & Moderation Toggles
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: Icon(
                            Icons.verified_user_outlined,
                            color: palette.primary,
                          ),
                          title: Text(
                            l10n.ltAutoApproveJoinsTitle,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            l10n.ltAutoApproveJoinsSubtitle,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11.8,
                            ),
                          ),
                          value: service.autoApproveJoins,
                          onChanged: service.setAutoApproveJoins,
                        ),
                        _LtDivider(),
                        SwitchListTile(
                          secondary: Icon(
                            Icons.playlist_add_check_rounded,
                            color: palette.primary,
                          ),
                          title: Text(
                            l10n.ltAutoApproveSuggestionsTitle,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            l10n.ltAutoApproveSuggestionsSubtitle,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11.8,
                            ),
                          ),
                          value: service.autoApproveSuggestions,
                          onChanged: service.setAutoApproveSuggestions,
                        ),
                        _LtDivider(),
                        SwitchListTile(
                          secondary: Icon(
                            Icons.volume_up_outlined,
                            color: palette.primary,
                          ),
                          title: Text(
                            l10n.ltSyncHostVolumeTitle,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            l10n.ltSyncHostVolumeSubtitle,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11.8,
                            ),
                          ),
                          value: service.syncHostVolume,
                          onChanged: service.setSyncHostVolume,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Card 3: Diagnostics / View Logs
                  LiquidGlassContainer(
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _LtSettingRow(
                      icon: Icons.terminal_rounded,
                      title: l10n.ltViewLogsTitle,
                      subtitle: l10n.ltViewLogsSubtitle,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ListenTogetherLogsScreen(
                              service: service,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Monospace debug log viewer for Listen Together connection, ping & sync events.
class ListenTogetherLogsScreen extends StatelessWidget {
  const ListenTogetherLogsScreen({
    super.key,
    required this.service,
  });

  final ListenTogetherService service;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);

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
          l10n.ltLogsPageTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 18.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: l10n.ltCopyLogsButton,
            onPressed: () async {
              final text = service.logsNotifier.value.join('\n');
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.ltLogsCopiedSnack)),
                );
              }
            },
            icon: Icon(
              Icons.copy_rounded,
              size: 20,
              color: palette.primary,
            ),
          ),
          IconButton(
            tooltip: l10n.ltClearLogsButton,
            onPressed: service.clearLogs,
            icon: Icon(
              Icons.delete_sweep_rounded,
              size: 21,
              color: palette.textSecondary,
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.borderSubtle),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: palette.scaffoldGradient),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                  child: LiquidGlassContainer(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(14),
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<List<String>>(
                        valueListenable: service.logsNotifier,
                        builder: (context, logs, _) {
                          if (logs.isEmpty) {
                            return Center(
                              child: Text(
                                l10n.ltLogsEmpty,
                                style: TextStyle(
                                  color: palette.textMuted,
                                  fontFamily: 'monospace',
                                  fontSize: 12.5,
                                ),
                              ),
                            );
                          }
                          return ListView.builder(
                            itemCount: logs.length,
                            itemBuilder: (context, index) {
                              final entry = logs[index];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: SelectableText(
                                  entry,
                                  style: TextStyle(
                                    color: palette.textPrimary.withValues(
                                      alpha: 0.9,
                                    ),
                                    fontFamily: 'monospace',
                                    fontSize: 11.8,
                                    height: 1.38,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LtSettingRow extends StatelessWidget {
  const _LtSettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: palette.primary, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}

class _LtDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);
    return Divider(
      height: 1,
      indent: 52,
      endIndent: 16,
      color: palette.borderSubtle.withValues(alpha: 0.45),
    );
  }
}
