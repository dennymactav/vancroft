import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:vancroft/MainScreen.dart';
import 'package:vancroft/screens/payment.dart';
import 'package:vancroft/services.dart/websocket_service.dart';
import 'package:vancroft/utilities/appClient.dart';
import 'package:dio/dio.dart' as dio;
import 'package:vancroft/utilities/serverClock.dart'; // same clock as the chat list
import 'package:vancroft/utilities/shared_pref.dart';

/// Old name kept so existing navigation code that uses
/// `ConsultationChatScreen(...)` still compiles.
typedef ConsultationChatScreen = ChatScreen;

class ChatScreen extends StatefulWidget {
  final String? chatId;
  final String? lawyer_id;
  final String? lawyerName;
  final String? lawyerSpecialty;
  final String? lawyerAvatarUrl;
  final bool isOnline; // kept for compatibility, no longer used for the dot
  final Map<dynamic, dynamic>? data;

  const ChatScreen({
    super.key,
    this.chatId,
    this.lawyer_id,
    this.data,
    this.lawyerName,
    this.lawyerSpecialty,
    this.lawyerAvatarUrl,
    this.isOnline = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  // ───────────────────────── Colors ─────────────────────────
  static const Color navy = Color(0xFF16214E);
  static const Color bubbleGrey = Color(0xFFF1F2F6);
  static const Color onlineGreen = Color(0xFF2ECC71);
  static const Color verifiedBlue = Color(0xFF3B82F6);
  static const Color expiredRed = Color(0xFFE53E3E);
  static const Color warnOrange = Color(0xFFED8936);

  // ───────────────────────── State ─────────────────────────
  int lawyer_id = 0;
  int client_id = 0;
  String lawyer_name = '';
  String client_name = '';

  final ChatWebSocketService _wsService = ChatWebSocketService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ApiClient _api = ApiClient();

  List<Map<String, dynamic>> chats = [];
  Map<String, dynamic> users = {};

  // Files staged before the user hits "send"
  final List<Map<String, dynamic>> _stagedAttachments = [];

  int _myUserId = 0;
  String _myRole = 'client';
  String? _activeChatId;

  bool _isLoading = false;
  bool _isSending = false;
  bool _isPickingFile = false;
  String? _errorMessage;

  Timer? _pollingTimer;

  // ───────────────────────── Presence state ─────────────────────────
  StreamSubscription? _wsMessageSub;
  StreamSubscription? _wsStatusSub;
  StreamSubscription? _wsPresenceSub;

  bool _isWsConnected = false;

  /// Starts as false: we wait for the server to tell us. We never assume
  /// the other person is online.
  bool _isTargetOnline = false;
  DateTime? _targetLastSeen;

  // ───────────────────────── Expiry state ─────────────────────────
  Timer? _expiryTimer;

  /// true once the session is past `request_time`. Only widgets that listen
  /// to it rebuild, so the message list is not rebuilt every second.
  final ValueNotifier<bool> _expiredNotifier = ValueNotifier<bool>(false);

  /// Time left until expiry (null when the chat has no `request_time`).
  final ValueNotifier<Duration?> _remainingNotifier = ValueNotifier<Duration?>(
    null,
  );

  // ───────────────────────── Lifecycle ─────────────────────────
  @override
  void initState() {
    super.initState();
    _activeChatId = '${widget.data?['id'] ?? widget.chatId ?? ''}';

    // Evaluate expiry right away so an expired chat opens locked,
    // then keep re-evaluating every second.
    ServerClock.refreshIfStale(); // background, non-blocking
    _evaluateExpiry();
    _startExpiryTimer();

    _initAndStartRealtime();
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _expiredNotifier.dispose();
    _remainingNotifier.dispose();
    _wsMessageSub?.cancel();
    _wsStatusSub?.cancel();
    _wsPresenceSub?.cancel();
    _wsService.disconnect();
    _stopRealtimePolling();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ───────────────────────── Helpers ─────────────────────────
  int toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  bool? _asBool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = v.toString().toLowerCase().trim();
    if (s == 'true' || s == '1' || s == 'online') return true;
    if (s == 'false' || s == '0' || s == 'offline') return false;
    return null;
  }

  String _currentTime() {
    final now = TimeOfDay.now();
    final hour = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
    final minute = now.minute.toString().padLeft(2, '0');
    final period = now.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  int get _resolvedlawyer_id {
    if (lawyer_id > 0) return lawyer_id;
    if (widget.lawyer_id != null && widget.lawyer_id!.isNotEmpty) {
      final parsed = int.tryParse(widget.lawyer_id!);
      if (parsed != null && parsed > 0) return parsed;
    }
    final raw = widget.data?['lawyer_id'] ?? widget.data?['id'];
    if (raw != null) {
      final parsed = int.tryParse(raw.toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    return 12;
  }

  int get _resolvedClientId {
    if (client_id > 0) return client_id;
    final userData = users['user'] is Map ? users['user'] : users;
    final raw = userData['id'] ?? userData['user_id'] ?? userData['clientId'];
    if (raw != null) {
      final parsed = int.tryParse(raw.toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    return 4;
  }

  /// The user ID of the OTHER person in this conversation.
  /// Uses _myRole (set from the saved user), not users['role'] which is
  /// usually null.
  int get _targetUserId =>
      _myRole == 'lawyer' ? _resolvedClientId : _resolvedlawyer_id;

  // ───────────────────────── Init ─────────────────────────
  Future<void> _initAndStartRealtime() async {
    final sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();
    if (!mounted) return;

    users = Map<String, dynamic>.from(prefUser);
    final userData = (prefUser['user'] is Map)
        ? Map<String, dynamic>.from(prefUser['user'])
        : users;
    final userRole = userData['role'] ?? prefUser['role'];

    if (userRole == 'lawyer') {
      setState(() {
        lawyer_id = toInt(userData['lawyer_id']);
        lawyer_name = (userData['name'] ?? '').toString();
        client_id = toInt(widget.data?['client_id'] ?? widget.data?['id']);
      });
    } else {
      setState(() {
        lawyer_id = toInt(widget.data?['lawyer_id'] ?? widget.lawyer_id);
        lawyer_name =
            (widget.data?['name'] ??
                    widget.data?['lawyer_name'] ??
                    widget.lawyerName ??
                    '')
                .toString();
        client_name = (userData['name'] ?? '').toString();
        client_id = toInt(userData['id']);
      });
    }

    if (lawyer_id == 0) lawyer_id = _resolvedlawyer_id;
    if (client_id == 0) client_id = _resolvedClientId;

    _myRole = (userRole ?? 'client').toString();

    // Assign the CLASS field (the old code declared a new local variable
    // here, so the field stayed 0 and the socket connected as user 0).
    _myUserId = _myRole == 'lawyer'
        ? toInt(userData['id'] ?? userData['user_id'])
        : client_id;

    getMessage(refresh: true);
    _connectWebSocket();

    // Only poll while the session is still alive.
    if (!_expiredNotifier.value) {
      _startRealtimePolling();
    }
  }

  // ───────────────────────── WebSocket + presence ─────────────────────────
  Future<void> _connectWebSocket() async {
    _wsMessageSub?.cancel();
    _wsStatusSub?.cancel();
    _wsPresenceSub?.cancel();

    // My own connection state
    _wsStatusSub = _wsService.connectionStream.listen((connected) {
      if (!mounted) return;
      setState(() {
        _isWsConnected = connected;
        // If I lost my connection I can't know the other side's state.
        if (!connected) _isTargetOnline = false;
      });
    });

    // Chat messages
    _wsMessageSub = _wsService.messageStream.listen((data) {
      if (!mounted) return;
      _handleIncomingWsMessage(data);
    });

    // Presence of the OTHER person, from the socket only
    _wsPresenceSub = _wsService.presenceStream.listen((data) {
      if (!mounted) return;
      _handlePresence(data);
    });

    final token = await getAccessToken();

    _wsService.connect(
      userId: _myUserId,
      targetUserId: _targetUserId,
      clientId: _resolvedClientId,
      lawyer_id: _resolvedlawyer_id,
      chatId: _activeChatId,
      token: token,
    );
  }

  /// Handles a presence event: {user_id, status|is_online|online, last_seen?}
  void _handlePresence(Map<String, dynamic> data) {
    final uid = toInt(data['user_id'] ?? data['userId']);
    if (uid != _targetUserId) return; // not about the other person

    final online =
        _asBool(data['status']) ??
        _asBool(data['is_online']) ??
        _asBool(data['isOnline']) ??
        _asBool(data['online']);
    if (online == null) return;

    // Prefer the server's last-seen time (when they actually left).
    final rawSeen = data['last_seen'] ?? data['lastSeen'];
    final serverSeen = rawSeen == null
        ? null
        : DateTime.tryParse(rawSeen.toString())?.toLocal();

    setState(() {
      _isTargetOnline = online;
      if (!online) _targetLastSeen = serverSeen ?? DateTime.now();
    });
  }

  String _formatLastSeen(DateTime t) {
    final now = DateTime.now();
    final hm =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay
        ? 'today $hm'
        : '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')} $hm';
  }

  /// Text shown under the name.
  String get _presenceLabel {
    if (!_isWsConnected) return 'Connecting...';
    if (_isTargetOnline) return 'Online';
    final t = _targetLastSeen;
    return t == null ? 'Offline' : 'Last seen ${_formatLastSeen(t)}';
  }

  bool get _showOnlineDot => _isWsConnected && _isTargetOnline;

  void _handleIncomingWsMessage(Map<String, dynamic> data) {
    final type = data['type'];

    if (type == 'ping' || type == 'pong' || type == 'join') return;

    // Fallback: some servers send presence on the normal message channel.
    if (type == 'presence') {
      _handlePresence(data);
      return;
    }

    // The server relays a message only to the OTHER participant, so this is a
    // RECEIVER bubble. _isMine() only returns true here if the message came
    // from MY OWN other device.
    final newMsg = Map<String, dynamic>.from(data);
    newMsg['isMe'] = _isMine(newMsg);

    final bool alreadyExists = chats.any((c) {
      if (data['id'] != null && c['id'] != null) {
        return c['id'].toString() == data['id'].toString();
      }
      return _isMine(c) == newMsg['isMe'] &&
          c['message'] == data['message'] &&
          c['time'] == data['time'];
    });

    if (!alreadyExists) {
      setState(() => chats.add(newMsg));
      _scrollToBottom();
    }
  }

  // ───────────────────────── Polling ─────────────────────────
  void _startRealtimePolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!mounted || _expiredNotifier.value) {
        timer.cancel();
        return;
      }
      getMessage(refresh: false, silent: true);
    });
  }

  void _stopRealtimePolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  // ───────────────────────── Expiry validation ─────────────────────────

  /// Builds a DateTime from "HH:mm[:ss]", using the same timezone
  /// (UTC or local) as ServerClock.now() so the comparison is consistent.
  DateTime? _timeToDateTime(String? s, {DateTime? baseDate}) {
    if (s == null || s.trim().isEmpty) return null;

    final parts = s.trim().split(':');
    if (parts.length < 2) return null;

    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final sec = parts.length > 2
        ? int.tryParse(parts[2].split('.').first) ?? 0
        : 0;
    if (h == null || m == null) return null;

    final base = baseDate ?? ServerClock.now();
    return base.isUtc
        ? DateTime.utc(base.year, base.month, base.day, h, m, sec)
        : DateTime(base.year, base.month, base.day, h, m, sec);
  }

  /// Reads `request_time` from the chat row passed in from the chat list.
  DateTime? _expiryOf() {
    final raw = widget.data?['request_time'] ?? widget.data?['requested_time'];
    if (raw == null) return null;

    if (raw is DateTime) return raw;

    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty) return null;
      return DateTime.tryParse(s) ?? _timeToDateTime(s);
    }

