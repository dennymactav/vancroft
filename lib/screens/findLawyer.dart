import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/screens/lawyerDetail.dart';
import 'package:vancroft/screens/payment.dart';
import 'package:vancroft/services.dart/presenceService.dart';
import 'package:vancroft/utilities/colors.dart';
import 'package:vancroft/utilities/formatCurrency.dart';
import 'package:vancroft/utilities/shared_pref.dart';
import '/utilities/appClient.dart';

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

class FindLawyerScreen extends StatefulWidget {
  String? case_law;
  FindLawyerScreen({super.key, this.case_law});

  @override
  State<FindLawyerScreen> createState() => _FindLawyerScreenState();
}

class _FindLawyerScreenState extends State<FindLawyerScreen> {
  int selectedNav = 1;
  late final String _avatarUrl;

  final Color navy = const Color(0xFF071A31);
  final Color textDark = const Color(0xFF20252D);
  final Color textGrey = const Color(0xFF727983);
  AppColors appcolor = AppColors();
  final ApiClient _api = ApiClient();
  final PresenceService _presence = PresenceService();
  List<Map<dynamic, dynamic>> lawyers = [];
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
  Map<String, dynamic> profile = {};
  Map requestBody = <String, dynamic>{};

  /// Cancel token to abort in-flight requests when a new one starts
  CancelToken? _cancelToken;

