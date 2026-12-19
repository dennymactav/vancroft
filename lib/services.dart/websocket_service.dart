import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:vancroft/utilities/appClient.dart';

class ChatWebSocketService {
  //ChatWebSocketService();
  static final ChatWebSocketService _instance =
      ChatWebSocketService._internal();
  factory ChatWebSocketService() => _instance;
  ChatWebSocketService._internal();

  IO.Socket? _socket;
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _connectionStateController = StreamController<bool>.broadcast();
  final _presenceController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get messageStream => _messageController.stream;
  Stream<bool> get connectionStream => _connectionStateController.stream;

  /// Emits presence events: { 'user_id': int, 'status': 'online'|'offline' }
  Stream<Map<String, dynamic>> get presenceStream => _presenceController.stream;

  bool get isConnected => _socket?.connected ?? false;

  /// [userId]       my own users.id (the server takes it from the JWT when a token is sent)
  /// [targetUserId] the OTHER person's users.id — used only for online/offline presence
  /// [clientId] / [lawyer_id] the conversation keys; both participants know them,
  ///                so the server uses them to put both people in the same room.
  void connect({
    int? userId,
    int? targetUserId,
    int? clientId,
    int? lawyer_id,
    String? chatId,
    String? token,
  }) {
    // Tear down any previous socket first, otherwise reconnecting leaves the
    // old one alive and every message arrives twice.
    _teardown();

    final baseUrl = ApiClient.resolveBaseUrl();

    final builder = IO.OptionBuilder()
        .setTransports(['websocket']) // skip polling, go straight to WS
        .setQuery({
          'user_id': userId.toString(),
          'target_id': targetUserId.toString(),
          'client_id': clientId.toString(),
          'lawyer_id': lawyer_id.toString(),
          if (chatId != null) 'chat_id': chatId,
        })
        .disableAutoConnect();

    // JWT is verified by the server; without it the server falls back to user_id
    // (only while ALLOW_UNAUTHENTICATED_SOCKETS is not 'false').
    if (token != null && token.isNotEmpty) {
      builder.setAuth({'token': token});
    }

    final socket = IO.io(baseUrl, builder.build());
    _socket = socket;

    // ── Register every handler BEFORE connecting ──────────────────────
    socket.onConnect((_) {
      print('>>> Socket.IO connected');
      _connectionStateController.add(true);

      // Runs on every (re)connect, so the room is re-joined automatically.
      socket.emit('join_chat', {
        'user_id': userId,
        'target_id': targetUserId,
        'client_id': clientId,
        'lawyer_id': lawyer_id,
        'chat_id': chatId,
      });
      // Ask the server whether the other person is online right now
      socket.emit('check_presence', {'user_id': targetUserId});
    });

    socket.onDisconnect((_) {
      print('>>> Socket.IO disconnected');
      _connectionStateController.add(false);
      // Status of the other person is unknown while we're offline
      _presenceController.add({'user_id': targetUserId, 'status': 'offline'});
    });

    socket.onConnectError((err) => print('>>> Socket.IO connect error: $err'));
    socket.onError((err) => print('>>> Socket.IO error: $err'));

    // New message from the other participant (server never echoes our own)
    socket.on('chat_message', (data) {
      if (data is Map) {
        _messageController.add(Map<String, dynamic>.from(data));
      }
    });

    // { user_id, status: 'online' | 'offline' }
    socket.on('user_status', (data) {
      if (data is Map) {
        _presenceController.add(Map<String, dynamic>.from(data));
      }
    });

    // The other person opened / left this conversation
    socket.on('user_joined', (data) {
      if (data is Map) {
        _presenceController.add({
          ...Map<String, dynamic>.from(data),
          'status': 'online',
        });
      }
    });

    socket.on('user_left', (data) {
      if (data is Map) {
        _presenceController.add({
          ...Map<String, dynamic>.from(data),
          'status': 'offline',
        });
      }
    });

    socket.connect();
  }

  /// Returns false if the socket isn't connected. The optional [onAck] receives
  /// the server's { ok, message | error } reply.
  bool sendMessage(Map<String, dynamic> data, {void Function(dynamic)? onAck}) {
    if (!isConnected) return false;
    _socket!.emitWithAck('chat_message', data, ack: (res) => onAck?.call(res));
    return true;
  }

  void _teardown() {
    _socket?.clearListeners();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  void disconnect() {
    _teardown();
    _connectionStateController.add(false);
  }
}
