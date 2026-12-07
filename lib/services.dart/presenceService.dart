import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:vancroft/utilities/appClient.dart';
import 'package:vancroft/utilities/shared_pref.dart';

class PresenceService {
  static final PresenceService _instance = PresenceService._();
  factory PresenceService() => _instance;
  PresenceService._();

  IO.Socket? _socket;
  List<int> _watched = [];
  Timer? _poll;

  int? _userId; // null = guest
  String? _token;

  /// userId -> true/false. Missing key = unknown (UI falls back to REST).
  final ValueNotifier<Map<int, bool>> status = ValueNotifier({});
  final ValueNotifier<Set<int>> online = ValueNotifier({});
  final ValueNotifier<bool> connected = ValueNotifier(false);

  bool get isConnected => _socket?.connected ?? false;
  bool get isGuest => _userId == null;
  int? get currentUserId => _userId;
  Set<int> get connectedUserIds => online.value;

  bool isUserOnline(int id) =>
      online.value.contains(id) || status.value[id] == true;
  bool isAnyOnline(Iterable<int> ids) => ids.any(isUserOnline);

  Completer<void>? _ready;

  // ------------------------------------------------------------------
  // Helpers
  // ------------------------------------------------------------------
  String? _normToken(dynamic t) {
    final s = t?.toString().trim();
    return (s == null || s.isEmpty || s == 'null') ? null : s;
  }

  bool _flag(dynamic v) =>
      v == true || v == 1 || v == '1' || v == 'true' || v == 'online';

  bool _readOnline(Map d) =>
      _flag(d['status']) ||
      _flag(d['is_online']) ||
      _flag(d['isOnline']) ||
      _flag(d['online']);

  // ------------------------------------------------------------------
  // Connect
  // ------------------------------------------------------------------

  /// Logged in -> connects as user. Not logged in -> connects as guest.
  Future<void> connectFromPrefs() async {
    try {
      final p = await SharePreferences().getPrefsUser();
      final myId = int.tryParse(
        '${p['user']?['id'] ?? p['user']?['user_id'] ?? p['id'] ?? p['_id']}',
      );
      final token = _normToken(
        p['token'] ?? p['accessToken'] ?? p['access_token'],
      );

      if (myId != null && token != null) {
        connect(userId: myId, token: token);
      } else {
        connect(); // guest
      }
    } catch (e) {
      debugPrint('presence connectFromPrefs error: $e');
      connect(); // still allow guest viewing
    }
  }

  Future<void> ensureConnected({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (isConnected) return;
    if (_ready == null || _ready!.isCompleted) _ready = Completer<void>();
    await _ready!.future.timeout(timeout, onTimeout: () {});
  }

  /// userId == null -> guest (read-only).
  void connect({int? userId, String? token}) {
    token = userId == null ? null : _normToken(token);

    // Same session already open -> just make sure it's alive.
    if (_socket != null && _userId == userId && _token == token) {
      if (!isConnected) _socket!.connect();
      return;
    }

    // Different session (guest -> user, user A -> B) -> drop old socket.
    if (_socket != null) _closeSocket(notify: false);

    _userId = userId;
    _token = token;

    final builder = IO.OptionBuilder()
        .setTransports(['websocket'])
        .enableForceNew()
        .enableReconnection()
        .disableAutoConnect();

    if (userId != null) {
      builder.setQuery({'id': '$userId'});
      if (token != null) builder.setAuth({'token': token});
    } else {
      builder.setAuth({'guest': true});
    }

    if (_ready == null || _ready!.isCompleted) _ready = Completer<void>();

    final s = IO.io(ApiClient.resolveBaseUrl(), builder.build());
    _socket = s;

    s.onConnect((_) {
      debugPrint('presence: connected as ${userId ?? 'guest'}');
      connected.value = true;
      if (_ready != null && !_ready!.isCompleted) _ready!.complete();

      if (userId != null) {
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
      }
      _askAll(); // guests can watch too
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 15), (_) => _askAll());
    });

