import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:vancroft/utilities/appClient.dart';
import 'package:vancroft/utilities/shared_pref.dart';

class PresenceService2 {
  static final PresenceService2 _instance = PresenceService2._();
  factory PresenceService2() => _instance;
  PresenceService2._();

  IO.Socket? _socket;
  List<int> _watched = [];

  // Remembered so we can reconnect when the app returns from background
  int? _userId;
  String? _token;

  /// userId -> true (online) / false (offline). Missing key = unknown.
  final ValueNotifier<Map<int, bool>> status = ValueNotifier({});

  /// Set of userIds currently online.
  final ValueNotifier<Set<int>> online = ValueNotifier({});

  bool get isConnected => _socket?.connected ?? false;

  /// The user ID of the currently logged-in account connected to this socket
  int? get currentUserId => _userId;

  /// Set of all user IDs currently connected and online
  Set<int> get connectedUserIds => online.value;

  /// Helper to check if a specific user id is online
  bool isUserOnline(int id) =>
      online.value.contains(id) || status.value[id] == true;

  /// Helper to check if any candidate id is online
  bool isAnyOnline(Iterable<int> ids) => ids.any((id) => isUserOnline(id));

  // ------------------------------------------------------------------
  // Connect from saved login data (call on app start and after login)
  // ------------------------------------------------------------------
  Completer<void>? _ready;

  Future<void> connectFromPrefs() async {
    try {
      final prefUser = await SharePreferences().getPrefsUser();
      final myId = int.tryParse('${prefUser['user']?['id']}');
      final token = '${prefUser['access_token'].toString()}';

      if (myId != null) connect(userId: myId, token: token);
    } catch (e) {
      debugPrint('presence connectFromPrefs error: $e');
    }
  }

