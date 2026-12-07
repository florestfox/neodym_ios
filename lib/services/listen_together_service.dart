import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:neodym/models/neodym_track.dart';
import 'package:neodym/services/neodym_audio_handler.dart';
import 'package:neodym/state/neodym_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Connection status of Listen Together session.
enum ListenTogetherStatus { disconnected, connecting, connected }

/// Active role inside a Listen Together room.
enum ListenTogetherRole { none, host, guest }

/// Server mode selectable in Listen Together Settings.
enum ListenTogetherServerPreset { cloudRelay, localDirect, custom }

/// Connected room member metadata.
class ListenTogetherParticipant {
  const ListenTogetherParticipant({
    required this.clientId,
    required this.username,
    required this.isHost,
  });

  final String clientId;
  final String username;
  final bool isHost;
}

/// Pending guest join request awaiting Host approval when auto-approve is off.
class PendingJoinRequest {
  const PendingJoinRequest({
    required this.clientId,
    required this.username,
    required this.requestedAt,
  });

  final String clientId;
  final String username;
  final DateTime requestedAt;
}

/// Pending guest song suggestion awaiting Host approval when auto-approve is off.
class PendingSongSuggestion {
  const PendingSongSuggestion({
    required this.id,
    required this.clientId,
    required this.username,
    required this.trackPayload,
  });

  final String id;
  final String clientId;
  final String username;
  final Map<String, dynamic> trackPayload;

  String get title => (trackPayload['title'] as String?) ?? 'Unknown';
  String get artist => (trackPayload['artist'] as String?) ?? 'Unknown';
}

/// Pluggable WebSocket-compatible transport abstraction (supports real
/// `web_socket_channel`, built-in LAN `HttpServer` WebSocket hub, and
/// deterministic in-memory test buses).
abstract class ListenTogetherTransport {
  Stream<String> get incomingMessages;
  void send(String rawJson);
  Future<void> close();
}

/// Standard `web_socket_channel` transport connecting to a `ws://` / `wss://` server.
class WebSocketChannelTransport implements ListenTogetherTransport {
  WebSocketChannelTransport._(this._channel) {
    _sub = _channel.stream.listen(
      (data) {
        if (data is String) {
          _incoming.add(data);
        } else if (data is List<int>) {
          _incoming.add(utf8.decode(data, allowMalformed: true));
        }
      },
      onError: (_) {},
      onDone: () {
        if (!_incoming.isClosed) {
          _incoming.close();
        }
      },
    );
  }

  final WebSocketChannel _channel;
  final StreamController<String> _incoming =
      StreamController<String>.broadcast();
  StreamSubscription<dynamic>? _sub;

  static Future<WebSocketChannelTransport> connect(
    Uri uri, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final channel = WebSocketChannel.connect(uri);
    await channel.ready.timeout(timeout);
    return WebSocketChannelTransport._(channel);
  }

  @override
  Stream<String> get incomingMessages => _incoming.stream;

  @override
  void send(String rawJson) {
    try {
      _channel.sink.add(rawJson);
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    try {
      await _channel.sink.close();
    } catch (_) {}
    if (!_incoming.isClosed) {
      await _incoming.close();
    }
  }
}

/// Decoded MQTT 3.1.1 control packet.
class MqttControlPacket {
  const MqttControlPacket({
    required this.packetType,
    required this.flags,
    required this.body,
  });

  final int packetType;
  final int flags;
  final Uint8List body;
}

/// Incremental MQTT 3.1.1 frame parser handling split & coalesced WebSocket chunks.
class MqttFrameParser {
  final List<int> _buffer = <int>[];

  List<MqttControlPacket> addBytes(List<int> chunk) {
    if (chunk.isNotEmpty) {
      _buffer.addAll(chunk);
    }
    final packets = <MqttControlPacket>[];

    while (_buffer.length >= 2) {
      final header = _buffer[0];
      var multiplier = 1;
      var remainingLength = 0;
      var idx = 1;
      var lengthComplete = false;

      while (idx < _buffer.length) {
        final encodedByte = _buffer[idx++];
        remainingLength += (encodedByte & 0x7F) * multiplier;
        if ((encodedByte & 0x80) == 0) {
          lengthComplete = true;
          break;
        }
        multiplier *= 128;
        if (multiplier > 128 * 128 * 128) {
          // Malformed header; drop buffer safely
          _buffer.clear();
          return packets;
        }
      }

      if (!lengthComplete) break;
      final totalLen = idx + remainingLength;
      if (_buffer.length < totalLen) break;

      final body = Uint8List.fromList(_buffer.sublist(idx, totalLen));
      _buffer.removeRange(0, totalLen);
      packets.add(
        MqttControlPacket(
          packetType: header & 0xF0,
          flags: header & 0x0F,
          body: body,
        ),
      );
    }

    return packets;
  }
}

/// Pure-Dart MQTT 3.1.1 over Secure WebSocket (`wss://`) transport supporting
/// global, key-free pub/sub relays (`broker.emqx.io`, `broker.hivemq.com`,
/// `test.mosquitto.org`) with real `CONNACK` + `SUBACK` handshake verification.
class MqttOverWssTransport implements ListenTogetherTransport {
  MqttOverWssTransport._(
    this._socket,
    this._topic,
    this.brokerHost,
    this._incoming,
    this._sub,
    this._pingTimer,
  );

  static const List<String> cloudBrokers = <String>[
    'wss://broker.emqx.io:8084/mqtt',
    'wss://broker.hivemq.com:8884/mqtt',
    'wss://test.mosquitto.org:8081',
  ];

  final WebSocket _socket;
  final String _topic;
  final String brokerHost;
  final StreamController<String> _incoming;
  final StreamSubscription<dynamic> _sub;
  final Timer _pingTimer;
  bool _closed = false;

  static Uint8List _encodeUtf8String(String s) {
    final bytes = utf8.encode(s);
    return Uint8List.fromList([
      (bytes.length >> 8) & 0xFF,
      bytes.length & 0xFF,
      ...bytes,
    ]);
  }

  static Uint8List _encodeRemainingLength(int len) {
    final out = <int>[];
    var value = len;
    do {
      var digit = value % 128;
      value ~/= 128;
      if (value > 0) digit |= 0x80;
      out.add(digit);
    } while (value > 0);
    return Uint8List.fromList(out);
  }

  static Uint8List _buildPacket(int headerByte, List<int> body) {
    return Uint8List.fromList([
      headerByte,
      ..._encodeRemainingLength(body.length),
      ...body,
    ]);
  }

