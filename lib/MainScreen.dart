import 'package:flutter/material.dart';
import 'package:vancroft/home.dart';
import 'package:vancroft/homeAdmin.dart';
import 'package:vancroft/homeLaywer.dart';
import 'package:vancroft/law.dart';
import 'package:vancroft/listSkill.dart';
import 'package:vancroft/myCase.dart';
import 'package:vancroft/profile.dart';
import 'package:vancroft/profileAdmin.dart';
import 'package:vancroft/profile_lawyer.dart';
import 'package:vancroft/screens/chat_list_screen.dart';
import 'package:vancroft/screens/findLawyer.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/lawyerDetail.dart';
import 'package:vancroft/screens/listApprovalLawyer.dart';
import 'package:vancroft/screens/listCase.dart';
import 'package:vancroft/services.dart/presenceService.dart';

import '/utilities/appClient.dart';
import '/utilities/colors.dart';
import '/utilities/shared_pref.dart';

class MainScreen extends StatefulWidget {
  final String? role;
  const MainScreen({super.key, this.role});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  final ApiClient _apiClient = ApiClient();

  bool _isLoading = true;

  /// true when there is no saved session (no token). Guests can browse
  /// Home / Find Lawyer and see live online status, but nothing else.
  bool _isGuest = false;

  /// Guests get the client layout.
  String _role = 'client';

  // ------------------------------------------------------------------
  // Helpers
  // ------------------------------------------------------------------

  String? _normToken(dynamic t) {
    final s = t?.toString().trim();
    return (s == null || s.isEmpty || s == 'null') ? null : s;
  }

  Future<bool> _ensureValidSession() async {
    final refresh = await getRefreshToken();
    if (refresh == null || refresh.isEmpty) return false; // guest

    return true;
  }

  // ------------------------------------------------------------------
  // Role / session
  // ------------------------------------------------------------------
  Future<void> cekToken() async {
    var validToken = await _ensureValidSession();
    final sprefs = await SharePreferences();
    if (!validToken) {
      sprefs.removeAll();
      //  Navigator.pu
      //if(sh(context, MaterialPageRoute(builder: (_) => MainScreen()));
    }
    if (!mounted) return;
    // final response = await _apiClient.;
  }

  Future<void> _resolveRole() async {
    // Role passed in by the caller (e.g. right after login) -> logged in.
    if (widget.role != null) {
      setState(() {
        _role = widget.role!;
        _isGuest = false;
        _isLoading = false;
      });
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    Map data = {};
    try {
      final dynamic prefs = await SharePreferences().getPrefsUser();
      if (prefs is Map) data = prefs;
    } catch (e) {
      debugPrint('MainScreen: prefs read failed -> guest ($e)');
    }

    final token = _normToken(
      data['token'] ?? data['accessToken'] ?? data['access_token'],
    );
    final role = (data['role'] ?? data['user']?['role'])?.toString();

    if (!mounted) return;
    setState(() {
      _isGuest = token == null;
      _role = (_isGuest || role == null || role.isEmpty) ? 'client' : role;
      _isLoading = false;
    });
  }

  // ------------------------------------------------------------------
  // Lifecycle
  // ------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Logged in -> user socket. No session -> guest socket (read-only).
    PresenceService().connectFromPrefs();
    //cekToken();

    _resolveRole();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        PresenceService().reconnect(); // user or guest, decided from prefs
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        PresenceService().pause();
        break;
      default:
        break; // inactive: notification shade / call, keep the socket
    }
  }

  // ------------------------------------------------------------------
  // Guest -> login
  // ------------------------------------------------------------------

  Future<void> _promptLogin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen()),
    );
    if (!mounted) return;

    // Back from login: swap guest socket for user socket and refresh role.
    await PresenceService().connectFromPrefs();
    await _resolveRole();
  }

  Future<void> _onTabTap(int index) async {
    // Guests may only use the first tab (Home). Remove this guard if guests
    // should be able to open every tab.
    if (_isGuest && index != 0) {
      await _promptLogin();
      return;
    }
    setState(() => _currentIndex = index);
  }

  // ------------------------------------------------------------------
  // Role-specific config
  // ------------------------------------------------------------------

  List<Widget> get _pages {
    if (_role == 'lawyer') {
      return [
        HomeLawyer(),
        ListSkill(),
        ChatListScreen(),
        ProfileLawyerScreen(),
      ];
    }

    if (_role == 'admin') {
      return [
        HomeAdminScreen(),
        ListSkill(),
        ListApprovalLawyerScreen(),
        ProfileScreenAdmin(),
      ];
    }

    // client (also used for guests)
    return const [
      HomeScreen(),
      MyCasesScreen(),
      ChatListScreen(),
      ProfileScreen(),
    ];
  }

  List<BottomNavigationBarItem> get _navItems {
    if (_role == 'lawyer') {
      return const [
        BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
        BottomNavigationBarItem(
          icon: Icon(Icons.description_outlined),
          label: "Cases",
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.chat_bubble_outline),
          label: "Chat",
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: "Profile",
        ),
      ];
    }

    if (_role == 'admin') {
      return const [
        BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
        BottomNavigationBarItem(icon: Icon(Icons.search), label: "Find Lawyer"),
        BottomNavigationBarItem(
          icon: Icon(Icons.description_outlined),
          label: "List Approval",
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: "Profile",
        ),
      ];
    }

    // client (also used for guests)
    return const [
      BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
      BottomNavigationBarItem(
        icon: Icon(Icons.description_outlined),
        label: "My Case",
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.chat_bubble_outline),
        label: "Chat",
      ),
      BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
    ];
  }

  // ------------------------------------------------------------------
  // Build
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final pages = _pages;
    final safeIndex = _currentIndex < pages.length ? _currentIndex : 0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.white,
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF152A4E),
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        currentIndex: safeIndex,
        onTap: _onTabTap,
        items: _navItems,
      ),
      body: pages[safeIndex],
    );
  }
}