    if (raw is num) {
      return raw > 1e12
          ? DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(
              raw.toInt() * 1000,
              isUtc: true,
            );
    }

    return null;
  }

  /// Re-checks the clock. Returns true if the chat is expired.
  bool _evaluateExpiry() {
    final expiry = _expiryOf();

    if (expiry == null) {
      // No request_time -> no time limit.
      _remainingNotifier.value = null;
      _expiredNotifier.value = false;
      return false;
    }

    final now = ServerClock.now();
    final expired = now.isAfter(expiry);
    final diff = expiry.difference(now);

    _remainingNotifier.value = diff.isNegative ? Duration.zero : diff;

    if (expired && !_expiredNotifier.value) {
      _expiredNotifier.value = true;
      _onSessionExpired();
    } else if (!expired) {
      _expiredNotifier.value = false;
    }

    return expired;
  }

  void _startExpiryTimer() {
    _expiryTimer?.cancel();
    _expiryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _evaluateExpiry();
    });
  }

  /// Called once when the session flips to expired.
  void _onSessionExpired() {
    _expiryTimer?.cancel();
    _expiryTimer = null;

    _stopRealtimePolling();

    // Drop anything staged but not sent, and close the keyboard.
    _stagedAttachments.clear();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// Gate used by every action that sends something. Returns true (and tells
  /// the user) when the chat is expired, so the caller must stop.
  bool _blockIfExpired() {
    if (!_evaluateExpiry()) return false;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This chat session has expired.'),
          backgroundColor: expiredRed,
        ),
      );
    }
    return true;
  }

  /// "Xm Ys left" / "Xs left" / "Expired"
  String _formatRemaining(Duration d) {
    if (d.inSeconds <= 0) return 'Expired';
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (m > 0) return '${m}m ${s}s left';
    return '${s}s left';
  }

  // ───────────────────────── Messages ─────────────────────────

  /// true  -> SENDER bubble   (right side, navy)
  /// false -> RECEIVER bubble (left side, grey)
  bool _isMine(Map m, [Map<String, dynamic> parsed = const {}]) {
    // 1) Who wrote it, by role.
    final role =
        (parsed['role'] ??
                m['role'] ??
                _extractRoleFromField(m['client_message']))
            ?.toString()
            .trim();
    if (role != null && role.isNotEmpty) return role == _myRole;

    // 2) Server-verified sender id (socket messages)
    final sid = toInt(m['sender_id']);
    if (sid > 0 && _myUserId > 0) return sid == _myUserId;

    // 3) Flag set locally when I add my own optimistic bubble
    return m['isMe'] == true;
  }

  Future<void> getMessage({bool refresh = true, bool silent = false}) async {
    if (refresh && !silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        chats = [];
      });
    }

    try {
      final currentlawyer_id = lawyer_id > 0 ? lawyer_id : _resolvedlawyer_id;
      final currentClientId = client_id > 0 ? client_id : _resolvedClientId;
      if (currentlawyer_id == 0 || currentClientId == 0) return;

      final response = await _api.post('/chatList/messages', {
        'lawyer_id': currentlawyer_id,
        'client_id': currentClientId,
        'page': 1,
        'page_size': 50,
      });
      if (!mounted) return;

      if (response.statusCode == 200 && response.data != null) {
        final rows = (response.data as List?) ?? [];
        final serverChats = rows
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        final pending = chats.where((c) => c['pending'] == true).toList();
        final newChat = [...serverChats, ...pending];

        final bool hasChanges =
            newChat.length != chats.length ||
            jsonEncode(newChat) != jsonEncode(chats);

        if (hasChanges) {
          final previousCount = chats.length;
          setState(() => chats = newChat);

          if (newChat.length > previousCount || refresh) {
            _scrollToBottom();
          }
        }
      }
    } catch (e) {
      if (!silent && mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickAndAttachFile() async {
    if (_isPickingFile || _isSending) return;

    // Don't even open the picker for an expired chat.
    if (_blockIfExpired()) return;

    setState(() => _isPickingFile = true);

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'png', 'jpg', 'jpeg'],
        allowMultiple: true,
      );
      if (files?.files.isEmpty ?? true) return;

      final picked = <Map<String, dynamic>>[];
      for (final file in files!.files) {
        if (file.path == null) continue;
        picked.add({'path': file.path!, 'name': file.name});
      }

      setState(() => _stagedAttachments.addAll(picked));

      if (mounted) setState(() => _isPickingFile = false);
      await _sendTextMessage(); // shows the bubble instantly, then uploads
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not attach file: $e')));
      }
    } finally {
      if (mounted) setState(() => _isPickingFile = false);
    }
  }

  Future<void> _sendTextMessage() async {
    final text = _controller.text.trim();
    if ((text.isEmpty && _stagedAttachments.isEmpty) || _isSending) return;

    // The session may have expired since the screen was opened.
    if (_blockIfExpired()) {
      if (mounted) setState(() => _stagedAttachments.clear());
      return;
    }

    _controller.clear();
    setState(() => _isSending = true);

    // Snapshot staged files, then clear staging right away
    final attachmentsToSend = List<Map<String, dynamic>>.from(
      _stagedAttachments,
    );

    // Send only latest text (or attachment path if no text)
    final latestText = text.isNotEmpty
        ? text
        : (attachmentsToSend.isNotEmpty
              ? attachmentsToSend.last['path'] as String
              : '');

    // ── SENDER bubble (right side, navy) ──
    final tempMsg = <String, dynamic>{
      'last_message': latestText,
      'message': text,
      'client_message': text,
      'attachments': attachmentsToSend
          .map((a) => {'path': a['path'], 'name': a['name']})
          .toList(),
      'lawyer_id': lawyer_id,
      'lawyer_name': lawyer_name,
      'client_id': client_id,
      'client_name': client_name,
      'role': _myRole,
      'sender_id': _myUserId,
      'time': _currentTime(),
      'isMe': true,
    };

    setState(() {
      chats.add(tempMsg);
      _stagedAttachments.clear();
    });
    _scrollToBottom();

    try {
      final fileParts = <dio.MultipartFile>[];
      for (final a in attachmentsToSend) {
        fileParts.add(
          await dio.MultipartFile.fromFile(
            a['path'] as String,
            filename: a['name'] as String?,
          ),
        );
      }

      final chatIdValue = '${widget.data?['id'] ?? _activeChatId ?? ''}';

      final formData = dio.FormData.fromMap({
        'chat_id': _activeChatId ?? chatIdValue,
        'chatId': chatIdValue,
        'client_id': client_id,
        'lawyer_id': lawyer_id,
        'lawyer_name': lawyer_name,
        'client_name': client_name,
        'role': _myRole,
        'timestamp': DateTime.now().toUtc().toIso8601String(),

        // text fields ONLY when the user typed something
        if (text.isNotEmpty) ...{
          'client_message':
              '{text: $text, lawyer_id: $lawyer_id, '
              'lawyer_name: $lawyer_name, client_id: $client_id, '
              'client_name: $client_name, role: $_myRole, isMe: true}',
          'last_message': text,
          'message': text,
        },

        if (fileParts.isNotEmpty) 'documents': fileParts,
      });

      // Errors are not swallowed: the catch below removes the temp bubble
      await _api.postForm('/chatList/upload', formData);

      tempMsg['pending'] = false;

      final wsText = text.isNotEmpty
          ? text
          : '📎 ${attachmentsToSend.isNotEmpty ? attachmentsToSend.last['name'] : ''}';

      _wsService.sendMessage({
        'chat_id': _activeChatId,
        'chatId': chatIdValue,
        'lawyer_id': lawyer_id,
        'client_id': client_id,
        'role': _myRole,
        'message': wsText,
        'last_message': wsText,
        'time': _currentTime(),
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });

      // Replaces the temp bubble with the saved row
      getMessage(refresh: false, silent: true);
    } catch (e) {
      if (mounted) {
        setState(() => chats.remove(tempMsg));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to send: ${e.toString().replaceAll("Exception: ", "")}',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
      _scrollToBottom();
    }
  }

  String _resolveFileUrl(String path) {
    final base = Uri.parse(ApiClient.resolveBaseUrl());

    if (path.startsWith('http://') || path.startsWith('https://')) {
      // Keep the path, swap in the current host and port. This fixes URLs
      // saved with localhost, 10.0.2.2 or an old LAN IP.
      final u = Uri.parse(path);
      return u
          .replace(scheme: base.scheme, host: base.host, port: base.port)
          .toString();
    }

    final clean = path.startsWith('/') ? path.substring(1) : path;
    return '${base.origin}/$clean';
  }

  // ───────────────────────── Message parsing ─────────────────────────

  /// Extracts the `role` value from a stringified Dart-map or JSON.
  String? _extractRoleFromField(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map) return raw['role']?.toString();

    final s = raw.toString();

    try {
      final decoded = json.decode(s);
      if (decoded is List && decoded.isNotEmpty) {
        return _extractRoleFromField(decoded.last);
      }
      if (decoded is Map) return decoded['role']?.toString();
      if (decoded is String) {
        final match = RegExp(
          r'role:\s*([^,{}]+?)(?=,\s*\w+:|\})',
        ).firstMatch(decoded);
        return match?.group(1)?.trim();
      }
    } catch (_) {}

    final match = RegExp(r'role:\s*([^,{}]+?)(?=,\s*\w+:|\})').firstMatch(s);
    return match?.group(1)?.trim();
  }

  /// Parses a single message item: a Map, a JSON string, or a
  /// Dart-map-style string like `{text: hi, role: client, isMe: true}`.
  Map<String, dynamic> _parseLooseItem(dynamic raw) {
    if (raw == null) return {};
    if (raw is Map) return Map<String, dynamic>.from(raw);

    final s = raw.toString().trim();
    if (s.isEmpty) return {};

    try {
      final decoded = json.decode(s);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      if (decoded is String) return _parseLooseItem(decoded);
    } catch (_) {}

    if (s.startsWith('{') && s.endsWith('}')) {
      final Map<String, dynamic> map = {};
      final matches = RegExp(
        r'(\w+):\s*([^,{}]+?)(?=,\s*\w+:|\})',
      ).allMatches(s);
      for (final m in matches) {
        map[m.group(1)!.trim()] = m.group(2)!.trim();
      }
      return map;
    }

    return {'text': s};
  }

  String _extractLatestText(dynamic raw) {
    if (raw == null) return '';

    if (raw is Map) return raw['text']?.toString() ?? '';

    if (raw is List) {
      for (final item in raw.reversed) {
        final t = _extractLatestText(item);
        if (t.trim().isNotEmpty) return t;
      }
      return '';
    }

    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty) return '';

      try {
        return _extractLatestText(json.decode(s));
      } catch (_) {}

      final matches = RegExp(r'text:\s*([^,{}]+?)(?=,\s*\w+:|\})')
          .allMatches(s)
          .map((m) => m.group(1)!.trim())
          .where((t) => t.isNotEmpty)
          .toList();

      if (matches.isNotEmpty) return matches.last;

      if (!s.startsWith('{') && !s.startsWith('[')) return s;

      return '';
    }

    return raw.toString();
  }

  List<dynamic> _flattenMessages(dynamic raw) {
    if (raw == null) return [];

    dynamic data = raw;

    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
        try {
          data = jsonDecode(trimmed);
        } catch (_) {
          return [data];
        }
      } else {
        return [data];
      }
    }

    if (data is List) {
      final result = <dynamic>[];
      for (final el in data) {
        result.addAll(_flattenMessages(el));
      }
      return result;
    }

    return [data];
  }

  bool _isImage(String? path) {
    if (path == null || path.trim().isEmpty) return false;
    final clean = path.split('?').first.toLowerCase();
    return clean.endsWith('.png') ||
        clean.endsWith('.jpg') ||
        clean.endsWith('.jpeg') ||
        clean.endsWith('.gif') ||
        clean.endsWith('.webp') ||
        clean.endsWith('.bmp');
  }

  bool _isLocalDevicePath(String s) {
    final p = s.trim();
    return p.startsWith('/data/') ||
        p.startsWith('/storage/') ||
        p.startsWith('file://') ||
        p.contains('/cache/file_picker/');
  }

  bool _isFileItem(Map p) => p['fileUrl'] != null || p['file_url'] != null;

  void _onPayPressed() {
    var encoder = const JsonEncoder.withIndent('  ');
    print('payment pressed: ${encoder.convert(widget.data!['lawyer_id'])}');

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentScreen(
          lawyerData: {
            ...?widget.data,
            'id': widget.data?['lawyer_id'],
            'lawyer_id': widget.data?['lawyer_id'],
          },
        ),
      ),
    );
  }

  // ───────────────────────── Build ─────────────────────────
  @override
  Widget build(BuildContext context) {
    final lawyerName =
        widget.lawyerName ??
        (widget.data?['full_name'] ??
                widget.data?['name'] ??
                widget.data?['lawyer_name'] ??
                '')
            .toString()
            .trim();
    final lawyerSpecialty = widget.lawyerSpecialty ?? 'Family Law Attorney';
    final avatarUrl = widget.lawyerAvatarUrl ?? '';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const MainScreen()),
          (route) => false,
        );
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              _buildAppBar(),

              // Contact header: swapped for the expired tile when the session
              // expires, live, when the timer runs out.
              ValueListenableBuilder<bool>(
                valueListenable: _expiredNotifier,
                builder: (context, expired, _) {
                  if (expired) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildExpiredTile(
                          name: lawyerName,
                          avatar: avatarUrl,
                          lastMessage: _extractLatestText(
                            widget.data?['last_message'],
                          ),
                          role: lawyerSpecialty,
                        ),
                        if (_myRole == 'client') _buildPaymentBanner(),
                      ],
                    );
                  }

                  return _buildContactHeader(
                    lawyerName,
                    lawyerSpecialty,
                    avatarUrl,
                  );
                },
              ),

              // Orange countdown banner (last 2 minutes only)
              _buildExpiryBanner(),

              // Messages
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: navy),
                      )
                    : _errorMessage != null && chats.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 40,
                                color: Colors.redAccent,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Error: $_errorMessage',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 14),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => getMessage(refresh: true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: navy,
                                ),
                                child: const Text(
                                  'Retry',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        itemCount: chats.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _buildBubble(chats[index]),
                          );
                        },
                      ),
              ),

              // Input bar: swapped for a locked bar once the chat expires
              ValueListenableBuilder<bool>(
                valueListenable: _expiredNotifier,
                builder: (context, expired, _) {
                  return expired && _myRole == 'client'
                      ? _buildExpiredInputBar()
                      : _buildInputBar();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- App bar (navy) ----------
  Widget _buildAppBar() {
    return Container(
      width: double.infinity,
      color: navy,
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 16),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const Expanded(
            child: Column(
              children: [
                Text(
                  'Consultation',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Chat with Lawyer',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: () => getMessage(refresh: true),
          ),
        ],
      ),
    );
  }

  // ---------- Contact header (active session) ----------
  Widget _buildContactHeader(String name, String specialty, String avatarUrl) {
    final hasAvatar = avatarUrl.isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFF1F2F6))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFE0E0E0),
                backgroundImage: hasAvatar ? NetworkImage(avatarUrl) : null,
                child: !hasAvatar
                    ? const Icon(Icons.person, color: Colors.black45, size: 24)
                    : null,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _showOnlineDot ? onlineGreen : Colors.grey,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, size: 16, color: verifiedBlue),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  specialty,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: _showOnlineDot ? onlineGreen : Colors.grey,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        _presenceLabel, // Connecting... / Online / Last seen ...
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: _showOnlineDot ? onlineGreen : Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Expired tile (replaces the contact header) ----------
  Widget _buildExpiredTile({
    required String name,
    required String avatar,
    required String lastMessage,
    required String role,
  }) {
    return Opacity(
      opacity: 0.75,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This chat session has expired.')),
          );
        },
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: const Color(0xFFE2E8F0),
          backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
          child: avatar.isEmpty
              ? const Icon(Icons.person, color: navy, size: 28)
              : null,
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: Color(0xFF1A202C),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: expiredRed,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Expired',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            lastMessage.isNotEmpty ? lastMessage : role,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ),
      ),
    );
  }

  // ---------- Expiry banner (last 2 minutes) ----------
  Widget _buildExpiryBanner() {
    return ValueListenableBuilder<bool>(
      valueListenable: _expiredNotifier,
      builder: (context, expired, _) {
        return ValueListenableBuilder<Duration?>(
          valueListenable: _remainingNotifier,
          builder: (context, remaining, _) {
            final expiringSoon =
                !expired &&
                remaining != null &&
                remaining.inSeconds > 0 &&
                remaining.inMinutes < 2;

            if (!expiringSoon) return const SizedBox.shrink();

            const color = warnOrange;

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chat expires ${_formatRemaining(remaining)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ---------- Payment banner (expired session) ----------
  Widget _buildPaymentBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: navy.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: navy.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.payments_outlined,
            size: 22,
            color: Colors.lightGreen,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Session expired',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: navy,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Make a payment to continue this consultation.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _onPayPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: const Text('Pay now', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  // ---------- Chat bubble ----------
  Widget _buildBubble(Map<dynamic, dynamic> m) {
    final dynamic rawContent =
        m['last_message'] ??
        m['message'] ??
        m['text'] ??
        m['content'] ??
        (m['client_message'] is String ? m['client_message'] : '');

    final List<Map<String, dynamic>> items = _flattenMessages(
      rawContent,
    ).map((e) => _parseLooseItem(e)).toList();

    // Files just picked on THIS device (optimistic bubble)
    final List<String> localAttachments = [];
    if (m['attachments'] is List) {
      for (final a in m['attachments']) {
        if (a is Map && a['path'] != null) {
          localAttachments.add(a['path'].toString());
        }
      }
    }

    if (items.isEmpty && localAttachments.isEmpty) {
      return const SizedBox.shrink();
    }

    // File objects have no role, so borrow it from the nearest text entry
    String? ownRole(int i) {
      final r = items[i]['role']?.toString().trim();
      return (r != null && r.isNotEmpty) ? r : null;
    }

    String? roleAt(int i) {
      final own = ownRole(i);
      if (own != null) return own;
      for (var j = i + 1; j < items.length; j++) {
        final r = ownRole(j);
        if (r != null) return r;
        if (!_isFileItem(items[j])) break;
      }
      for (var j = i - 1; j >= 0; j--) {
        final r = ownRole(j);
        if (r != null) return r;
        if (!_isFileItem(items[j])) break;
      }
      return null;
    }

    BorderRadius radiusFor(bool isMe) => BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(isMe ? 16 : 4),
      bottomRight: Radius.circular(isMe ? 4 : 16),
    );

    // WhatsApp style: mine -> right, theirs -> left
    Widget wrap(bool isMe, Widget child) => Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(padding: const EdgeInsets.only(bottom: 6), child: child),
    );

    final List<Widget> bubbles = [];
    bool lastIsMe = _isMine(m);

    // ---- local optimistic files ----
    for (final path in localAttachments) {
      final isMe = _isMine(m);
      lastIsMe = isMe;
      final radius = radiusFor(isMe);
      bubbles.add(
        wrap(
          isMe,
          _isImage(path)
              ? _imageBubble(path, radius)
              : _fileBubble(
                  path,
                  isMe ? navy : bubbleGrey,
                  isMe ? Colors.white : Colors.black87,
                  radius,
                ),
        ),
      );
    }

    // ---- entries from the database ----
    for (var i = 0; i < items.length; i++) {
      final parsed = items[i];
      final role = roleAt(i);
      final bool isMe = role != null ? role == _myRole : _isMine(m, parsed);
      final radius = radiusFor(isMe);

      // A) uploaded file
      if (_isFileItem(parsed)) {
        final url = (parsed['fileUrl'] ?? parsed['file_url']).toString();
        final looksImage =
            _isImage(url) || _isImage(parsed['fileName']?.toString());
        lastIsMe = isMe;

        bubbles.add(
          wrap(
            isMe,
            looksImage
                ? _imageBubble(url, radius)
                : _fileBubble(
                    url,
                    isMe ? navy : bubbleGrey,
                    isMe ? Colors.white : Colors.black87,
                    radius,
                  ),
          ),
        );
        continue;
      }

      // B) text entry
      final String text = (parsed['text']?.toString() ?? '').trim();
      if (text.isEmpty) continue;

      // Old rows saved the picker path as text. It is dead after clear data
      // or uninstall, and the real file is the fileUrl entry, so skip it.
      if (_isLocalDevicePath(text)) continue;

      lastIsMe = isMe;
      bubbles.add(
        wrap(
          isMe,
          _textBubble(
            text,
            isMe ? navy : bubbleGrey,
            isMe ? Colors.white : Colors.black87,
            radius,
          ),
        ),
      );
    }

    if (bubbles.isEmpty) return const SizedBox.shrink();

    final String timeStr = (m['time'] ?? '').toString();

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch, // let each Align decide its side
      children: [
        ...bubbles,
        if (timeStr.isNotEmpty)
          Align(
            alignment: lastIsMe ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    timeStr,
                    style: const TextStyle(fontSize: 11, color: Colors.black38),
                  ),
                  if (lastIsMe) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.done_all, size: 14, color: Colors.black38),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _textBubble(
    String text,
    Color bubbleColor,
    Color textColor,
    BorderRadius radius,
  ) {
    final tex = _extractLatestText(text);
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.75,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: bubbleColor, borderRadius: radius),
      child: Text(
        tex,
        style: TextStyle(color: textColor, fontSize: 14, height: 1.4),
      ),
    );
  }

  Widget _fileBubble(String path, Color bg, Color fg, BorderRadius radius) {
    final name = path.split('?').first.split(RegExp(r'[\\/]')).last;
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.75,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: radius),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.insert_drive_file, color: fg, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageBubble(String filePath, BorderRadius radius) {
    final bool isHttp = filePath.startsWith('http');
    final localFile = File(filePath);
    final bool isLocal = !isHttp && localFile.existsSync();
    final resolved = isLocal ? filePath : _resolveFileUrl(filePath);

    return ClipRRect(
      borderRadius: radius,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.65,
          maxHeight: 240,
        ),
        child: isLocal
            ? Image.file(localFile, fit: BoxFit.cover)
            : Image.network(
                resolved,
                fit: BoxFit.cover,
                headers: {'Authorization': 'Bearer ${users['token']}'},
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    width: 160,
                    height: 160,
                    color: bubbleGrey,
                    child: const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 160,
                    height: 160,
                    color: bubbleGrey,
                    child: const Icon(
                      Icons.broken_image,
                      color: Colors.black26,
                    ),
                  );
                },
              ),
      ),
    );
  }

  // ---------- Input bar (active session) ----------
  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFECECEC))),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _isPickingFile ? null : _pickAndAttachFile,
            icon: _isPickingFile
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.attach_file, color: Colors.black45),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: bubbleGrey,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendTextMessage(),
                decoration: const InputDecoration(
                  hintText: 'Type your message...',
                  hintStyle: TextStyle(color: Colors.black38, fontSize: 14),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sendTextMessage,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: navy,
                shape: BoxShape.circle,
              ),
              child: _isSending
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.arrow_upward,
                      color: Colors.white,
                      size: 20,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Input bar (expired session) ----------
  Widget _buildExpiredInputBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: const BoxDecoration(
        color: Color(0xFFF7F8FA),
        border: Border(top: BorderSide(color: Color(0xFFECECEC))),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline, size: 18, color: Colors.black45),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              'This chat session has expired. You can no longer send messages.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }
}