  Future<void> ensureConnected({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (isConnected) return;
    _ready ??= Completer<void>();
    await _ready!.future.timeout(timeout, onTimeout: () {});
  }

  String? _normToken(dynamic t) {
    final s = t?.toString().trim();
    return (s == null || s.isEmpty || s == 'null') ? null : s;
  }

  void connect2({int? userId, String? token}) {
    if (_socket != null && (_userId != userId || _token != token))
      _closeSocket();
    _userId = userId;
    _token = token;
    if (_socket != null) return;

    final hasToken = token != null && token.isNotEmpty;
    final builder = IO.OptionBuilder()
        .setTransports(['websocket'])
        .enableForceNew()
        .enableReconnection()
        .disableAutoConnect();

    if (userId != null) builder.setQuery({'id': '$userId'});
    if (hasToken) builder.setAuth({'token': token});

    final s = IO.io(ApiClient.resolveBaseUrl(), builder.build());
    _socket = s;

    s.onConnect((_) {
      if (_ready != null && !_ready!.isCompleted) _ready!.complete();
      if (userId != null) {
        s.emit('user_online', {'user_id': userId}); // only when logged in
      }
      _askAll(); // guests can still watch
    });

    // ... rest of your handlers unchanged
    s.connect();
  }

  void connect({required int userId, String? token}) {
    print('user id login $userId');

    // A different account logged in -> drop the old socket first
    if (_socket != null && (_userId != userId || _token != token)) {
      _closeSocket();
    }

    _userId = userId;
    _token = token;

    if (_socket != null) return; // already connected / connecting

    final builder = IO.OptionBuilder()
        .setTransports(['websocket'])
        .setQuery({'id': '$userId'})
        .enableReconnection()
        .disableAutoConnect();
    print('builder presence ${builder}');
    if (token != null && token.isNotEmpty) {
      builder.setAuth({'token': token});
    }

    final s = IO.io(ApiClient.resolveBaseUrl(), builder.build());
    _socket = s;
    s.onAny((event, data) => print('SOCKET EVENT: $event -> $data'));
    s.onConnect((_) {
      debugPrint('presence: connected as $userId');
      if (_ready != null && !_ready!.isCompleted) _ready!.complete();
      // Tell server user is online immediately upon connection
      s.emit('user_online', {
        'user_id': userId,
        'id': userId,
        'userid': userId,
      });
      s.emit('set_status', {
        'status': 'online',
        'user_id': userId,
        'id': userId,
        'userid': userId,
      });
      _askAll();
    });

    s.onConnectError((e) => debugPrint('presence connect error: $e'));

    s.onDisconnect((_) {
      debugPrint('presence: disconnected');
      status.value = {};
      online.value = {};
    }); // unknown -> UI falls back to REST

    void handlePresenceEvent(dynamic d, {bool? forcedOnline}) {
      print('handlePresenceEvent $d');
      if (d is! Map) return;
      final id = int.tryParse('${d['user_id'] ?? d['userid'] ?? d['id']}');
      if (id == null) return;
      final is_online =
          forcedOnline ??
          (d['status'] == 'online' ||
              d['status'] == true ||
              d['status'] == 1 ||
              d['status'] == '1' ||
              d['is_online'] == true ||
              d['is_online'] == 1 ||
              d['is_online'] == '1' ||
              d['isOnline'] == true ||
              d['isOnline'] == 1 ||
              d['online'] == true ||
              d['online'] == 1);

      status.value = {
        ...status.value,
        id: is_online,
      }; // new Map => listeners fire

      final nextOnline = {...online.value};
      if (is_online) {
        nextOnline.add(id);
      } else {
        nextOnline.remove(id);
      }
      online.value = nextOnline;
    }

    void handleBatchPresence(dynamic data) {
      if (data is List) {
        final nextStatus = Map<int, bool>.from(status.value);
        final nextOnline = Set<int>.from(online.value);
        for (final item in data) {
          if (item is num) {
            final id = item.toInt();
            nextStatus[id] = true;
            nextOnline.add(id);
          } else if (item is Map) {
            final id = int.tryParse('${item['user_id'] ?? item['id']}');
            if (id != null) {
              final is_online =
                  item['status'] == 'online' ||
                  item['status'] == true ||
                  item['is_online'] == true ||
                  item['status'] == 1;
              nextStatus[id] = is_online;
              if (is_online) {
                nextOnline.add(id);
              } else {
                nextOnline.remove(id);
              }
            }
          }
        }
        status.value = nextStatus;
        online.value = nextOnline;
      } else if (data is Map) {
        final list =
            data['user_ids'] ??
            data['online_users'] ??
            data['users'] ??
            data['online'];
        if (list is List) {
          handleBatchPresence(list);
        }
      }
    }

    s.on('user_status', (d) => handlePresenceEvent(d));
    s.on('presence_status', (d) => handlePresenceEvent(d));
    s.on('user_joined', (d) => handlePresenceEvent(d, forcedOnline: true));
    s.on('user_left', (d) => handlePresenceEvent(d, forcedOnline: false));
    s.on('online_users', (d) => handleBatchPresence(d));
    s.on('users_online', (d) => handleBatchPresence(d));
    s.on('presence_list', (d) => handleBatchPresence(d));

    s.connect();
  }

  // ------------------------------------------------------------------
  // App lifecycle
  // ------------------------------------------------------------------

  /// App came back to foreground: reconnect with remembered credentials.
  /// Falls back to prefs if nothing is remembered (e.g. process restarted).
  void reconnect() {
    if (_socket != null) return;
    if (_userId != null) {
      print('reconnect');
      connect(userId: _userId!, token: _token);
    } else {
      connectFromPrefs();
    }
  }

  /// App went to background: close the socket (server marks user offline)
  /// but keep credentials and the watch list for reconnect.
  void pause() {
    print('pause');
    _closeSocket();
  }

  // ------------------------------------------------------------------
  // Watching other users
  // ------------------------------------------------------------------
  void watch(List<int> userIds) {
    _watched = userIds.toSet().toList();
    print('watch $_watched');
    _askAll();
  }

  void _askAll() {
    final s = _socket;
    if (s == null || !s.connected || _watched.isEmpty) return;
    // Batch emission for servers supporting array of ids
    s.emit('check_presence', {'user_ids': _watched});
    // Single emission for servers expecting a single user_id
    for (final id in _watched) {
      s.emit('check_presence', {'user_id': id, 'id': id, 'userid': id});
    }
  }

  // ------------------------------------------------------------------
  // Teardown
  // ------------------------------------------------------------------
  void _closeSocket() {
    if (_socket != null) {
      try {
        if (_userId != null && (_socket?.connected ?? false)) {
          _socket!.emit('user_offline', {
            'user_id': _userId,
            'id': _userId,
            'userid': _userId,
          });
          _socket!.emit('set_status', {
            'status': 'offline',
            'user_id': _userId,
            'id': _userId,
            'userid': _userId,
          });
        }
      } catch (_) {}
      _socket?.disconnect();
      _socket?.dispose();
      _socket = null;
    }
    status.value = {};
    online.value = {};
  }

  /// Full reset. Call on logout.
  void disconnect() {
    _closeSocket();
    _userId = null;
    _token = null;
    _watched = [];
  }
}