  static Uint8List encodeConnect(String clientId, {int keepAliveSeconds = 25}) {
    final body = <int>[
      ..._encodeUtf8String('MQTT'),
      0x04, // Protocol Level 4 (MQTT 3.1.1)
      0x02, // Clean Session
      (keepAliveSeconds >> 8) & 0xFF,
      keepAliveSeconds & 0xFF,
      ..._encodeUtf8String(clientId),
    ];
    return _buildPacket(0x10, body);
  }

  static Uint8List encodeSubscribe(String topic, {int packetId = 1}) {
    final body = <int>[
      (packetId >> 8) & 0xFF,
      packetId & 0xFF,
      ..._encodeUtf8String(topic),
      0x00, // QoS 0
    ];
    return _buildPacket(0x82, body);
  }

  static Uint8List encodePublish(String topic, String payload) {
    final body = <int>[
      ..._encodeUtf8String(topic),
      ...utf8.encode(payload),
    ];
    return _buildPacket(0x30, body);
  }

  static String? decodePublishPayload(MqttControlPacket packet) {
    if (packet.packetType != 0x30 || packet.body.length < 2) return null;
    final topicLen = (packet.body[0] << 8) | packet.body[1];
    final qos = (packet.flags >> 1) & 0x03;
    var payloadStart = 2 + topicLen;
    if (qos > 0) payloadStart += 2;
    if (payloadStart > packet.body.length) return null;
    return utf8.decode(
      packet.body.sublist(payloadStart),
      allowMalformed: true,
    );
  }

  static Future<MqttOverWssTransport> connectWithFailover(
    String roomCode, {
    List<String> brokers = cloudBrokers,
    void Function(String msg)? onLog,
  }) async {
    Object? lastError;
    final topic = 'neodym/lt/v1/${roomCode.trim().toUpperCase()}';

    for (final brokerUrl in brokers) {
      try {
        final transport = await _connectSingleBroker(brokerUrl, topic);
        onLog?.call('MQTT-WSS connected to ${transport.brokerHost} ($topic)');
        return transport;
      } catch (e) {
        lastError = e;
        onLog?.call('Relay $brokerUrl failed: $e');
      }
    }
    throw lastError ?? StateError('All cloud relays unreachable');
  }

  static Future<MqttOverWssTransport> _connectSingleBroker(
    String brokerUrl,
    String topic,
  ) async {
    final uri = Uri.parse(brokerUrl);
    final socket = await WebSocket.connect(
      brokerUrl,
      protocols: const ['mqtt'],
    ).timeout(const Duration(seconds: 6));

    final incoming = StreamController<String>.broadcast();
    final parser = MqttFrameParser();
    final connAck = Completer<void>();
    final subAck = Completer<void>();

    late final StreamSubscription<dynamic> sub;
    sub = socket.listen(
      (raw) {
        final bytes = raw is List<int>
            ? raw
            : (raw is String ? utf8.encode(raw) : const <int>[]);
        for (final packet in parser.addBytes(bytes)) {
          if (packet.packetType == 0x20) {
            final rc = packet.body.length >= 2 ? packet.body[1] : -1;
            if (!connAck.isCompleted) {
              if (rc == 0) {
                connAck.complete();
              } else {
                connAck.completeError(
                  StateError('MQTT CONNACK refused (code $rc)'),
                );
              }
            }
          } else if (packet.packetType == 0x90) {
            if (!subAck.isCompleted) {
              subAck.complete();
            }
          } else if (packet.packetType == 0x30) {
            final text = decodePublishPayload(packet);
            if (text != null && text.isNotEmpty && !incoming.isClosed) {
              incoming.add(text);
            }
          }
        }
      },
      onError: (Object err) {
        if (!connAck.isCompleted) connAck.completeError(err);
        if (!subAck.isCompleted) subAck.completeError(err);
        if (!incoming.isClosed) incoming.close();
      },
      onDone: () {
        if (!connAck.isCompleted) {
          connAck.completeError(StateError('MQTT socket closed before CONNACK'));
        }
        if (!subAck.isCompleted) {
          subAck.completeError(StateError('MQTT socket closed before SUBACK'));
        }
        if (!incoming.isClosed) incoming.close();
      },
    );

    try {
      final randId = Random.secure().nextInt(1 << 30).toRadixString(36);
      socket.add(encodeConnect('ndm_$randId'));
      await connAck.future.timeout(const Duration(seconds: 4));

      socket.add(encodeSubscribe(topic, packetId: 1));
      await subAck.future.timeout(const Duration(seconds: 4));
    } catch (e) {
      await sub.cancel();
      try {
        await socket.close();
      } catch (_) {}
      if (!incoming.isClosed) await incoming.close();
      rethrow;
    }

    final pingTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (socket.readyState == WebSocket.open) {
        try {
          socket.add(Uint8List.fromList(const [0xC0, 0x00]));
        } catch (_) {}
      }
    });

    return MqttOverWssTransport._(
      socket,
      topic,
      uri.host,
      incoming,
      sub,
      pingTimer,
    );
  }

  @override
  Stream<String> get incomingMessages => _incoming.stream;

  @override
  void send(String rawJson) {
    if (_closed || _socket.readyState != WebSocket.open) return;
    try {
      _socket.add(encodePublish(_topic, rawJson));
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _pingTimer.cancel();
    if (_socket.readyState == WebSocket.open) {
      try {
        _socket.add(Uint8List.fromList(const [0xE0, 0x00])); // DISCONNECT
      } catch (_) {}
    }
    await _sub.cancel();
    try {
      await _socket.close();
    } catch (_) {}
    if (!_incoming.isClosed) {
      await _incoming.close();
    }
  }
}

/// Built-in lightweight Local Wi-Fi / Hotspot WebSocket broadcast server with
/// automatic UDP room discovery (port 42881) so Host & Guests on the same Wi-Fi
/// or Hotspot can connect using ONLY the 6-character code.
class _LocalWebSocketHub implements ListenTogetherTransport {
  _LocalWebSocketHub._(
    this._server,
    this.boundUrl,
    this._roomCode,
    this._udpBeacon,
  ) {
    _server.listen((HttpRequest request) async {
      if (WebSocketTransformer.isUpgradeRequest(request)) {
        try {
          final socket = await WebSocketTransformer.upgrade(request);
          _clients.add(socket);
          socket.listen(
            (data) {
              final text = data is String
                  ? data
                  : utf8.decode(data as List<int>, allowMalformed: true);
              // Deliver to Host locally AND relay to all other connected guests
              _incoming.add(text);
              for (final peer in List<WebSocket>.from(_clients)) {
                if (peer != socket && peer.readyState == WebSocket.open) {
                  try {
                    peer.add(text);
                  } catch (_) {}
                }
              }
            },
            onDone: () => _clients.remove(socket),
            onError: (_) => _clients.remove(socket),
          );
        } catch (_) {}
      } else {
        request.response
          ..statusCode = HttpStatus.ok
          ..write('Neodym Listen Together WebSocket Hub')
          ..close();
      }
    });

    _udpBeacon?.listen((RawSocketEvent event) {
      if (event != RawSocketEvent.read) return;
      final dg = _udpBeacon.receive();
      if (dg == null) return;
      final msg = utf8.decode(dg.data, allowMalformed: true).trim();
      if (msg == 'NEODYM_DISCOVER:$_roomCode') {
        try {
          _udpBeacon.send(
            utf8.encode('NEODYM_HERE:$_roomCode:$boundUrl'),
            dg.address,
            dg.port,
          );
        } catch (_) {}
      }
    });
  }

