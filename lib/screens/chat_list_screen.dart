import 'dart:async';

import 'package:flutter/material.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/screens/findLawyer.dart';
import 'package:vancroft/screens/payment.dart';
import 'package:vancroft/services.dart/chatService.dart';
import 'package:vancroft/services.dart/presenceService.dart';
import 'package:vancroft/utilities/appClient.dart';
import 'package:vancroft/utilities/formatCurrency.dart';
import 'package:vancroft/utilities/serverClock.dart';
import 'package:vancroft/utilities/shared_pref.dart';
import 'dart:convert';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  static const Color navy = Color(0xFF10253B);
  final ApiClient _api = ApiClient();

  final ChatService _chatService = ChatService();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _allChats = [];
  List<Map<String, dynamic>> _filteredChats = [];
  Map<String, dynamic> userData = {};
  Map<String, dynamic> submitData = {};

  bool _isLoading = true;
  String? _errorMessage;
  var now;

  /// Timer that ticks every second for real-time expiry countdown
  Timer? _expiryTimer;

  @override
  void initState() {
    super.initState();
    getCompareed();
    _loadChats();
    // Tick every second so expiry badges update in real-time
    _expiryTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void getCompareed() {
    ServerClock.refreshIfStale(); // background, non-blocking

    final n = ServerClock.now();
    if (!mounted) return;
    setState(() {
      now = DateTime(n.year, n.month, n.day, n.hour, n.minute);
    });
    //  now = DateTime(n.year, n.month, n.day, n.hour, n.minute);
  }

  int? _otherUserId(Map<String, dynamic> chat) {
    final isLawyerView = userData['role'] == 'lawyer';
    final raw = isLawyerView
        ? (chat['client_user_id'] ??
              chat['client_id'] ??
              chat['user_id'] ??
              chat['participant_id'])
        : (chat['lawyer_user_id'] ??
              chat['lawyer_id'] ??
              chat['user_id'] ??
              chat['participant_id']);
    return int.tryParse('$raw');
  }

  void _showExpiredPaymentSheet({
    required Map<String, dynamic> chat,
    required String name,
    required String avatar,
    required String role,
  }) {
    final rawPrice = chat['lawyer_price'];

    final lawyerData = <String, dynamic>{
      ...chat,
      'id': chat['lawyer_id'] ?? chat['id'],
      'lawyer_id': chat['lawyer_id'] ?? chat['id'],
      'username':
          chat['lawyer_name'] ?? chat['username'] ?? chat['name'] ?? name,
      'name': chat['lawyer_name'] ?? chat['name'] ?? name,
      if (rawPrice != null) 'price': rawPrice,
      'skill': chat['description'] ?? chat['skill'] ?? role,
    };

    const sheetBg = Color(0xFFF4F4F5);
    const subtitleColor = Color(0xFF9A9AA0);
    bool keepHistory = true; // local toggle state (see note below)

    showModalBottomSheet(
      context: context,
      backgroundColor:
          Colors.transparent, // lets the card "float" like the mock
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: BorderRadius.circular(32),
            ),
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Close (X)
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(sheetContext),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.close,
                            size: 26,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),

                    // Overlapping avatars
                    Center(
                      child: SizedBox(
                        width: 92,
                        height: 56,
                        child: Stack(
                          children: [
                            Positioned(
                              left: 0,
                              child: CircleAvatar(
                                radius: 28,
                                backgroundColor: const Color(0xFF2B2B2B),
                                backgroundImage: avatar.isNotEmpty
                                    ? NetworkImage(avatar)
                                    : null,
                                child: avatar.isEmpty
                                    ? Text(
                                        name.isNotEmpty
                                            ? name[0].toUpperCase()
                                            : 'L',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            Positioned(
                              left: 36,
                              child: Container(
                                width: 56,
                                height: 56,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE6E6E8),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: sheetBg, width: 3),
                                ),
                                child: const Text(
                                  '⏳',
                                  style: TextStyle(fontSize: 26),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Title
                    const Text(
                      'Chat Session Expired',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Subtitle
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: subtitleColor,
                        ),
                        children: [
                          TextSpan(
                            text: name.isNotEmpty
                                ? 'Your consultation with $name has ended. '
                                : 'Your consultation has ended. ',
                          ),
                          if (rawPrice != null) ...[
                            const TextSpan(text: 'Pay '),
                            TextSpan(
                              text: '${CurrencyFormatter.idr.format(rawPrice)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(text: ' to continue chatting.'),
                          ] else
                            const TextSpan(text: 'Pay to continue chatting.'),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),

                    // Switch row (same layout as the mock)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Keep chat history',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'You can still read your previous messages after the session ends.',
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.35,
                                  color: subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Switch(
                          value: keepHistory,
                          activeColor: Colors.white,
                          activeTrackColor: navy,
                          onChanged: (v) =>
                              setSheetState(() => keepHistory = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Primary button
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          // Navigator.pop(sheetContext);

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PaymentScreen(
                                price: rawPrice != null ? 'Rp.$rawPrice' : null,
                                lawyerData: lawyerData,
                              ),
                            ),
                          ).then((_) => _loadChats());
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Pay Now',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  bool _isChatOnline(Map<String, dynamic> chat, [Set<int>? onlineIds]) {
    // 1. Check realtime presence if other user's id is known
    final otherId = _otherUserId(chat);
    if (otherId != null) {
      final ids = onlineIds ?? _presence.online.value;
      if (ids.contains(otherId)) {
        return true;
      }
    }

    // 2. Check from list data
    final isLawyerView = userData['role'] == 'lawyer';
    final raw =
        chat['is_online'] ??
        chat['isOnline'] ??
        chat['online'] ??
        chat['status'] ??
        (isLawyerView
            ? (chat['client_is_online'] ??
                  chat['client_status'] ??
                  chat['client_online'])
            : (chat['lawyer_is_online'] ??
                  chat['lawyer_status'] ??
                  chat['lawyer_online']));

    if (raw == null) return false;
    if (raw is bool) return raw;
    if (raw is num) return raw == 1;
    final str = raw.toString().trim().toLowerCase();
    return str == '1' || str == 'true' || str == 'online';
  }

  String _extractLastMessage(dynamic rawLastMessage) {
    if (rawLastMessage == null) return '';

    try {
      // Step 1: outer layer is valid JSON — a List<String>
      final List<dynamic> messages = rawLastMessage is String
          ? jsonDecode(rawLastMessage)
          : (rawLastMessage is List ? rawLastMessage : []);

      if (messages.isEmpty) return '';

      // Step 2: take the last message string, e.g. "{text: halo, lawyer_id: 12, ...}"
      final lastEntry = messages.last.toString();

      // Step 3: extract just the "text: ..." value with a regex
      // matches everything between "text:" and the next ", key:" pattern
      final match = RegExp(r'text:\s*(.*?),\s*\w+:').firstMatch(lastEntry);
      if (match != null) {
        return match.group(1)?.trim() ?? '';
      }

      // fallback: if regex fails, just show the raw entry
      return lastEntry;
    } catch (e) {
      return '';
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Parses request_time into a UTC DateTime.
  /// Strings without a timezone are assumed to be UTC (server time).
  /// If your backend sends local (WIB) time instead, use
  /// DateTime(e.year, e.month, e.day, e.hour, e.minute, e.second).toUtc()
  /// in place of DateTime.utc(...) below.
  /// Builds a DateTime from "HH:mm[:ss]", using the same timezone
  /// (UTC or local) as ServerClock.now() so the comparison is consistent.
  DateTime? timeToDateTime(String? s, {DateTime? baseDate}) {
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

  Duration? _remainingTime(Map<String, dynamic> chat) {
    final expiry = _expiryOf(chat);
    if (expiry == null) return null;

    final diff = expiry.difference(ServerClock.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Returns a date-only DateTime (00:00) in WIB.
  DateTime? _parseDateOnly(dynamic value) {
    if (value == null) return null;

    DateTime? d;
    if (value is DateTime) {
      d = value;
    } else if (value is String) {
      final s = value.trim();

      // Plain "yyyy-MM-dd" -> no timezone problem, use as is
      final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
      if (m != null) {
        return DateTime(
          int.parse(m.group(1)!),
          int.parse(m.group(2)!),
          int.parse(m.group(3)!),
        );
      }

      d = DateTime.tryParse(s);
    }
    if (d == null) return null;

    // UTC timestamp (ends with Z) -> shift to WIB (UTC+7) before taking the day
    if (d.isUtc) d = d.add(const Duration(hours: 7));

    return DateTime(d.year, d.month, d.day);
  }

  /// true when the current time is past request_time
  /// Converts [d] into the same "zone" as ServerClock.now() (UTC or local)
  /// so comparisons are consistent.
  DateTime _toClockZone(DateTime d) {
    final clock = ServerClock.now();
    if (d.isUtc == clock.isUtc) return d;

    // No offset in the original string (parsed as local) -> treat the
    // numbers as server time and rebuild them in the clock's zone.
    if (!d.isUtc) {
      return clock.isUtc
          ? DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second)
          : d;
    }
    // d is UTC but the clock is local
    return d.toLocal();
  }

  DateTime? _expiryOf(Map<String, dynamic> chat) {
    // request_time = full datetime (client endpoint) OR time only (lawyer endpoint)
    final raw = chat['request_time'] ?? chat['request_time_only'];

    if (raw == null) return null;

    if (raw is DateTime) return _toClockZone(raw);

    if (raw is num) {
      return raw > 1e12
          ? DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(
              raw.toInt() * 1000,
              isUtc: true,
            );
    }

    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty) return null;

      // 1. Full date-time string -> already contains the date
      final full = DateTime.tryParse(s);
      if (full != null) return _toClockZone(full);

      // 2. Time-only string ("HH:mm[:ss]") -> take the DATE from the chat
      final created = _parseDate(
        chat['request_updated_at'],
      ); // change field if needed
      final clock = ServerClock.now();

      // Use the chat's date (fallback to today if missing)
      final baseDate = created ?? clock;
      final base = clock.isUtc
          ? DateTime.utc(baseDate.year, baseDate.month, baseDate.day)
          : DateTime(baseDate.year, baseDate.month, baseDate.day);

      var expiry = timeToDateTime(s, baseDate: base);
      if (expiry == null) return null;

      // If the expiry time is earlier than the creation time, the session
      // crossed midnight (e.g. created 23:50, expires 00:20) -> next day.
      if (created != null) {
        final createdInZone = clock.isUtc
            ? DateTime.utc(
                created.year,
                created.month,
                created.day,
                created.hour,
                created.minute,
                created.second,
              )
            : DateTime(
                created.year,
                created.month,
                created.day,
                created.hour,
                created.minute,
                created.second,
              );
        if (expiry.isBefore(createdInZone)) {
          expiry = expiry.add(const Duration(days: 1));
        }
      }
      return expiry;
    }

    return null;
  }

  /// true when now (server clock) is past the full expiry date-time
  bool _isExpired(Map<String, dynamic> chat) {
    final expiry = _expiryOf(chat);
    if (expiry == null) return false;
    return ServerClock.now().isAfter(expiry);
  }

  /// Formats remaining duration as "Xm Ys" or "Xs"
  String _formatRemaining(Duration d) {
    if (d.inSeconds <= 0) return 'Expired';
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (m > 0) return '${m}m ${s}s left';
    return '${s}s left';
  }

  var data = {};

  Widget _buildExpiredTile({
    required Map<String, dynamic> chat,
    required String name,
    required String avatar,
    required String lastMessage,
    required String role,
  }) {
    const red = Color(0xFFE53E3E);

    return Opacity(
      opacity: 0.75,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: () => {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatScreen(
                chatId: '${chat['id']}',
                lawyer_id: '${chat['lawyer_id']}',
                data: chat,

                lawyerName: name,
                lawyerSpecialty: role,
                lawyerAvatarUrl: avatar,
                isOnline: false,
              ),
            ),
          ),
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
                color: red,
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
        trailing: TextButton(
          onPressed: () => _showExpiredPaymentSheet(
            chat: chat,
            name: name,
            avatar: avatar,
            role: role,
          ),
          style: TextButton.styleFrom(
            backgroundColor: navy,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: const Text(
            'Pay',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Future<void> _loadChats() async {
    final SharePreferences sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();

    if (prefUser['user'] == null) {
      // No session -> bounce to login.
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LoginScreen()),
      );
      return;
    }
    final myId = int.tryParse('${prefUser['user']['id']}');
    if (myId != null) {
      _presence.connect(
        userId: myId,
        token:
            prefUser['token'] as String?, // use wherever your token is stored
      );
    }
    // ... rest unchanged until the successful response:
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      userData = prefUser['user'];
      _errorMessage = null;
    });

    if (prefUser['user']['role'] == "client") {
      data = {'client_id': prefUser['user']['id']};
    } else {
      data = {'lawyer_id': prefUser['user']['lawyer_id']};
    }

    try {
      final response = await _api.post("/chatList/LawyerMessages", data);

      //  print('response message ${response}');

      //response.data is the raw JSON payload (likely a List<dynamic>)
      final List<dynamic> rawList = response.data is List
          ? response.data
          : (response.data['rows'] ??
                []); // adjust key if API wraps it, e.g. {"data": [...]}
      //  final rawList = [];
      final chats = rawList
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .toList();
      var encoder = const JsonEncoder.withIndent('  ');
      print('response init chat: ${encoder.convert(chats)}');

      final otherUserIds = chats.map(_otherUserId).whereType<int>().toList();
      if (otherUserIds.isNotEmpty) {
        _presence.watch(otherUserIds);
      }

      if (!mounted) return;
      setState(() {
        _allChats = chats;
        _filterChats(_searchController.text);
        _isLoading = false;
      });
      print('chat $_allChats');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
    // Tell the server who is on screen
  }

  void _filterChats(String query) {
    if (query.trim().isEmpty) {
      _filteredChats = List.from(_allChats);
    } else {
      final q = query.toLowerCase();
      _filteredChats = _allChats.toList();
    }
  }

  final PresenceService _presence = PresenceService();
  String _formatTime(DateTime? date) {
    if (date == null) return '';
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) {
      final hour = date.hour == 0
          ? 12
          : (date.hour > 12 ? date.hour - 12 : date.hour);
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return weekdays[date.weekday - 1];
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: navy,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Consultations & Chats',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadChats,
          ),
        ],
      ),
      floatingActionButton: userData['role'] == 'client'
          ? FloatingActionButton.extended(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_comment_outlined),
              label: const Text('New Chat'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => FindLawyerScreen()),
                ).then((_) => _loadChats());
              },
            )
          : null,
      body: Column(
        children: [
          // Search box
          Container(
            padding: const EdgeInsets.all(14),
            color: navy,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  setState(() {
                    _filterChats(val);
                  });
                },
                decoration: const InputDecoration(
                  hintText: 'Search lawyer or conversation...',
                  hintStyle: TextStyle(fontSize: 14, color: Colors.grey),
                  prefixIcon: Icon(Icons.search, size: 20, color: Colors.grey),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),

          // Content
          Expanded(
            child: RefreshIndicator(onRefresh: _loadChats, child: _buildBody()),
          ),
        ],
      ),
    );
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: navy));
    }

    if (_errorMessage != null && _allChats.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 12),
              Text(
                'Failed to load chats:\n$_errorMessage',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black87, fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadChats,
                style: ElevatedButton.styleFrom(backgroundColor: navy),
                icon: const Icon(Icons.refresh, color: Colors.white, size: 16),
                label: const Text(
                  'Try Again',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredChats.isEmpty && userData['role']! == 'client') {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: navy.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline,
                  size: 40,
                  color: navy,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No conversations yet',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Start a consultation with a certified lawyer to receive legal assistance and advice.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.black54),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => FindLawyerScreen()),
                  ).then((_) => _loadChats());
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: navy,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.search, color: Colors.white, size: 18),
                label: const Text(
                  'Find a Lawyer',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_filteredChats.isEmpty && userData['role']! == 'lawyer') {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: navy.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline,
                  size: 40,
                  color: navy,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No conversations yet',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _filteredChats.length,
      separatorBuilder: (context, index) =>
          const Divider(height: 1, indent: 72, endIndent: 16),
      itemBuilder: (context, index) {
        final chat = _filteredChats[index];

        return _buildChatTile(chat);
      },
    );
  }

  Widget _buildChatTile(Map<String, dynamic> chat) {
    final isLawyerView = userData['role'] == 'lawyer';
    final participantName =
        (isLawyerView
                ? (chat['client_name'] ?? chat['name'])
                : (chat['lawyer_name'] ?? chat['name']))
            as String? ??
        '';
    final participantAvatar =
        (isLawyerView
                ? (chat['client_avatar_url'] ??
                      chat['avatar'] ??
                      chat['client_avatar'])
                : (chat['lawyer_avatar_url'] ??
                      chat['avatar'] ??
                      chat['lawyer_avatar']))
            as String? ??
        '';
    final unreadCount = int.tryParse('${chat['unread_count'] ?? 0}') ?? 0;
    final lastMessage = _extractLastMessage(chat['last_message']);
    final participantRole =
        chat['participantRole'] as String? ?? 'Consultation thread';
    print('title is expired ${chat['request_time']}');
    // --- Expiry validation ---
    if (_isExpired(chat) && userData['role'] == 'client') {
      return InkWell(
        onTap: () {},
        child: _buildExpiredTile(
          chat: chat,
          name: participantName,
          avatar: participantAvatar,
          lastMessage: lastMessage,
          role: participantRole,
        ),
      );
    }

    final remaining = _remainingTime(chat);
    final bool isExpiringSoon =
        remaining != null && remaining.inSeconds > 0 && remaining.inMinutes < 2;

    // --- Expiry calculation ---
    final bool isExpired = remaining != null && remaining.inSeconds <= 0;

    return ValueListenableBuilder<Set<int>>(
      valueListenable: _presence.online,
      builder: (context, onlineIds, _) {
        final isOnline = _isChatOnline(chat, onlineIds);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Expiry warning banner
            if (isExpiringSoon || isExpired)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isExpired
                      ? const Color(0xFFE53E3E).withOpacity(0.1)
                      : const Color(0xFFED8936).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isExpired
                        ? const Color(0xFFE53E3E).withOpacity(0.3)
                        : const Color(0xFFED8936).withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isExpired
                          ? Icons.error_outline
                          : Icons.warning_amber_rounded,
                      size: 16,
                      color: isExpired
                          ? const Color(0xFFE53E3E)
                          : const Color(0xFFED8936),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isExpired
                            ? 'Chat session has expired'
                            : 'Chat expires ${_formatRemaining(remaining!)}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isExpired
                              ? const Color(0xFFE53E3E)
                              : const Color(0xFFED8936),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              onTap: () {
                // Navigator.push(
                //   context,
                //   MaterialPageRoute(
                //     builder: (_) => ChatScreen(
                //       chatId: '${chat['id']}',
                //       lawyer_id: '${chat['lawyer_id']}',
                //       data: chat,

                //       lawyerName: participantName,
                //       lawyerSpecialty: participantRole,
                //       lawyerAvatarUrl: participantAvatar,
                //       isOnline: isOnline,
                //     ),
                //   ),
                // ).then((_) => _loadChats());
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      chatId: '${chat['id']}',
                      lawyer_id: '${chat['lawyer_id']}',
                      data: chat,

                      lawyerName: participantName,
                      lawyerSpecialty: participantRole,
                      lawyerAvatarUrl: participantAvatar,
                      isOnline: isOnline,
                    ),
                  ),
                ).then((_) => _loadChats());
              },
              leading: Stack(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xFFE2E8F0),
                    backgroundImage: participantAvatar.isNotEmpty
                        ? NetworkImage(participantAvatar)
                        : null,
                    child: participantAvatar.isEmpty
                        ? const Icon(Icons.person, color: navy, size: 28)
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: isOnline
                            ? const Color(0xFF2ECC71)
                            : const Color(0xFFB0B5BC),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            participantName,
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isOnline
                                ? const Color(
                                    0xFF2ECC71,
                                  ).withValues(alpha: 0.12)
                                : const Color(
                                    0xFFB0B5BC,
                                  ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: isOnline
                                      ? const Color(0xFF20B66B)
                                      : const Color(0xFF9BA1A8),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isOnline ? 'Online' : 'Offline',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: isOnline
                                      ? const Color(0xFF20B66B)
                                      : const Color(0xFF718096),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_formatTime(_parseDate(chat['created_at']))}',
                    style: TextStyle(
                      fontSize: 11,
                      color: unreadCount > 0 ? navy : Colors.black45,
                      fontWeight: unreadCount > 0
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        lastMessage.isNotEmpty ? lastMessage : participantRole,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: unreadCount > 0
                              ? Colors.black87
                              : Colors.black54,
                          fontWeight: unreadCount > 0
                              ? FontWeight.w500
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    // Expiry countdown badge
                    if (isExpiringSoon)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFED8936),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _formatRemaining(remaining!),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (isExpired)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE53E3E),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Expired',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: navy,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChatTile2(Map<String, dynamic> chat) => _buildChatTile(chat);
}
