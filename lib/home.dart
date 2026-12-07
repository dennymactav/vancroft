import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:vancroft/listSkill.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/findLawyer.dart';
import 'package:vancroft/screens/listCase.dart';
import 'package:vancroft/utilities/device_env.dart';
import 'package:vancroft/utilities/shared_pref.dart';

class LegalApp extends StatelessWidget {
  const LegalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Konsultasi Hukum',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// ---------- Color palette ----------
class ClsColors {
  static const navy = Color(0xFF152A4E);
  static const navyDark = Color(0xFF0F2140);
  static const gold = Color.fromARGB(255, 215, 152, 6);
  static const goldLight = Color.fromARGB(255, 219, 154, 24);
  static const greyBg = Color(0xFFF2F2F5);
  static const textDark = Color(0xFF1B1B1F);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _navIndex = 0;
  int _bannerIndex = 0;
  String _selectedCategory = 'Semua';
  Map<dynamic, dynamic> user = {};
  Future<void> initData() async {
    SharePreferences sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();
    if (mounted) {
      setState(() {
        user = Map<dynamic, dynamic>.from(prefUser);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    initData();
  }

  String _resolveBaseUrl() {
    String envUrl = '${dotenv.env['API_BASE_URL']}';

    // Release build or real phone: use the URL from .env
    if (kReleaseMode || DeviceEnv.isPhysicalDevice) {
      if (envUrl == null || envUrl.isEmpty) {
        throw StateError('API_BASE_URL is missing in .env');
      }
      return envUrl;
    }

    // Debug on emulator/simulator
    return Platform.isAndroid
        ? 'http://10.0.2.2:2000'
        : 'http://localhost:2000';
  }

  final List<String> _categories = [
    'Semua',
    'Perdata',
    'Pidana',
    'Keluarga',
    'Bisnis',
    'Ketenagakerjaan',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              _buildTopBar(),
              const SizedBox(height: 16),
              _buildBalanceCard(),
              const SizedBox(height: 24),
              _buildMenuGrid(),
              const SizedBox(height: 24),
              _buildPromoBanner(),
              const SizedBox(height: 20),
              _buildCouponBar(),
              const SizedBox(height: 24),
              _buildArticleHeader(),
              const SizedBox(height: 12),
              _buildCategoryTabs(),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
      // /bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ---------- Top bar ----------
  Widget _buildTopBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        user.isNotEmpty
            ? const SizedBox.shrink()
            : InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => LoginScreen()),
                  );
                },
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 20,
                      backgroundColor: Color(0xFFE9E9EF),
                      child: Icon(Icons.person, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Masuk/Daftar  ${user['name'] ?? ''}',
                      style: const TextStyle(
                        color: ClsColors.navy,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
        Row(
          children: [
            const Text(
              'Lokasi Anda',
              style: TextStyle(
                color: ClsColors.navy,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.location_on, color: ClsColors.gold, size: 20),
          ],
        ),
      ],
    );
  }

  // ---------- Balance / "Saldo Curhat" card ----------
  Widget _buildBalanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: ClsColors.navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.balance, color: ClsColors.gold, size: 26),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saldo Curhat',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                SizedBox(height: 4),
                Text(
                  '0 Coins',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: ClsColors.gold,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.arrow_forward, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // ---------- Menu grid (2 rows x 4) ----------
  Widget _buildMenuGrid() {
    final items = [
      _MenuItem(
        Icons.chat_bubble,
        'Konsultasi\nHukum',

        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ListSkill()),
        ),
      ),
      _MenuItem(Icons.description, 'Buat Dokumen\nHukum'),
      _MenuItem(
        Icons.gavel,
        'Kasus &\nSengketa',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ListCase()),
        ),
      ),
      _MenuItem(Icons.badge, 'Pengacara\nTerpercaya'),
      _MenuItem(Icons.verified_user, 'Cek Legalitas\n& Risiko'),
      _MenuItem(Icons.menu_book, 'Edukasi\nHukum'),
      _MenuItem(Icons.mail, 'Kirim Surat\nHukum'),
      _MenuItem(Icons.apps, 'Lihat\nSemua'),
    ];

    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 4,
      childAspectRatio: 0.78,
      children: items.map((item) => _buildMenuTile(item)).toList(),
    );
  }

  Widget _buildMenuTile(_MenuItem item) {
    return GestureDetector(
      onTap: item.onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: ClsColors.greyBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(item.icon, color: ClsColors.navy, size: 26),
          ),
          const SizedBox(height: 8),
          Text(
            item.label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: ClsColors.textDark,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Promo banner carousel ----------
  Widget _buildPromoBanner() {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 200,
            child: PageView(
              onPageChanged: (i) => setState(() => _bannerIndex = i),
              children: [
                _buildBannerSlide(),
                _buildSimpleBanner('Promo Spesial'),
                _buildSimpleBanner('Info Hukum Terbaru'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            final active = i == _bannerIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: active ? ClsColors.gold : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildBannerSlide() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: ClsColors.navyDark),
        // Decorative gavel/scale icon area on the right
        Positioned(
          right: -10,
          bottom: -10,
          child: Icon(
            Icons.gavel,
            size: 140,
            color: ClsColors.gold.withOpacity(0.25),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Konsultasi Hukum\nBersama Pengacara\nTerpercaya',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  height: 1.25,
                ),
              ),
              Row(
                children: [
                  _bannerFeature(Icons.shield, 'Aman &\nRahasia'),
                  const SizedBox(width: 14),
                  _bannerFeature(Icons.access_time, 'Respon\nCepat'),
                  const SizedBox(width: 14),
                  _bannerFeature(Icons.attach_money, 'Biaya\nTerjangkau'),
                ],
              ),
              const SizedBox(height: 4),
              ElevatedButton.icon(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: ClsColors.gold,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                icon: const Text(
                  'Mulai Konsultasi',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                label: const Icon(Icons.arrow_forward, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bannerFeature(IconData icon, String label) {
    return Expanded(
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: Colors.white.withOpacity(0.1),
            child: Icon(icon, color: ClsColors.gold, size: 14),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleBanner(String title) {
    return Container(
      color: ClsColors.navy,
      alignment: Alignment.center,
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ---------- Coupon bar ----------
  Widget _buildCouponBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: ClsColors.navy,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.percent, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Cek kupon kamu.',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: ClsColors.gold,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward,
              color: Colors.white,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Article header ----------
  Widget _buildArticleHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Artikel & Informasi Hukum',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        Text(
          'Lihat Semua',
          style: TextStyle(
            color: ClsColors.gold,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  // ---------- Category filter tabs ----------
  Widget _buildCategoryTabs() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final label = _categories[index];
          final selected = label == _selectedCategory;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = label),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? ClsColors.navy : ClsColors.greyBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : ClsColors.textDark,
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------- Bottom navigation ----------
  Widget _buildBottomNav() {
    return SizedBox(
      height: 78,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(Icons.home, 'Beranda', 0),
                _navItem(Icons.description_outlined, 'Riwayat', 1),
                const SizedBox(width: 56), // space for center FAB
                _navItem(Icons.chat_bubble_outline, 'Pesan', 3),
                _navItem(Icons.person_outline, 'Profil', 4),
              ],
            ),
          ),
          Positioned(
            top: -26,
            child: GestureDetector(
              onTap: () => setState(() => _navIndex = 2),
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: ClsColors.navy,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                ),
                child: Icon(Icons.balance, color: ClsColors.gold, size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index) {
    final selected = _navIndex == index;
    final color = selected ? ClsColors.navy : Colors.grey;
    return GestureDetector(
      onTap: () => setState(() => _navIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  _MenuItem(this.icon, this.label, {this.onTap});
}