  static const int discoveryPort = 42881;

  final HttpServer _server;
  final String boundUrl;
  final String _roomCode;
  final RawDatagramSocket? _udpBeacon;
  final Set<WebSocket> _clients = <WebSocket>{};
  final StreamController<String> _incoming =
      StreamController<String>.broadcast();

  static Future<_LocalWebSocketHub> start(
    String roomCode, {
    int preferredPort = 42880,
  }) async {
    HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.anyIPv4, preferredPort);
    } catch (_) {
      server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    }

    var hostIp = '127.0.0.1';
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) {
            hostIp = addr.address;
            break;
          }
        }
        if (hostIp != '127.0.0.1') break;
      }
    } catch (_) {}

    RawDatagramSocket? beacon;
    try {
      beacon = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
        reuseAddress: true,
      );
      beacon.broadcastEnabled = true;
    } catch (_) {
      beacon = null;
    }

    return _LocalWebSocketHub._(
      server,
      'ws://$hostIp:${server.port}/neodym',
      roomCode.trim().toUpperCase(),
      beacon,
    );
  }

  /// Broadcasts a UDP discovery probe on local Wi-Fi / Hotspot for [roomCode]
  /// and returns the Host's `ws://192.168.x.x:42880/neodym` URL if found.
  static Future<String?> discoverLocalHubUrl(String roomCode) async {
    if (kIsWeb) return null;
    final upper = roomCode.trim().toUpperCase();
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      final completer = Completer<String?>();
      final prefix = 'NEODYM_HERE:$upper:';

      sock.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final dg = sock?.receive();
        if (dg == null) return;
        final reply = utf8.decode(dg.data, allowMalformed: true).trim();
        if (reply.startsWith(prefix) && !completer.isCompleted) {
          completer.complete(reply.substring(prefix.length).trim());
        }
      });

      final probe = utf8.encode('NEODYM_DISCOVER:$upper');
      final targets = <InternetAddress>{
        InternetAddress('255.255.255.255'),
      };
      try {
        final ifaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLoopback: false,
        );
        for (final iface in ifaces) {
          for (final addr in iface.addresses) {
            final parts = addr.address.split('.');
            if (parts.length == 4) {
              targets.add(
                InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'),
              );
            }
          }
        }
      } catch (_) {}

      for (var attempt = 0; attempt < 3; attempt++) {
        for (final target in targets) {
          try {
            sock.send(probe, target, discoveryPort);
          } catch (_) {}
        }
        await Future<void>.delayed(const Duration(milliseconds: 380));
        if (completer.isCompleted) break;
      }

      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return await completer.future;
    } catch (_) {
      return null;
    } finally {
      sock?.close();
    }
  }

  @override
  Stream<String> get incomingMessages => _incoming.stream;

  @override
  void send(String rawJson) {
    for (final client in List<WebSocket>.from(_clients)) {
      if (client.readyState == WebSocket.open) {
        try {
          client.add(rawJson);
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> close() async {
    try {
      _udpBeacon?.close();
    } catch (_) {}
    for (final client in List<WebSocket>.from(_clients)) {
      try {
        await client.close();
      } catch (_) {}
    }
    _clients.clear();
    try {
      await _server.close(force: true);
    } catch (_) {}
    if (!_incoming.isClosed) {
      await _incoming.close();
    }
  }
}

/// Real-time Host & Guest synchronization engine for **Listen Together**:
/// - Syncs active song (title, artist, online `sourceId` / metadata),
///   Play/Pause state, playback position with RTT/2 latency compensation,
///   upcoming queue, and Host volume (when `syncHostVolume` is enabled).
/// - Keeps ping ticks and debug logs inside isolated [ValueNotifier]s so
///   background sync never triggers heavy UI rebuilds.
class ListenTogetherService extends ChangeNotifier {
  ListenTogetherService({
    this.transportFactory,
  }) : _clientId = _generateRandomId(10);

  static const String defaultCloudRelayBase =
      'wss://broker.emqx.io:8084/mqtt';

  static const String _kPrefUsername = 'neodym_lt_username';
  static const String _kPrefServerPreset = 'neodym_lt_server_preset';
  static const String _kPrefCustomServerUrl = 'neodym_lt_custom_server_url';
  static const String _kPrefBlockedUsers = 'neodym_lt_blocked_users';
  static const String _kPrefAutoApproveJoins = 'neodym_lt_auto_approve_joins';
  static const String _kPrefAutoApproveSuggestions =
      'neodym_lt_auto_approve_suggestions';
  static const String _kPrefSyncHostVolume = 'neodym_lt_sync_host_volume';

  static const String _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int _maxLogLines = 250;

  /// Optional factory used by tests to inject deterministic WebSocket transports.
  final Future<ListenTogetherTransport> Function(
    Uri uri,
    String sessionCode, {
    required bool isHost,
  })? transportFactory;

  final String _clientId;
  NeodymController? _controller;

  // Persisted Settings
  String _username = 'Listener_${Random().nextInt(900) + 100}';
  ListenTogetherServerPreset _serverPreset =
      ListenTogetherServerPreset.cloudRelay;
  String _customServerUrl = '';
  final List<String> _blockedUsers = <String>[];
  bool _autoApproveJoins = false;
  bool _autoApproveSuggestions = false;
  bool _syncHostVolume = true;

  // Live Session State
  ListenTogetherStatus _status = ListenTogetherStatus.disconnected;
  ListenTogetherRole _role = ListenTogetherRole.none;
  String _sessionCode = '';
  String? _localDirectUrl;
  bool _waitingForHostApproval = false;

  final List<ListenTogetherParticipant> _participants =
      <ListenTogetherParticipant>[];
  final List<PendingJoinRequest> _pendingJoinRequests = <PendingJoinRequest>[];
  final List<PendingSongSuggestion> _pendingSongSuggestions =
      <PendingSongSuggestion>[];

  // Isolated ValueNotifiers (zero global UI rebuilds!)
  final ValueNotifier<int?> pingMs = ValueNotifier<int?>(null);
  final ValueNotifier<List<String>> logsNotifier = ValueNotifier<List<String>>(
    const <String>[],
  );

  // Event streams for Host modal prompts when user has screen open
  final StreamController<PendingJoinRequest> _joinPromptStream =
      StreamController<PendingJoinRequest>.broadcast();
  final StreamController<PendingSongSuggestion> _suggestionPromptStream =
      StreamController<PendingSongSuggestion>.broadcast();
  final StreamController<String> _noticeStream =
      StreamController<String>.broadcast();

  ListenTogetherTransport? _transport;
  StreamSubscription<String>? _transportSub;
  final List<StreamSubscription<dynamic>> _hostPlayerSubs = [];
  Timer? _syncHeartbeatTimer;
  Timer? _pingTimer;
  Timer? _joinRetryTimer;
  int _joinRetryAttempts = 0;
  String? _lastConnectionError;
  bool _applyingRemoteSync = false;
  bool _disposed = false;
  Duration _lastBroadcastPosition = Duration.zero;
  int? _lastSyncedRemoteTrackId;

  // Getters
  String get clientId => _clientId;
  String get username => _username;
  ListenTogetherServerPreset get serverPreset => _serverPreset;
  String get customServerUrl => _customServerUrl;
  String? get lastConnectionError => _lastConnectionError;
  List<String> get blockedUsers => List.unmodifiable(_blockedUsers);
  bool get autoApproveJoins => _autoApproveJoins;
  bool get autoApproveSuggestions => _autoApproveSuggestions;
  bool get syncHostVolume => _syncHostVolume;

  ListenTogetherStatus get status => _status;
  ListenTogetherRole get role => _role;
  bool get isConnected => _status == ListenTogetherStatus.connected;
  bool get isHost => _role == ListenTogetherRole.host;
  bool get isGuest => _role == ListenTogetherRole.guest;
  String get sessionCode => _sessionCode;
  String? get localDirectUrl => _localDirectUrl;
  bool get waitingForHostApproval => _waitingForHostApproval;

  List<ListenTogetherParticipant> get participants =>
      List.unmodifiable(_participants);
  List<PendingJoinRequest> get pendingJoinRequests =>
      List.unmodifiable(_pendingJoinRequests);
  List<PendingSongSuggestion> get pendingSongSuggestions =>
      List.unmodifiable(_pendingSongSuggestions);

  Stream<PendingJoinRequest> get onJoinRequestPrompt =>
      _joinPromptStream.stream;
  Stream<PendingSongSuggestion> get onSongSuggestionPrompt =>
      _suggestionPromptStream.stream;
  Stream<String> get onSessionNotice => _noticeStream.stream;

  String get effectiveServerDisplay {
    return switch (_serverPreset) {
      ListenTogetherServerPreset.cloudRelay => defaultCloudRelayBase,
      ListenTogetherServerPreset.localDirect =>
        _localDirectUrl ?? 'ws://0.0.0.0:42880/neodym',
      ListenTogetherServerPreset.custom =>
        _customServerUrl.isNotEmpty ? _customServerUrl : defaultCloudRelayBase,
    };
  }

  void attachController(NeodymController controller) {
    _controller = controller;
  }

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString(_kPrefUsername)?.trim();
      if (savedName != null && savedName.isNotEmpty) {
        _username = savedName;
      } else {
        await prefs.setString(_kPrefUsername, _username);
      }

      final presetIdx = prefs.getInt(_kPrefServerPreset);
      if (presetIdx != null &&
          presetIdx >= 0 &&
          presetIdx < ListenTogetherServerPreset.values.length) {
        _serverPreset = ListenTogetherServerPreset.values[presetIdx];
      }

      _customServerUrl = prefs.getString(_kPrefCustomServerUrl) ?? '';
      final blocked = prefs.getStringList(_kPrefBlockedUsers) ?? const [];
      _blockedUsers
        ..clear()
        ..addAll(blocked);

      _autoApproveJoins = prefs.getBool(_kPrefAutoApproveJoins) ?? false;
      _autoApproveSuggestions =
          prefs.getBool(_kPrefAutoApproveSuggestions) ?? false;
      _syncHostVolume = prefs.getBool(_kPrefSyncHostVolume) ?? true;
      _appendLog('INIT', 'Listen Together initialized as "$_username"');
      notifyListeners();
    } catch (_) {}
  }

  // ---- Settings Mutators ----

  Future<void> setUsername(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == _username) return;
    _username = trimmed;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefUsername, _username);
    _appendLog('CFG', 'Username updated to "$_username"');
  }

  Future<void> setServerPreset(ListenTogetherServerPreset preset) async {
    if (_serverPreset == preset) return;
    _serverPreset = preset;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kPrefServerPreset, preset.index);
    _appendLog('CFG', 'Server preset set to ${preset.name}');
  }

  Future<void> setCustomServerUrl(String url) async {
    final trimmed = url.trim();
    _customServerUrl = trimmed;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefCustomServerUrl, _customServerUrl);
    _appendLog('CFG', 'Custom server URL updated: $_customServerUrl');
  }

  Future<void> setAutoApproveJoins(bool enabled) async {
    if (_autoApproveJoins == enabled) return;
    _autoApproveJoins = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrefAutoApproveJoins, enabled);
    _appendLog('CFG', 'Auto-approve joins: $enabled');
  }

  Future<void> setAutoApproveSuggestions(bool enabled) async {
    if (_autoApproveSuggestions == enabled) return;
    _autoApproveSuggestions = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrefAutoApproveSuggestions, enabled);
    _appendLog('CFG', 'Auto-approve song suggestions: $enabled');
  }

  Future<void> setSyncHostVolume(bool enabled) async {
    if (_syncHostVolume == enabled) return;
    _syncHostVolume = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrefSyncHostVolume, enabled);
    _appendLog('CFG', 'Sync host volume: $enabled');
  }

  Future<void> blockUser(String targetUsername) async {
    final clean = targetUsername.trim();
    if (clean.isEmpty) return;
    final already = _blockedUsers.any(
      (u) => u.toLowerCase() == clean.toLowerCase(),
    );
    if (!already) {
      _blockedUsers.add(clean);
      _participants.removeWhere(
        (p) => !p.isHost && p.username.toLowerCase() == clean.toLowerCase(),
      );
      _pendingJoinRequests.removeWhere(
        (r) => r.username.toLowerCase() == clean.toLowerCase(),
      );
      notifyListeners();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kPrefBlockedUsers, _blockedUsers);
      _appendLog('MOD', 'Blocked user "$clean"');
    }
  }

  Future<void> unblockUser(String targetUsername) async {
    _blockedUsers.removeWhere(
      (u) => u.toLowerCase() == targetUsername.toLowerCase(),
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kPrefBlockedUsers, _blockedUsers);
    _appendLog('MOD', 'Unblocked user "$targetUsername"');
  }

  void clearLogs() {
    logsNotifier.value = const <String>[];
  }

  // ---- Room Lifecycle (Create Room as Host / Connect as Guest / Leave) ----

  static String generateSessionCode() {
    final rng = Random.secure();
    return List.generate(
      6,
      (_) => _codeAlphabet[rng.nextInt(_codeAlphabet.length)],
    ).join();
  }

  /// Creates a new Listen Together room as **Host** with a 6-character code.
  Future<bool> createRoom({String? fixedCode}) async {
    await leaveRoom();

    final code = (fixedCode != null && fixedCode.trim().length == 6)
        ? fixedCode.trim().toUpperCase()
        : generateSessionCode();

    _status = ListenTogetherStatus.connecting;
    _role = ListenTogetherRole.host;
    _sessionCode = code;
    _waitingForHostApproval = false;
    _lastConnectionError = null;
    notifyListeners();

    _appendLog('HOST', 'Creating room $code as "$_username"...');

    try {
      final transport = await _openTransport(code, asHost: true);
      _transport = transport;
      _transportSub = transport.incomingMessages.listen(
        _onRawMessage,
        onDone: _onTransportUnexpectedClose,
      );

      _status = ListenTogetherStatus.connected;
      _participants
        ..clear()
        ..add(
          ListenTogetherParticipant(
            clientId: _clientId,
            username: _username,
            isHost: true,
          ),
        );
      pingMs.value = 12;
      _startHostSyncHooks();
      _appendLog('HOST', 'Room $code active and listening for peers.');
      notifyListeners();
      return true;
    } catch (e) {
      _lastConnectionError = e.toString();
      _appendLog('ERR', 'Failed to create room $code: $e');
      await leaveRoom();
      return false;
    }
  }

  /// Connects to an existing Host's 6-character session code as **Guest**.
  Future<bool> joinRoom(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.length != 6) {
      _appendLog('WARN', 'Invalid session code "$rawCode" (must be 6 chars)');
      return false;
    }

    await leaveRoom();

    _status = ListenTogetherStatus.connecting;
    _role = ListenTogetherRole.guest;
    _sessionCode = code;
    _waitingForHostApproval = true;
    _lastConnectionError = null;
    notifyListeners();

    _appendLog('GUEST', 'Connecting to room $code as "$_username"...');

    try {
      final transport = await _openTransport(code, asHost: false);
      _transport = transport;
      _transportSub = transport.incomingMessages.listen(
        _onRawMessage,
        onDone: _onTransportUnexpectedClose,
      );

      _status = ListenTogetherStatus.connected;
      _participants
        ..clear()
        ..add(
          ListenTogetherParticipant(
            clientId: _clientId,
            username: _username,
            isHost: false,
          ),
        );

      _sendEnvelope(
        type: 'join_request',
        payload: {'username': _username},
      );
      _startGuestJoinRetryLoop();
      _startGuestPingLoop();
      _appendLog('GUEST', 'Connected to transport; sent join_request for $code');
      notifyListeners();
      return true;
    } catch (e) {
      _lastConnectionError = e.toString();
      _appendLog('ERR', 'Could not connect to room $code: $e');
      await leaveRoom();
      return false;
    }
  }

  void _startGuestJoinRetryLoop() {
    _joinRetryTimer?.cancel();
    _joinRetryAttempts = 0;
    _joinRetryTimer = Timer.periodic(const Duration(milliseconds: 2500), (t) {
      if (_disposed || !isConnected || !isGuest || !_waitingForHostApproval) {
        t.cancel();
        return;
      }
      _joinRetryAttempts++;
      if (_joinRetryAttempts > 6) {
        t.cancel();
        return;
      }
      _sendEnvelope(
        type: 'join_request',
        payload: {'username': _username},
      );
    });
  }

  void _onTransportUnexpectedClose() {
    if (_disposed || _status == ListenTogetherStatus.disconnected) return;
    _appendLog('NET', 'Relay connection closed by remote host');
    unawaited(leaveRoom());
  }

  /// Disconnects from the current room (Host or Guest) and cleans up listeners
  /// immediately without blocking UI on half-open network socket close.
  Future<void> leaveRoom() async {
    final oldTransport = _transport;
    final oldSub = _transportSub;
    final oldCode = _sessionCode;
    final wasActive = _status != ListenTogetherStatus.disconnected;

    _syncHeartbeatTimer?.cancel();
    _syncHeartbeatTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _joinRetryTimer?.cancel();
    _joinRetryTimer = null;

    final subsToCancel = List<StreamSubscription<dynamic>>.from(_hostPlayerSubs);
    _hostPlayerSubs.clear();
    for (final sub in subsToCancel) {
      unawaited(sub.cancel());
    }

    _transportSub = null;
    _transport = null;

    if (wasActive && oldTransport != null && oldCode.isNotEmpty) {
      try {
        oldTransport.send(
          jsonEncode({
            'proto': 'neodym_lt_v1',
            'room': oldCode,
            'senderId': _clientId,
            'username': _username,
            'ts': DateTime.now().millisecondsSinceEpoch,
            'type': 'peer_leave',
            'payload': {'username': _username},
          }),
        );
      } catch (_) {}
      _appendLog('ROOM', 'Left session $oldCode');
    }

    unawaited(oldSub?.cancel());
    unawaited(oldTransport?.close());

    _status = ListenTogetherStatus.disconnected;
    _role = ListenTogetherRole.none;
    _sessionCode = '';
    _localDirectUrl = null;
    _waitingForHostApproval = false;
    _lastSyncedRemoteTrackId = null;
    _participants.clear();
    _pendingJoinRequests.clear();
    _pendingSongSuggestions.clear();
    if (!_disposed) {
      pingMs.value = null;
      notifyListeners();
    }
  }

  // ---- Host Moderation & Guest Suggestions ----

  void approveJoinRequest(PendingJoinRequest request) {
    _pendingJoinRequests.removeWhere((r) => r.clientId == request.clientId);
    _addOrUpdateParticipant(
      ListenTogetherParticipant(
        clientId: request.clientId,
        username: request.username,
        isHost: false,
      ),
    );
    _sendEnvelope(
      type: 'join_approved',
      targetId: request.clientId,
      payload: {
        'hostUsername': _username,
        'participants': _serializeParticipants(),
      },
    );
    _appendLog('MOD', 'Approved join request from "${request.username}"');
    _broadcastHostPlaybackState(reason: 'guest_joined');
    notifyListeners();
  }

  void rejectJoinRequest(PendingJoinRequest request, {bool alsoBlock = false}) {
    _pendingJoinRequests.removeWhere((r) => r.clientId == request.clientId);
    _sendEnvelope(
      type: 'join_rejected',
      targetId: request.clientId,
      payload: {'reason': alsoBlock ? 'blocked' : 'declined'},
    );
    _appendLog('MOD', 'Declined join request from "${request.username}"');
    if (alsoBlock) {
      unawaited(blockUser(request.username));
    } else {
      notifyListeners();
    }
  }

  /// Allows a Guest to suggest the currently playing or selected track to Host.
  void suggestTrackToHost(NeodymTrack track) {
    if (!isConnected || !isGuest) return;
    _sendEnvelope(
      type: 'suggest_song',
      payload: _serializeTrack(track),
    );
    _appendLog('SYNC', 'Suggested "${track.title}" to host');
  }

  Future<void> approveSongSuggestion(PendingSongSuggestion suggestion) async {
    _pendingSongSuggestions.removeWhere((s) => s.id == suggestion.id);
    notifyListeners();

    final ctrl = _controller;
    if (ctrl == null) return;

    final track = await _resolveIncomingTrackPayload(suggestion.trackPayload);
    if (track != null) {
      await ctrl.playNext(track);
      _appendLog(
        'SYNC',
        'Queued suggested song "${track.title}" from ${suggestion.username}',
      );
      _broadcastHostPlaybackState(reason: 'queue_updated');
    }
  }

  void rejectSongSuggestion(PendingSongSuggestion suggestion) {
    _pendingSongSuggestions.removeWhere((s) => s.id == suggestion.id);
    _appendLog('MOD', 'Declined song suggestion "${suggestion.title}"');
    notifyListeners();
  }

  // ---- Internal Transport Setup ----

  static Uri? normalizeCustomWsUri(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('ws://') || trimmed.startsWith('wss://')) {
      return Uri.tryParse(trimmed);
    }
    if (trimmed.contains(':')) {
      return Uri.tryParse('ws://$trimmed/neodym');
    }
    return Uri.tryParse('ws://$trimmed:42880/neodym');
  }

  Future<ListenTogetherTransport> _openTransport(
    String code, {
    required bool asHost,
  }) async {
    final targetUri = _buildServerUri(code);

    if (transportFactory != null) {
      return transportFactory!(targetUri, code, isHost: asHost);
    }

    if (_serverPreset == ListenTogetherServerPreset.localDirect) {
      if (asHost && !kIsWeb) {
        final hub = await _LocalWebSocketHub.start(code);
        _localDirectUrl = hub.boundUrl;
        _appendLog('NET', 'Local WebSocket hub bound at ${hub.boundUrl}');
        return hub;
      }
      final customLocal = normalizeCustomWsUri(_customServerUrl);
      if (customLocal != null && customLocal.host != '127.0.0.1') {
        final ws = await WebSocketChannelTransport.connect(customLocal);
        _appendLog('NET', 'Connected to Local LAN host $customLocal');
        return ws;
      }
      _appendLog('NET', 'Searching local Wi-Fi / Hotspot for room $code...');
      final discovered = await _LocalWebSocketHub.discoverLocalHubUrl(code);
      if (discovered != null && discovered.isNotEmpty) {
        final ws = await WebSocketChannelTransport.connect(
          Uri.parse(discovered),
        );
        _appendLog('NET', 'Auto-discovered LAN host at $discovered');
        return ws;
      }
      throw StateError(
        'Host room $code not found on local Wi-Fi. Ensure Host & Guest are on the same network or switch to Cloud Relay.',
      );
    }

    if (_serverPreset == ListenTogetherServerPreset.custom) {
      final customUri = normalizeCustomWsUri(_customServerUrl);
      if (customUri != null) {
        final ws = await WebSocketChannelTransport.connect(customUri);
        _appendLog('NET', 'Connected to custom WebSocket ${customUri.host}');
        return ws;
      }
    }

    // Default Cloud Relay: key-free multi-broker MQTT-over-WSS (EMQX -> HiveMQ -> Mosquitto)
    try {
      return await MqttOverWssTransport.connectWithFailover(
        code,
        onLog: (m) => _appendLog('NET', m),
      );
    } catch (cloudError) {
      if (!kIsWeb) {
        if (asHost) {
          _appendLog(
            'WARN',
            'Cloud relays unreachable ($cloudError); starting LAN WebSocket hub fallback.',
          );
          final hub = await _LocalWebSocketHub.start(code);
          _localDirectUrl = hub.boundUrl;
          _appendLog('NET', 'Fallback LAN WebSocket hub at ${hub.boundUrl}');
          return hub;
        } else {
          final discovered = await _LocalWebSocketHub.discoverLocalHubUrl(code);
          if (discovered != null && discovered.isNotEmpty) {
            final ws = await WebSocketChannelTransport.connect(
              Uri.parse(discovered),
            );
            _appendLog('NET', 'Fallback LAN auto-discovered at $discovered');
            return ws;
          }
        }
      }
      rethrow;
    }
  }

  Uri _buildServerUri(String code) {
    return switch (_serverPreset) {
      ListenTogetherServerPreset.cloudRelay => Uri.parse(
        '$defaultCloudRelayBase?room=$code',
      ),
      ListenTogetherServerPreset.localDirect =>
        normalizeCustomWsUri(_customServerUrl) ??
            Uri.parse('ws://127.0.0.1:42880/neodym'),
      ListenTogetherServerPreset.custom =>
        normalizeCustomWsUri(_customServerUrl) ??
            Uri.parse('$defaultCloudRelayBase?room=$code'),
    };
  }

  // ---- Host Playback Observers & Broadcast ----

  void _startHostSyncHooks() {
    final ctrl = _controller;
    if (ctrl == null) return;
    final handler = ctrl.audioHandler;

    _hostPlayerSubs.add(
      handler.currentTrackStream.listen((_) {
        _broadcastHostPlaybackState(reason: 'track_changed');
      }),
    );
    _hostPlayerSubs.add(
      handler.playingStream.listen((_) {
        _broadcastHostPlaybackState(reason: 'play_state');
      }),
    );
    _hostPlayerSubs.add(
      handler.volumeStream.listen((_) {
        _broadcastHostPlaybackState(reason: 'volume');
      }),
    );
    _hostPlayerSubs.add(
      handler.positionDataStream.listen((pos) {
        final jump = (pos.position - _lastBroadcastPosition).abs();
        _lastBroadcastPosition = pos.position;
        // Detect manual seek jumps (> 2.2s delta between consecutive ticks)
        if (jump > const Duration(milliseconds: 2200)) {
          _broadcastHostPlaybackState(reason: 'seek');
        }
      }),
    );

    _syncHeartbeatTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_participants.length > 1) {
        _broadcastHostPlaybackState(reason: 'heartbeat');
      }
    });
  }

  void _startGuestPingLoop() {
    _sendPing();
    _pingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _sendPing();
    });
  }

  void _sendPing() {
    _sendEnvelope(
      type: 'ping',
      payload: {'sentAtMs': DateTime.now().millisecondsSinceEpoch},
    );
  }

  void _broadcastHostPlaybackState({required String reason}) {
    if (!isConnected || !isHost) return;
    final ctrl = _controller;
    if (ctrl == null) return;
    final handler = ctrl.audioHandler;
    final track = handler.currentTrack;

    final queuePayload = handler.activeQueue
        .take(25)
        .map(_serializeTrack)
        .toList(growable: false);

    _sendEnvelope(
      type: 'state_sync',
      payload: {
        'reason': reason,
        'track': track != null ? _serializeTrack(track) : null,
        'isPlaying': handler.isPlaying,
        'positionMs': _lastBroadcastPosition.inMilliseconds,
        'volume': handler.currentVolume,
        'queue': queuePayload,
      },
    );
    if (reason != 'heartbeat') {
      _appendLog(
        'SYNC',
        'Broadcast [$reason] track="${track?.title ?? 'none'}" playing=${handler.isPlaying}',
      );
    }
  }

  // ---- Incoming Message Router ----

  void _onRawMessage(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      if (decoded['proto'] != 'neodym_lt_v1') return;
      if (decoded['room'] != _sessionCode) return;

      final senderId = decoded['senderId'] as String? ?? '';
      if (senderId.isEmpty || senderId == _clientId) return;

      final targetId = decoded['targetId'] as String?;
      if (targetId != null && targetId.isNotEmpty && targetId != _clientId) {
        return;
      }

      final senderName = (decoded['username'] as String?)?.trim() ?? 'Guest';
      final type = decoded['type'] as String? ?? '';
      final payload =
          (decoded['payload'] as Map<String, dynamic>?) ?? const {};

      if (isHost) {
        _handleMessageAsHost(senderId, senderName, type, payload);
      } else if (isGuest) {
        _handleMessageAsGuest(senderId, senderName, type, payload);
      }
    } catch (_) {}
  }

  void _handleMessageAsHost(
    String senderId,
    String senderName,
    String type,
    Map<String, dynamic> payload,
  ) {
    final isBlocked = _blockedUsers.any(
      (b) => b.toLowerCase() == senderName.toLowerCase(),
    );
    if (isBlocked) {
      if (type == 'join_request') {
        _sendEnvelope(
          type: 'join_rejected',
          targetId: senderId,
          payload: {'reason': 'blocked'},
        );
        _appendLog('MOD', 'Auto-rejected blocked user "$senderName"');
      }
      return;
    }

    switch (type) {
      case 'join_request':
        final req = PendingJoinRequest(
          clientId: senderId,
          username: senderName,
          requestedAt: DateTime.now(),
        );
        if (_autoApproveJoins) {
          approveJoinRequest(req);
        } else {
          _pendingJoinRequests.removeWhere((r) => r.clientId == senderId);
          _pendingJoinRequests.add(req);
          _appendLog('JOIN', 'Pending join request from "$senderName"');
          notifyListeners();
          _joinPromptStream.add(req);
        }
      case 'peer_leave':
        _participants.removeWhere((p) => p.clientId == senderId);
        _pendingJoinRequests.removeWhere((r) => r.clientId == senderId);
        _appendLog('ROOM', '"$senderName" left the room');
        notifyListeners();
      case 'ping':
        _sendEnvelope(
          type: 'pong',
          targetId: senderId,
          payload: payload,
        );
      case 'suggest_song':
        final suggestion = PendingSongSuggestion(
          id: '${senderId}_${DateTime.now().millisecondsSinceEpoch}',
          clientId: senderId,
          username: senderName,
          trackPayload: payload,
        );
        if (_autoApproveSuggestions) {
          unawaited(approveSongSuggestion(suggestion));
        } else {
          _pendingSongSuggestions.add(suggestion);
          _appendLog(
            'SYNC',
            'Song suggestion "${suggestion.title}" from "$senderName"',
          );
          notifyListeners();
          _suggestionPromptStream.add(suggestion);
        }
    }
  }

  void _handleMessageAsGuest(
    String senderId,
    String senderName,
    String type,
    Map<String, dynamic> payload,
  ) {
    switch (type) {
      case 'join_approved':
        _waitingForHostApproval = false;
        _joinRetryTimer?.cancel();
        final rawList = payload['participants'];
        if (rawList is List) {
          _participants
            ..clear()
            ..addAll(
              rawList.whereType<Map<String, dynamic>>().map(
                (m) => ListenTogetherParticipant(
                  clientId: m['clientId'] as String? ?? '',
                  username: m['username'] as String? ?? 'User',
                  isHost: m['isHost'] as bool? ?? false,
                ),
              ),
            );
        } else {
          _addOrUpdateParticipant(
            ListenTogetherParticipant(
              clientId: senderId,
              username: senderName,
              isHost: true,
            ),
          );
        }
        _appendLog('JOIN', 'Approved by host "$senderName"!');
        notifyListeners();
      case 'join_rejected':
        _appendLog('WARN', 'Join request declined by host');
        _noticeStream.add('rejected');
        unawaited(leaveRoom());
      case 'peer_leave':
        // If host left, close session cleanly
        final wasHost = _participants.any(
          (p) => p.clientId == senderId && p.isHost,
        );
        if (wasHost) {
          _appendLog('ROOM', 'Host "$senderName" closed the room');
          unawaited(leaveRoom());
        } else {
          _participants.removeWhere((p) => p.clientId == senderId);
          notifyListeners();
        }
      case 'pong':
        final sentAt = payload['sentAtMs'] as int?;
        if (sentAt != null) {
          final rtt = (DateTime.now().millisecondsSinceEpoch - sentAt).clamp(
            1,
            9999,
          );
          pingMs.value = rtt;
          _appendLog('PING', 'RTT $rtt ms from host');
        }
      case 'state_sync':
        if (_waitingForHostApproval) {
          _waitingForHostApproval = false;
          _joinRetryTimer?.cancel();
          notifyListeners();
        }
        unawaited(_applyHostStateSync(payload));
    }
  }

  Future<void> _applyHostStateSync(Map<String, dynamic> payload) async {
    if (_applyingRemoteSync) return;
    final ctrl = _controller;
    if (ctrl == null) return;
    _applyingRemoteSync = true;

    try {
      final handler = ctrl.audioHandler;
      final trackMap = payload['track'] as Map<String, dynamic>?;
      final hostPlaying = payload['isPlaying'] as bool? ?? false;
      final hostPosMs = payload['positionMs'] as int? ?? 0;
      final hostVol = (payload['volume'] as num?)?.toDouble();

      // 1. Sync Host Volume if enabled
      if (_syncHostVolume && hostVol != null) {
        final volDiff = (handler.currentVolume - hostVol).abs();
        if (volDiff > 0.03) {
          await handler.setMediaVolume(hostVol);
        }
      }

      // 2. Sync Active Track
      if (trackMap != null) {
        final resolved = await _resolveIncomingTrackPayload(trackMap);
        if (resolved != null &&
            (handler.currentTrack?.id != resolved.id &&
                _lastSyncedRemoteTrackId != resolved.id)) {
          _lastSyncedRemoteTrackId = resolved.id;
          await ctrl.playTracks(
            [resolved],
            initialIndex: 0,
            sourceName: 'Listen Together ($_sessionCode)',
          );
          _appendLog('SYNC', 'Loaded host track "${resolved.title}"');
        }
      }

      // 3. Latency-compensated Position Sync (RTT / 2)
      final oneWayLatencyMs = ((pingMs.value ?? 60) ~/ 2).clamp(0, 1500);
      final targetMs = hostPosMs + (hostPlaying ? oneWayLatencyMs : 0);
      final targetPos = Duration(milliseconds: targetMs);

      final currentPos = await handler.positionDataStream.first.timeout(
        const Duration(milliseconds: 120),
        onTimeout: () => PositionData(
          position: targetPos,
          bufferedPosition: Duration.zero,
          duration: Duration.zero,
        ),
      );
      if ((currentPos.position - targetPos).abs() >
          const Duration(milliseconds: 1200)) {
        await handler.seek(targetPos);
      }

      // 4. Sync Play / Pause
      if (hostPlaying && !handler.isPlaying) {
        await handler.play();
      } else if (!hostPlaying && handler.isPlaying) {
        await handler.pause();
      }
    } catch (e) {
      _appendLog('WARN', 'State sync apply issue: $e');
    } finally {
      _applyingRemoteSync = false;
    }
  }

  Future<NeodymTrack?> _resolveIncomingTrackPayload(
    Map<String, dynamic> map,
  ) async {
    final ctrl = _controller;
    if (ctrl == null) return null;

    final title = (map['title'] as String?)?.trim() ?? '';
    final artist = (map['artist'] as String?)?.trim() ?? '';
    final album = (map['album'] as String?)?.trim() ?? 'Listen Together';
    final durationMs = map['durationMs'] as int? ?? 0;
    final sourceId = (map['sourceId'] as String?)?.trim();
    final artworkUrl = map['artworkUrl'] as String?;

    if (sourceId != null && sourceId.isNotEmpty) {
      return NeodymTrack.online(
        sourceId: sourceId,
        title: title.isEmpty ? 'Synced Track' : title,
        artist: artist.isEmpty ? 'Unknown Artist' : artist,
        album: album,
        duration: Duration(milliseconds: durationMs),
        artworkUrl: artworkUrl,
      );
    }

    // Check local library match first by title + artist
    for (final local in ctrl.allSongs) {
      if (local.title.toLowerCase() == title.toLowerCase() &&
          local.artist.toLowerCase() == artist.toLowerCase()) {
        return local;
      }
    }

    // Fallback: match online ad-free via YouTube Music so Guest can still hear
    // a track the Host played from a local file!
    if (title.isNotEmpty) {
      final results = await ctrl.onlineMusicService.searchOnline(
        '$artist $title'.trim(),
        limit: 1,
      );
      if (results.isNotEmpty) {
        return results.first;
      }
    }
    return null;
  }

  Map<String, dynamic> _serializeTrack(NeodymTrack track) {
    return {
      'id': track.id,
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'durationMs': track.duration.inMilliseconds,
      'sourceId': track.sourceId,
      'artworkUrl': track.artworkUrl,
    };
  }

  List<Map<String, dynamic>> _serializeParticipants() {
    return _participants
        .map(
          (p) => {
            'clientId': p.clientId,
            'username': p.username,
            'isHost': p.isHost,
          },
        )
        .toList(growable: false);
  }

  void _addOrUpdateParticipant(ListenTogetherParticipant participant) {
    final idx = _participants.indexWhere(
      (p) => p.clientId == participant.clientId,
    );
    if (idx >= 0) {
      _participants[idx] = participant;
    } else {
      _participants.add(participant);
    }
  }

  void _sendEnvelope({
    required String type,
    String? targetId,
    Map<String, dynamic> payload = const {},
  }) {
    final activeTransport = _transport;
    if (activeTransport == null || _sessionCode.isEmpty) return;

    final raw = jsonEncode({
      'proto': 'neodym_lt_v1',
      'room': _sessionCode,
      'senderId': _clientId,
      'username': _username,
      'targetId': ?targetId,
      'ts': DateTime.now().millisecondsSinceEpoch,
      'type': type,
      'payload': payload,
    });
    activeTransport.send(raw);
  }

  void _appendLog(String tag, String message) {
    if (_disposed) return;
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final ms = now.millisecond.toString().padLeft(3, '0');
    final line = '[$hh:$mm:$ss.$ms] [$tag] $message';

    final next = List<String>.from(logsNotifier.value)..add(line);
    if (next.length > _maxLogLines) {
      next.removeRange(0, next.length - _maxLogLines);
    }
    logsNotifier.value = List.unmodifiable(next);
  }

  static String _generateRandomId(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rng = Random();
    return List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _syncHeartbeatTimer?.cancel();
    _pingTimer?.cancel();
    _joinRetryTimer?.cancel();
    for (final sub in _hostPlayerSubs) {
      unawaited(sub.cancel());
    }
    _hostPlayerSubs.clear();
    unawaited(_transportSub?.cancel());
    unawaited(_transport?.close());
    _joinPromptStream.close();
    _suggestionPromptStream.close();
    _noticeStream.close();
    pingMs.dispose();
    logsNotifier.dispose();
    super.dispose();
  }
}