    s.onConnectError((e) {
      debugPrint('presence connect error: $e');
      connected.value = false;
    });

    s.onDisconnect((_) {
      debugPrint('presence: disconnected');
      connected.value = false;
      _poll?.cancel();
      status.value = {};
      online.value = {};
    });

    s.on('user_status', _onPresenceEvent);
    s.on('presence_status', _onPresenceEvent);
    s.on('user_joined', (d) => _onPresenceEvent(d, forcedOnline: true));
    s.on('user_left', (d) => _onPresenceEvent(d, forcedOnline: false));
    s.on('online_users', _onBatch);
    s.on('users_online', _onBatch);
    s.on('presence_list', _onBatch);

    if (kDebugMode) {
      s.onAny((event, data) => debugPrint('SOCKET EVENT: $event -> $data'));
    }

    s.connect();
  }

  void _onPresenceEvent(dynamic d, {bool? forcedOnline}) {
    if (d is! Map) return;
    final id = int.tryParse('${d['user_id'] ?? d['userid'] ?? d['id']}');
    if (id == null) return;
    final isOn = forcedOnline ?? _readOnline(d);

    status.value = {...status.value, id: isOn};
    final next = {...online.value};
    isOn ? next.add(id) : next.remove(id);
    online.value = next;
  }

  void _onBatch(dynamic data) {
    if (data is Map) {
      final list =
          data['user_ids'] ??
          data['online_users'] ??
          data['users'] ??
          data['online'];
      if (list is List) _onBatch(list);
      return;
    }
    if (data is! List) return;

    final nextStatus = Map<int, bool>.from(status.value);
    final nextOnline = Set<int>.from(online.value);
    for (final item in data) {
      int? id;
      bool isOn = true;
      if (item is num) {
        id = item.toInt();
      } else if (item is Map) {
        id = int.tryParse('${item['user_id'] ?? item['id']}');
        isOn = _readOnline(item);
      }
      if (id == null) continue;
      nextStatus[id] = isOn;
      isOn ? nextOnline.add(id) : nextOnline.remove(id);
    }
    status.value = nextStatus;
    online.value = nextOnline;
  }

  // ------------------------------------------------------------------
  // Lifecycle
  // ------------------------------------------------------------------
  void reconnect() {
    if (_socket != null) {
      if (!isConnected) _socket!.connect();
      _askAll();
      return;
    }
    connectFromPrefs(); // user or guest, decided by prefs
  }

  void pause() => _closeSocket(); // keeps _userId/_token/_watched

  // ------------------------------------------------------------------
  // Watching
  // ------------------------------------------------------------------
  void watch(List<int> userIds) {
    _watched = userIds.toSet().toList();
    _askAll();
  }

  void _askAll() {
    final s = _socket;
    if (s == null || !s.connected || _watched.isEmpty) return;
    s.emit('check_presence', {'user_ids': _watched});
    for (final id in _watched) {
      s.emit('check_presence', {'user_id': id, 'id': id, 'userid': id});
    }
  }

  // ------------------------------------------------------------------
  // Teardown
  // ------------------------------------------------------------------
  void _closeSocket({bool notify = true}) {
    _poll?.cancel();
    final s = _socket;
    if (s != null) {
      try {
        // Only real users announce offline; guests never registered.
        if (notify && _userId != null && s.connected) {
          s.emit('user_offline', {
            'user_id': _userId,
            'id': _userId,
            'userid': _userId,
          });
          s.emit('set_status', {
            'status': 'offline',
            'user_id': _userId,
            'id': _userId,
            'userid': _userId,
          });
        }
      } catch (_) {}
      s.disconnect();
      s.dispose();
      _socket = null;
    }
    connected.value = false;
    status.value = {};
    online.value = {};
  }

  /// Call on logout. Drops the user session, then falls back to a guest socket
  /// so the lawyer list keeps showing live presence.
  void disconnect() {
    _closeSocket();
    _userId = null;
    _token = null;
    connect(); // guest; _watched is kept on purpose
  }
}