  /// Search
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    //  WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    // Ensure initData completes (sets selectedPracticeArea) before fetching
    _initAndFetch();
  }

  /// Initialises user prefs first, then triggers the first API call.
  Future<void> _initAndFetch() async {
    await initData();
    if (mounted) getData();
    _presence.ensureConnected();
  }

  @override
  void dispose() {
    //  WidgetsBinding.instance.removeObserver(this);
    _cancelToken?.cancel('disposed');
    // PresenceService().watch([]);
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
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
    if (!mounted) return;

    user = Map<String, dynamic>.from(prefUser);
    final myId = int.tryParse(
      '${prefUser['user']?['id'] ?? prefUser['user']?['user_id'] ?? prefUser['id'] ?? prefUser['_id']}',
    );
    final rawToken =
        prefUser['token'] ??
        prefUser['accessToken'] ??
        prefUser['access_token'];
    final token = (rawToken != null && rawToken != 'null')
        ? rawToken.toString()
        : null;

    _presence.reconnect();

    setState(() {
      selectedPracticeArea = '${widget.case_law ?? 'All'}';
      requestBody['skill'] = selectedPracticeArea;
    });
  }

  List<int> _possiblePresenceIds(Map lawyer) {
    final ids = <int>{};
    for (final key in ['userid', 'user_id', 'userId', 'id', 'lawyer_id']) {
      final v = lawyer[key];
      print('posible presence $v');
      if (v != null) {
        final parsed = int.tryParse('$v');
        if (parsed != null && parsed > 0) {
          ids.add(parsed);
        }
      }
    }

    return ids.toList();
  }

  void _syncPresenceWatch() {
    final allIds = <int>{};
    for (final l in lawyers) {
      allIds.addAll(_possiblePresenceIds(l));
    }
    if (allIds.isNotEmpty) {
      _presence.watch(allIds.toList());
    }
  }

  bool _restIsOnline(Map lawyer) {
    final v =
        lawyer['is_online'] ??
        lawyer['isOnline'] ??
        lawyer['online'] ??
        lawyer['status'];
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v == 1;
    final s = v.toString().trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'online';
  }

  bool _isLawyerOnline(Map lawyer, [dynamic _]) {
    final ids = _possiblePresenceIds(lawyer);
    if (ids.any(
      (id) =>
          _presence.online.value.contains(id) ||
          _presence.status.value[id] == true,
    )) {
      return true;
    }
    if (ids.any((id) => _presence.status.value.containsKey(id))) return false;
    return _restIsOnline(lawyer);
  }

  void _watchLawyersPresence() {
    _syncPresenceWatch();
  }

  Future<void> getData({bool refresh = true}) async {
    if (isLoading && refresh) return;

    // Cancel any in-flight request so we don't process stale responses
    _cancelToken?.cancel('superseded');
    _cancelToken = CancelToken();

    if (refresh) {
      setState(() {
        isLoading = true;
        currentPage = 1;
        hasMore = true;
        lawyers = [];
      });
    }

    final params = <String, dynamic>{'page': currentPage, 'limit': pageSize};
    if (selectedPracticeArea != 'All' &&
        selectedPracticeArea != 'All Practice Areas') {
      params['skill'] = selectedPracticeArea;
    }
    if (_searchQuery.isNotEmpty) {
      params['name'] = _searchQuery;
    }
    if (selectedAvailability == 'Online Now') {
      params['is_online'] = 1;
    }

    try {
      // Use GET with query params — cacheable and no redundant .timeout()
      // (Dio already enforces connect/receive/send timeouts from ApiClient)
      final response = await _api.post(
        '/lawyer',
        params,
        cancelToken: _cancelToken,
      );

      if (!mounted) return;

      if (response.statusCode == 200 && response.data != null) {
        final rows = (response.data['rows'] as List?) ?? [];
        final newLawyers = rows
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        setState(() {
          lawyers.addAll(newLawyers);

          hasMore = newLawyers.length == pageSize;
          isLoading = false;
          isLoadingMore = false;
          _syncPresenceWatch();
        });
        //  _watchLawyersPresence();
      }
    } on DioException catch (e) {
      // Silently ignore cancelled requests (expected when filter changes fast)
      if (e.type == DioExceptionType.cancel) return;
      print('error ${e}');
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

  /// Silently re-fetches lawyer data to update online/offline presence
  /// without resetting the list or showing loading indicators.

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
                  'Recommended for You',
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
              controller: _searchController,
              onChanged: (value) {
                final trimmed = value.trim();
                // Update query immediately (typeahead feel)
                setState(() => _searchQuery = trimmed);

                _debounce?.cancel();
                if (trimmed.isEmpty) {
                  // Fire immediately when cleared
                  //  getData();
                } else {
                  // Debounce while typing
                  _debounce = Timer(const Duration(milliseconds: 300), () {
                    //getData();
                  });
                }
              },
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
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Color(0xFF8B9199),
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                          _debounce?.cancel();
                          getData();
                        },
                      )
                    : const SizedBox.shrink(),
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
      return const Center(child: Text('No lawyers found'));
    }

    return AnimatedBuilder(
      animation: Listenable.merge([
        _presence.status,
        _presence.online,
        _presence.connected,
      ]),
      builder: (context, _) {
        final filtered = lawyers.where((lawyer) {
          if (_searchQuery.isNotEmpty) {
            final query = _searchQuery.toLowerCase();
            final name = (lawyer['username'] ?? lawyer['name'] ?? '')
                .toString()
                .toLowerCase();
            final skill = (lawyer['skill'] ?? '').toString().toLowerCase();
            if (!name.contains(query) && !skill.contains(query)) return false;
          }
          return true;
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text('No matching lawyers'));
        }

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.only(bottom: 24),
          itemCount:
              filtered.length +
              (hasMore &&
                      _searchQuery.isEmpty &&
                      selectedAvailability == 'Any Availability'
                  ? 1
                  : 0),
          itemBuilder: (context, index) {
            if (index >= filtered.length) {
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
            return _buildLawyerCard(filtered[index]); // no presenceMap anymore
          },
        );
      },
    );
  }

  // ============================================================
  // LAWYER CARD
  // ============================================================

  Widget _buildLawyerCard(
    Map<dynamic, dynamic> lawyer, [
    dynamic presenceData,
  ]) {
    final lawyerName =
        lawyer['username']?.toString() ??
        lawyer['name']?.toString() ??
        'Lawyer';
    final lawyerSkill = lawyer['skill']?.toString() ?? 'Legal Consultant';
    final bool isOnline = _isLawyerOnline(lawyer, presenceData);
    debugPrint(
      'LawyerCard: name=$lawyerName ids=${_possiblePresenceIds(lawyer)} online=$isOnline',
    );

    return InkWell(
      onTap: () {
        final updatedLawyer = Map<String, dynamic>.from(lawyer);
        updatedLawyer['is_online'] = isOnline;
        updatedLawyer['isOnline'] = isOnline;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => LawyerDetailScreen(lawyer: updatedLawyer),
          ),
        );
      },
      child: Container(
        height: 124,
        margin: const EdgeInsets.only(left: 15, right: 15, bottom: 10, top: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: const Color(0xFFF2F3F5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.09),
              blurRadius: 8,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              // --------------------------------------------------
              // Lawyer photo
              // --------------------------------------------------
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child:
                        lawyer['avatar'] != null &&
                            (lawyer['avatar'] is String) &&
                            (lawyer['avatar'] as String).isNotEmpty
                        ? Image.network(
                            ApiClient.resolveFileUrl(
                              'uploads/profile_lawyer/${lawyer['userid']}/${lawyer['avatar']}',
                            ),
                            width: 70,
                            height: 88,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: 80,
                                height: 88,
                                color: const Color(0xFFE4E7E9),
                                child: const Icon(
                                  Icons.person,
                                  size: 42,
                                  color: Color(0xFF8E959C),
                                ),
                              );
                            },
                          )
                        : Container(
                            width: 80,
                            height: 88,
                            color: const Color(0xFFE4E7E9),
                            child: const Icon(
                              Icons.person,
                              size: 42,
                              color: Color(0xFF8E959C),
                            ),
                          ),
                  ),
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: isOnline
                            ? const Color(0xFF20B66B)
                            : const Color(0xFFB0B5BC),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(width: 10),

              // --------------------------------------------------
              // Information
              // --------------------------------------------------
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            lawyer['username']?.toString() ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1D232C),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF1687D9),
                          size: 12,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "${lawyer['skill'] ?? 'No skill'}",
                      style: const TextStyle(
                        color: Color(0xFF565D66),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isOnline
                                ? const Color(0xFF20B66B)
                                : const Color(0xFFB0B5BC),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            color: isOnline
                                ? const Color(0xFF20B66B)
                                : const Color(0xFF9BA1A8),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // --------------------------------------------------
              // Price
              // --------------------------------------------------
              Padding(
                padding: const EdgeInsets.only(right: 3, bottom: 1),
                child: Align(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text:
                              "${CurrencyFormatter.idr.format(lawyer['price'])}",
                          style: const TextStyle(
                            color: Color(0xFF1C2530),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(
                          text: ' /min',
                          style: TextStyle(
                            color: Color(0xFF747B84),
                            fontSize: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 1),
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: InkWell(
                    onTap: () {
                      final updatedLawyer = Map<String, dynamic>.from(lawyer);
                      updatedLawyer['is_online'] = isOnline;
                      updatedLawyer['isOnline'] = isOnline;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              LawyerDetailScreen(lawyer: updatedLawyer),
                        ),
                      );
                      print('Chat tapped for: $lawyerName');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Colors.greenAccent,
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

  // ============================================================
  // BOTTOM NAVIGATION
  // ============================================================

  Widget _buildBottomNavigation() {
    final items = [
      (Icons.home_rounded, 'Home'),
      (Icons.chat_bubble_outline_rounded, 'Consultation'),
      (Icons.assignment_outlined, 'My Cases'),
      (Icons.mail_outline_rounded, 'Messages'),
      (Icons.person_outline_rounded, 'Profile'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.08),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              final selected = selectedNav == index;

              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedNav = index;
                  });
                },
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 60,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            items[index].$1,
                            size: 19,
                            color: selected ? navy : const Color(0xFF9AA0A7),
                          ),

                          if (index == 3)
                            Positioned(
                              right: -3,
                              top: -2,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE17C77),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      Text(
                        items[index].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected ? navy : const Color(0xFF8C9299),
                          fontSize: 7.5,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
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
