import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/services.dart/presenceService.dart';
import 'package:vancroft/utilities/colors.dart';
import 'package:vancroft/utilities/shared_pref.dart';
import '/utilities/appClient.dart';

// Private to this file, so they don't clash with the same names in
// FindLawyerScreen's file if both are ever imported together.
const List<String> _practiceAreas = [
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

const List<String> _ratingOptions = [
  'Any Rating',
  '4.5+ Stars',
  '4.0+ Stars',
  '3.5+ Stars',
];

const List<String> _availabilityOptions = [
  'Any Availability',
  'Online Now',
  'Available Today',
  'Available This Week',
];

class ListClientScreen extends StatefulWidget {
  const ListClientScreen({super.key});

  @override
  State<ListClientScreen> createState() => _ListClientScreenState();
}

class _ListClientScreenState extends State<ListClientScreen> {
  final Color navy = const Color(0xFF071A31);
  final Color textDark = const Color(0xFF20252D);
  final Color textGrey = const Color(0xFF727983);
  AppColors appcolor = AppColors();

  final ApiClient _api = ApiClient();
  final PresenceService _presence = PresenceService();

  List<Map<String, dynamic>> clients = [];
  String selectedPracticeArea = 'All';
  String selectedRating = 'Any Rating';
  String selectedAvailability = 'Any Availability';

  bool isLoading = false;
  bool isLoadingMore = false;
  bool hasMore = true;
  int currentPage = 1;
  final int pageSize = 10;

  Map<String, dynamic> user = {};

  final ScrollController _scrollController = ScrollController();

  /// Aborts the in-flight request when a newer one starts.
  CancelToken? _cancelToken;

  /// Search
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _searchQuery = '';

  // ============================================================
  // LIFECYCLE
  // ============================================================

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initAndFetch();
  }

  /// Loads prefs first, then the first API call, then presence.
  Future<void> _initAndFetch() async {
    await initData();
    if (!mounted) return;
    await getData();
    _presence.ensureConnected();
  }

  @override
  void dispose() {
    _cancelToken?.cancel('disposed');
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
    final sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();
    if (!mounted) return;

    _presence.reconnect();

    setState(() {
      user = Map<String, dynamic>.from(prefUser);
    });
  }

  bool get _isLoggedIn {
    final raw = user['token'] ?? user['accessToken'] ?? user['access_token'];
    return raw != null && raw.toString().isNotEmpty && raw != 'null';
  }

  // ============================================================
  // PRESENCE (online / offline)
  // ============================================================

  /// Ids that identify this client in the presence service.
  /// The presence service is keyed by USER id, so these must be user ids.
  /// ('lawyer_id' is deliberately not included: it is not this client's id.)
  List<int> _possiblePresenceIds(Map client) {
    final ids = <int>{};
    for (final key in ['user_id', 'userid', 'userId', 'id']) {
      final v = client[key];
      if (v != null) {
        final parsed = int.tryParse('$v');
        if (parsed != null && parsed > 0) ids.add(parsed);
      }
    }
    return ids.toList();
  }

  /// First valid user id, used for the avatar folder.
  int? _clientUserId(Map client) {
    final ids = _possiblePresenceIds(client);
    return ids.isEmpty ? null : ids.first;
  }

  /// Tell the presence service which users we want live updates for.
  void _syncPresenceWatch() {
    final allIds = <int>{};
    for (final c in clients) {
      allIds.addAll(_possiblePresenceIds(c));
    }
    if (allIds.isNotEmpty) {
      _presence.watch(allIds.toList());
    }
  }

  /// Fallback when the socket has no info yet: use what the REST API returned.
  bool _restIsOnline(Map client) {
    final v =
        client['is_online'] ??
        client['isOnline'] ??
        client['online'] ??
        client['status'];
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v == 1;
    final s = v.toString().trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'online';
  }

  bool _isClientOnline(Map client) {
    final ids = _possiblePresenceIds(client);

    // 1) Live socket says online
    if (ids.any(
      (id) =>
          _presence.online.value.contains(id) ||
          _presence.status.value[id] == true,
    )) {
      return true;
    }
    // 2) Live socket explicitly knows this user and says offline
    if (ids.any((id) => _presence.status.value.containsKey(id))) return false;
    // 3) No live info yet -> REST value
    return _restIsOnline(client);
  }

  // ============================================================
  // DATA
  // ============================================================

  Future<void> getData({bool refresh = true}) async {
    // Cancel any in-flight request so stale responses are ignored
    _cancelToken?.cancel('superseded');
    final token = CancelToken();
    _cancelToken = token;

    if (refresh) {
      setState(() {
        isLoading = true;
        currentPage = 1;
        hasMore = true;
        clients = [];
      });
    }

    final requestBody = <String, dynamic>{
      'page': currentPage,
      'limit': pageSize,
    };
    requestBody['lawyer_id'] = user['user']['lawyer_id'];
    if (selectedPracticeArea != 'All' &&
        selectedPracticeArea != 'All Practice Areas') {
      requestBody['case'] = selectedPracticeArea;
    }
    if (_searchQuery.isNotEmpty) {
      requestBody['name'] = _searchQuery;
    }
    if (selectedAvailability == 'Online Now') {
      requestBody['is_online'] = 1;
    }

    try {
      final response = await _api.post(
        '/concriege',
        requestBody,
        cancelToken: token,
      );

      if (!mounted) return;

      if (response.statusCode == 200 && response.data != null) {
        final rows = (response.data['rows'] as List?) ?? [];
        final newClients = rows
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        setState(() {
          clients.addAll(newClients);
          hasMore = newClients.length == pageSize; // short page = last page
        });

        _syncPresenceWatch();
      }
    } on DioException catch (e) {
      // Cancelled on purpose (filter changed quickly): ignore
      if (e.type == DioExceptionType.cancel) return;
      debugPrint('client list error: ${e.response?.data ?? e.message}');
      // Load-more failed: go back so the next scroll retries the same page
      if (!refresh && currentPage > 1) currentPage--;
    } catch (e) {
      debugPrint('Unknown error: $e');
      if (!refresh && currentPage > 1) currentPage--;
    } finally {
      // Only the latest request may turn the spinners off
      if (mounted && identical(_cancelToken, token)) {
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

  // ============================================================
  // BUILD
  // ============================================================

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
                const Padding(
                  padding: EdgeInsets.only(right: 15),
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
          Expanded(child: _buildBody()),
        ],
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
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  color: const Color(0xFF1E2935),
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      'Find a Clients',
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
                setState(() => _searchQuery = trimmed);

                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () {
                  if (mounted) getData();
                });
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
                    options: _practiceAreas,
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
                    options: _ratingOptions,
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
                    options: _availabilityOptions,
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

    if (clients.isEmpty) {
      return const Center(child: Text('No clients found'));
    }

    // Rebuilds automatically whenever presence changes, so the
    // green/grey dot updates live without calling the API again.
    return AnimatedBuilder(
      animation: Listenable.merge([
        _presence.status,
        _presence.online,
        _presence.connected,
      ]),
      builder: (context, _) {
        final filtered = clients.where((client) {
          if (_searchQuery.isNotEmpty) {
            final q = _searchQuery.toLowerCase();
            final name =
                (client['username'] ??
                        client['name'] ??
                        client['client_name'] ??
                        '')
                    .toString()
                    .toLowerCase();
            final kase = (client['description'] ?? client['skill'] ?? '')
                .toString()
                .toLowerCase();
            if (!name.contains(q) && !kase.contains(q)) return false;
          }
          if (selectedAvailability == 'Online Now' &&
              !_isClientOnline(client)) {
            return false;
          }
          return true;
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text('No matching clients'));
        }

        final showLoader =
            hasMore &&
            _searchQuery.isEmpty &&
            selectedAvailability == 'Any Availability';

        return GridView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(15, 0, 15, 24),
          itemCount: filtered.length + (showLoader ? 1 : 0),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.66,
          ),
          itemBuilder: (context, index) {
            if (index >= filtered.length) {
              return const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            return _buildClientCard(filtered[index]);
          },
        );
      },
    );
  }

  // ============================================================
  // CLIENT CARD
  // ============================================================

  Widget _avatarPlaceholder() => Container(
    color: const Color(0xFFE4E7E9),
    child: const Icon(Icons.person, size: 42, color: Color(0xFF8E959C)),
  );

  Widget _buildAvatar(Map client) {
    final avatar = client['avatar'];
    final uid = _clientUserId(client);

    if (avatar is String && avatar.isNotEmpty && uid != null) {
      return Image.network(
        ApiClient.resolveFileUrl(
          'uploads/profiles/${client['client_id']}/$avatar',
        ),
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _avatarPlaceholder(),
        loadingBuilder: (ctx, child, progress) =>
            progress == null ? child : _avatarPlaceholder(),
      );
    }
    return _avatarPlaceholder();
  }

  Widget _buildClientCard(Map<dynamic, dynamic> client) {
    final bool isOnline = _isClientOnline(client);
    final Color statusColor = isOnline
        ? const Color(0xFF20B66B)
        : const Color(0xFFB0B5BC);

    final clientName =
        (client['username'] ??
                client['name'] ??
                client['first_name'] ??
                client['client_name'] ??
                'Client')
            .toString();
    final subtitle = (client['description'] ?? client['skill'] ?? 'No case')
        .toString();

    return InkWell(
      onTap: () {},
      child: Container(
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo + presence dot
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: AspectRatio(
                      aspectRatio: 1.1,
                      child: _buildAvatar(client),
                    ),
                  ),
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Name + verified badge
              Row(
                children: [
                  Flexible(
                    child: Text(
                      clientName,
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

              const SizedBox(height: 4),

              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF565D66), fontSize: 11),
              ),

              const SizedBox(height: 6),

              // Online / Offline label
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isOnline ? 'Online' : 'Offline',
                    style: TextStyle(
                      color: isOnline
                          ? const Color(0xFF20B66B)
                          : const Color(0xFF9BA1A8),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // Chat button
              Align(
                alignment: Alignment.bottomRight,
                child: InkWell(
                  onTap: () {
                    if (!_isLoggedIn) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => LoginScreen()),
                      );
                      return;
                    }
                    final data = Map<dynamic, dynamic>.from(client);
                    data['is_online'] = isOnline;
                    data['isOnline'] = isOnline;
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ChatScreen(data: data)),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: Colors.greenAccent,
                      size: 18,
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
