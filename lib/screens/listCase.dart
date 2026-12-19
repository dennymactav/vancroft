import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/screens/lawyerDetail.dart';
import 'package:vancroft/screens/payment.dart';
import 'package:vancroft/utilities/colors.dart';
import 'package:vancroft/utilities/shared_pref.dart';
import '/utilities/appClient.dart';
import 'dart:async';
import 'package:vancroft/utilities/serverClock.dart';

// --- filter state ---

final List<String> practiceAreas = [
  "All",
  "Pencemaran nama baik",
  "Penipuan Online",
  "Wanprestasi (utang/piutang)",
  "Perceraian",
  "Sengketa warisan",
  "Sengketa tanah",
  "Sengketa sewa rumah",
  "Pinjaman online bermasalah",
];

final List<String> ratingOptions = [
  'Any Rating',
  '4.5+ Stars',
  '4.0+ Stars',
  '3.5+ Stars',
];

final List<String> availabilityOptions = [
  'Any Availability',
  'Online Now',
  'Available Today',
  'Available This Week',
];

class ListCase extends StatefulWidget {
  const ListCase({super.key});

  @override
  State<ListCase> createState() => _ListCaseState();
}

class _ListCaseState extends State<ListCase> {
  int selectedNav = 1;

  final Color navy = const Color(0xFF071A31);
  final Color textDark = const Color(0xFF20252D);
  final Color textGrey = const Color(0xFF727983);
  AppColors appcolor = AppColors();
  final ApiClient _api = ApiClient();
  List<Map<String, dynamic>> lawyers = [];
  Map<String, dynamic> body = {};
  String selectedPracticeArea = 'All';
  String selectedRating = 'Any Rating';
  String selectedAvailability = 'Any Availability';
  bool isLoading = false;
  final ScrollController _scrollController = ScrollController();

  //List<Map<String, dynamic>> lawyers = []; // no longer nullable
  int currentPage = 1;
  final int pageSize = 10;
  bool isLoadingMore = false; // pagination load
  bool hasMore = true;
  Map<String, dynamic> user = {};

  Timer? _expiryTimer;

  @override
  void initState() {
    super.initState();
    ServerClock.refreshIfStale(); // background, non-blocking
    initData();
    getData();
    _scrollController.addListener(_onScroll);

    // No countdown is displayed here, so a slower tick than 1s is enough.
    _expiryTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  // ============================================================
  // EXPIRY
  // ============================================================

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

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

  /// Converts [d] into the same zone (UTC/local) as ServerClock.now().
  DateTime _toClockZone(DateTime d) {
    final clock = ServerClock.now();
    if (d.isUtc == clock.isUtc) return d;

    if (!d.isUtc) {
      return clock.isUtc
          ? DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second)
          : d;
    }
    return d.toLocal();
  }

  DateTime? _expiryOf(Map<dynamic, dynamic> item) {
    final raw = item['requested_time'];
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

      // 1. Full date-time string
      final full = DateTime.tryParse(s);
      if (full != null) return _toClockZone(full);

      // 2. Time-only string ("HH:mm[:ss]") -> take the date from created_at
      final created = _parseDate(item['created_at']);
      final clock = ServerClock.now();

      final baseDate = created ?? clock;
      final base = clock.isUtc
          ? DateTime.utc(baseDate.year, baseDate.month, baseDate.day)
          : DateTime(baseDate.year, baseDate.month, baseDate.day);

      var expiry = _timeToDateTime(s, baseDate: base);
      if (expiry == null) return null;

      // Crossed midnight (created 23:50, expires 00:20) -> next day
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

  bool _isExpired(Map<dynamic, dynamic> item) {
    final expiry = _expiryOf(item);
    if (expiry == null) return false;
    return ServerClock.now().isAfter(expiry);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final nearBottom =
        _scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300;
    if (nearBottom && hasMore && !isLoadingMore && !isLoading) {
      _loadMore();
    }
  }

  Future<void> initData() async {
    SharePreferences sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();
    if (mounted) {
      setState(() {
        user = Map<String, dynamic>.from(prefUser);
      });
    }
    // print('user ${user}');
  }

  Future<void> getData({bool refresh = true}) async {
    if (isLoading && refresh) return;
    if (refresh) {
      setState(() {
        isLoading = true;
        currentPage = 1;
        hasMore = true;
        lawyers = [];
      });
    }
    SharePreferences sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();

    final requestBody = <String, dynamic>{
      'page': currentPage,
      'client_id': prefUser['user']['id'],
      'limit': pageSize,
    };
    if (selectedPracticeArea != 'All' &&
        selectedPracticeArea != 'All Practice Areas') {
      requestBody['description'] = selectedPracticeArea;
    }

    try {
      final response = await _api
          .post('/concriege', requestBody)
          .timeout(const Duration(seconds: 10));

      // print('response  case ${response}');
      var encoder = const JsonEncoder.withIndent('  ');
      print('concriege list  ${encoder.convert(response.data['rows'])}');

      if (!mounted) return;

      if (response.statusCode == 200 && response.data != null) {
        final rows = (response.data['rows'] as List?) ?? [];
        final newLawyers = rows
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        setState(() {
          lawyers.addAll(newLawyers);
          hasMore = newLawyers.length == pageSize;
          // no more pages if short page
          isLoading = false;
        });
      }
    } on DioException catch (e) {
      print('error ${e.response?.data['message']}');
    } catch (e) {
      print('Unknown error: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
          isLoadingMore = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    setState(() {
      isLoadingMore = true;
      currentPage++;
    });
    await getData(refresh: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  'List Kasus',
                  style: TextStyle(
                    color: Color(0xFF202631),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(right: 15),
                  child: Text(
                    'See All',
                    style: TextStyle(
                      color: Colors.blue,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 11),

          Expanded(
            //height: responsive.screenHeight,
            child: _buildBody(),
          ),
        ],
      ),
      //bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  void _openDetail(Map<dynamic, dynamic> lawyer) {
    final prettyJson = const JsonEncoder.withIndent('  ').convert(lawyer);

    print(' detail lawyer  ${prettyJson}');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LawyerDetailScreen(
          lawyer: {...lawyer, 'id': lawyer['lawyer_id']},
          // user: user,
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(7, 8, 7, 12),
      child: Column(
        children: [
          SizedBox(
            height: 45,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  color: const Color(0xFF1E2935),
                ),

                const Expanded(
                  child: Center(
                    child: Text(
                      'Find a Lawyer',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF17202B),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 48),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Search
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
            child: TextField(
              style: const TextStyle(fontSize: 14, color: Color(0xFF30353C)),
              textAlign: TextAlign.left,
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF0F1F3),
                hintText: 'Search by practice area or keyword...',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF8B9199),
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: Color(0xFF8B9199),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 34,
                  minHeight: 0,
                ),
                suffixIcon: const SizedBox.shrink(),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 34,
                  minHeight: 0,
                ),
                // controls the "height" — since TextField has no height prop,
                // vertical contentPadding is what gives it that ~58px feel
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 4,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Filter buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Row(
              children: [
                _filterButton(
                  selectedPracticeArea == 'All'
                      ? 'Practice Area'
                      : selectedPracticeArea,
                  selected: selectedPracticeArea != 'All',
                  icon: Icons.keyboard_arrow_down_rounded,
                  onTap: () => _showFilterSheet(
                    title: 'Practice Area',
                    options: practiceAreas,
                    current: selectedPracticeArea,
                    onSelected: (value) {
                      setState(() => selectedPracticeArea = value);
                      getData();
                    },
                  ),
                ),
                const SizedBox(width: 9),
                _filterButton(
                  selectedRating == 'Any Rating' ? 'Rating' : selectedRating,
                  selected: selectedRating != 'Any Rating',
                  icon: Icons.keyboard_arrow_down_rounded,
                  onTap: () => _showFilterSheet(
                    title: 'Rating',
                    options: ratingOptions,
                    current: selectedRating,
                    onSelected: (value) {
                      setState(() => selectedRating = value);
                      getData();
                    },
                  ),
                ),
                const SizedBox(width: 9),
                _filterButton(
                  selectedAvailability == 'Any Availability'
                      ? 'Availability'
                      : selectedAvailability,
                  selected: selectedAvailability != 'Any Availability',
                  icon: Icons.keyboard_arrow_down_rounded,
                  onTap: () => _showFilterSheet(
                    title: 'Availability',
                    options: availabilityOptions,
                    current: selectedAvailability,
                    onSelected: (value) {
                      setState(() => selectedAvailability = value);
                      getData();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterSheet({
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) {
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E4E8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ...options.map((option) {
                  final isSelected = option == current;
                  return ListTile(
                    onTap: () {
                      Navigator.pop(context);
                      onSelected(option);
                    },
                    title: Text(
                      option,
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected ? navy : textDark,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check_rounded, color: navy, size: 18)
                        : null,
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _filterButton(
    String text, {
    bool selected = false,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? navy : const Color(0xFFF2F3F5),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF555B64),
                fontSize: 9,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 5),
              Icon(icon, size: 15, color: const Color(0xFF858B92)),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF071A31)),
        ),
      );
    }

    if (lawyers.isEmpty) {
      return const Center(child: Text('No cases found'));
    }

    return ListView.builder(
      controller: _scrollController,
      // physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: lawyers.length + (hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= lawyers.length) {
          // footer loader while fetching next page
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return _buildLawyerCard(lawyers[index]);
      },
    );
  }

  // ============================================================
  // LAWYER CARD
  // ============================================================

  bool _isOnline(dynamic v) =>
      v == true || v == 1 || v?.toString() == '1' || v?.toString() == 'true';

  Widget _avatarPlaceholder() {
    return Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(
        color: Color(0xFFE4E7E9),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.person, size: 34, color: Color(0xFF8E959C)),
    );
  }

  Widget _chip(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildExpiredCard({
    required String name,
    required String avatar,
    required String description,
    required String caseCounts,
  }) {
    const red = Color(0xFFE53E3E);

    return Opacity(
      opacity: 0.75,
      child: GestureDetector(
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This chat session has expired.')),
          );
        },
        child: Container(
          margin: const EdgeInsets.fromLTRB(15, 10, 15, 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.08),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              ClipOval(
                child: avatar.isNotEmpty
                    ? Image.network(
                        avatar,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _avatarPlaceholder(),
                      )
                    : _avatarPlaceholder(),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1D232C),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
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
                    const SizedBox(height: 4),
                    Text(
                      description.isNotEmpty ? description : 'Pengacara',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF727983),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$caseCounts cases',
                      style: const TextStyle(
                        color: Color(0xFF8B9199),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  num parseAmount(dynamic v) {
    if (v is num) return v;
    final cleaned = '$v'.replaceAll(
      RegExp(r'[^0-9.]'),
      '',
    ); // keeps digits and "."
    return num.tryParse(cleaned) ?? 0;
  }

  Widget _buildLawyerCard(Map<dynamic, dynamic> lawyer) {
    final lawyerId = (lawyer['lawyer_id'] ?? lawyer['id'] ?? '').toString();
    final lawyerName = lawyer['lawyer_name']?.toString() ?? 'Legal Consultant';
    final price = ApiClient.formatPrice(parseAmount(lawyer['total_cost']));
    final avatar =
        (lawyer['lawyer_avatar'] ?? lawyer['avatar'])?.toString() ?? '';
    final online = _isOnline('${lawyer['status']?.toString()}');
    final caseCounts = lawyer['lawyer_case_counts']?.toString() ?? '0';
    final clientName = lawyer['client_name']?.toString() ?? '';
    final description = lawyer['description']?.toString().trim() ?? '';

    // --- Expiry validation ---
    // if (_isExpired(lawyer)) {
    //   return _buildExpiredCard(
    //     name: lawyerName,
    //     avatar: avatar,
    //     description: description,
    //     caseCounts: caseCounts,
    //   );
    // }
    void onBookTap() {
      if (!user.containsKey('token')) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LoginScreen(lawyerData: lawyer)),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ConsultationChatScreen(
              lawyer_id: lawyerId,

              data: user,
              lawyerSpecialty: lawyerName,
              isOnline: online,
            ),
          ),
        );
      }
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(15, 10, 15, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---------------- Top: avatar, info, stats ----------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipOval(
                child: avatar.isNotEmpty
                    ? Image.network(
                        avatar, // prepend your base URL if avatar is a relative path
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _avatarPlaceholder(),
                      )
                    : _avatarPlaceholder(),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1D232C),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF2E9E5B),
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Pengacara',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1D232C),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),

                        Text(
                          '$lawyerName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF727983),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const SizedBox(height: 3),
                    Text(
                      clientName.isNotEmpty
                          ? '$caseCounts cases · $clientName'
                          : '$caseCounts cases',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8B9199),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Right stats block (cases count; swap for rating when you have it)
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF5A623),
                        size: 22,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        (lawyer['lawyer_rating'] ?? '-').toString(),
                        style: const TextStyle(
                          color: Color(0xFF1D232C),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${ApiClient.formatApiDate(lawyer['created_at'])}',
                        style: TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                ],
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ---------------- Chips ----------------
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (description.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.5,
                  ),
                  child: _chip(
                    description,
                    bg: const Color(0xFFF2F3F5),
                    fg: const Color(0xFF555B64),
                  ),
                ),
              _chip(
                lawyer['status'] == 'Progress' ? 'Progress' : 'Done',
                bg: lawyer['status'] == 'Progress'
                    ? const Color(0xFFE0F3E6)
                    : const Color(0xFFF2F3F5),
                fg: lawyer['status'] == 'Progress'
                    ? const Color.fromARGB(255, 99, 125, 46)
                    : const Color(0xFF8B9199),
              ),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFEDEEF0)),
          const SizedBox(height: 14),

          // ---------------- Bottom: price + buttons ----------------
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '$price',
                            style: const TextStyle(
                              color: Color(0xFF1D232C),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const TextSpan(
                            text: ' /min',
                            style: TextStyle(
                              color: Color(0xFF727983),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      online ? 'online now' : 'currently offline',
                      style: const TextStyle(
                        color: Color(0xFF727983),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () => _openDetail(lawyer),
                style: ElevatedButton.styleFrom(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'View Detail',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 10),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOTTOM NAVIGATION
  // ============================================================
}

// ================================================================
// MODEL
// ================================================================

class Lawyer {
  final String name;
  final String specialty;
  final String rating;
  final String reviews;
  final String price;
  final String image;

  const Lawyer({
    required this.name,
    required this.specialty,
    required this.rating,
    required this.reviews,
    required this.price,
    required this.image,
  });
}
