import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/editProfile.dart';
import 'package:vancroft/services.dart/presenceService.dart';
import 'package:vancroft/utilities/appClient.dart' show ApiClient;
import 'package:vancroft/utilities/shared_pref.dart';
import 'package:vancroft/home.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<dynamic, dynamic> user = {};
  bool _isLoading = true;
  late final String _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final sprefs = SharePreferences();
    try {
      final prefUser = await sprefs.getPrefsUser();
      if (mounted) {
        setState(() {
          user = Map<dynamic, dynamic>.from(prefUser);
          _isLoading = false;
          _avatarUrl = ApiClient.resolveFileUrl(
            'uploads/profiles/${prefUser['user']['id']}/${prefUser['user']['avatar']}',
          );
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }

    if (user.isEmpty) {
      // No session -> bounce to login.
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LoginScreen()),
      );
      return;
    }
  }

  String get _userName =>
      user['name']?.toString() ??
      user['user']?['name']?.toString() ??
      'Pengguna';

  String get _userEmail =>
      user['email']?.toString() ??
      user['user']?['email']?.toString() ??
      'email@example.com';

  String get _userRole =>
      user['role']?.toString() ?? user['user']?['role']?.toString() ?? 'client';

  String get _userPhone =>
      user['phone']?.toString() ?? user['user']?['phone']?.toString() ?? '-';

  String get _userInitials {
    final name = _userName;
    if (name.isEmpty || name == 'Pengguna') return 'P';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Keluar',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text('Apakah Anda yakin ingin keluar dari akun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Batal', style: TextStyle(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: ClsColors.navy,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final sprefs = SharePreferences();
      await sprefs.removeAll();
      PresenceService().disconnect(); // clears user, token and watch list
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator(color: ClsColors.navy)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          // ---------- Profile header with navy background ----------
          SliverToBoxAdapter(child: _buildProfileHeader()),

          // ---------- Content ----------
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  _buildBalanceCard(),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Akun Saya'),
                  const SizedBox(height: 12),
                  _buildMenuCard([
                    _ProfileMenuItem(
                      icon: Icons.person_outline,
                      label: 'Edit Profil',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditScreen(user: user['user']),
                          ),
                        );
                      },
                    ),
                    _ProfileMenuItem(
                      icon: Icons.verified_user_outlined,
                      label: 'Verifikasi Identitas',
                      badge: 'Belum',
                      badgeColor: ClsColors.gold,
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.location_on_outlined,
                      label: 'Alamat Saya',
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.lock_outline,
                      label: 'Ubah Password',
                      onTap: () {},
                    ),
                  ]),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Layanan Hukum'),
                  const SizedBox(height: 12),
                  _buildMenuCard([
                    _ProfileMenuItem(
                      icon: Icons.description_outlined,
                      label: 'Riwayat Konsultasi',
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.gavel,
                      label: 'Kasus Saya',
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.receipt_long_outlined,
                      label: 'Riwayat Transaksi',
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.bookmark_outline,
                      label: 'Artikel Tersimpan',
                      onTap: () {},
                    ),
                  ]),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Pengaturan'),
                  const SizedBox(height: 12),
                  _buildMenuCard([
                    _ProfileMenuItem(
                      icon: Icons.notifications_outlined,
                      label: 'Notifikasi',
                      hasSwitch: true,
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.language,
                      label: 'Bahasa',
                      trailing: 'Indonesia',
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.help_outline,
                      label: 'Pusat Bantuan',
                      onTap: () {},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.info_outline,
                      label: 'Tentang Aplikasi',
                      onTap: () {},
                    ),
                  ]),
                  const SizedBox(height: 24),
                  _buildLogoutButton(),
                  const SizedBox(height: 16),
                  _buildAppVersion(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Profile header ----------
  Widget _buildProfileHeader() {
    return Container(
      decoration: const BoxDecoration(
        color: ClsColors.navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            children: [
              // Top bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Profil',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.settings_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Avatar + info row
              Row(
                children: [
                  // Avatar
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ClsColors.gold, width: 2.5),
                    ),
                    child: CircleAvatar(
                      radius: 33,
                      backgroundColor: ClsColors.navyDark,
                      child: user['user']['avatar'] == null
                          ? Text(
                              _userInitials,
                              style: const TextStyle(
                                color: ClsColors.gold,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : Image.network(_avatarUrl, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Name + email + role
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _userName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _userEmail,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: ClsColors.gold.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _userRole == 'lawyer'
                                    ? Icons.gavel
                                    : Icons.person,
                                color: ClsColors.gold,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _userRole == 'lawyer' ? 'Pengacara' : 'Klien',
                                style: const TextStyle(
                                  color: ClsColors.goldLight,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Stats row
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem('Konsultasi', '0'),
                    _buildStatDivider(),
                    _buildStatItem('Kasus', '0'),
                    _buildStatDivider(),
                    _buildStatItem('Dokumen', '0'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.6),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(
      width: 1,
      height: 32,
      color: Colors.white.withOpacity(0.15),
    );
  }

  // ---------- Balance card ----------
  Widget _buildBalanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: ClsColors.navy,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: ClsColors.navy.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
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
            child: const Icon(Icons.balance, color: ClsColors.gold, size: 26),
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: ClsColors.gold,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Top Up',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                SizedBox(width: 4),
                Icon(Icons.add, color: Colors.white, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _navBgColors = [
    Color.fromARGB(102, 207, 247, 240), // blue
    Color.fromARGB(102, 250, 209, 221), // pink
    Color.fromARGB(102, 209, 247, 210), // green
    Color.fromARGB(102, 246, 236, 207), // yellow
    Color.fromARGB(102, 237, 204, 243), // purple (for 5th item)
  ];

  static const _iconColors = [
    Color.fromARGB(255, 43, 108, 177), // blue
    Color.fromARGB(255, 166, 67, 97), // pink
    Color.fromARGB(255, 69, 232, 74), // green
    Color.fromARGB(255, 242, 208, 69), // yellow
    Color.fromARGB(255, 122, 16, 141), // purple (for 5th item)
  ];

  // ---------- Section title ----------
  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.bold,
        color: ClsColors.textDark,
      ),
    );
  }

  // ---------- Menu card ----------
  Widget _buildMenuCard(List<_ProfileMenuItem> items) {
    return Container(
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
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isLast = index == items.length - 1;

          return Column(
            children: [
              InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.vertical(
                  top: index == 0 ? const Radius.circular(16) : Radius.zero,
                  bottom: isLast ? const Radius.circular(16) : Radius.zero,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: ClsColors.greyBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(item.icon, color: ClsColors.navy, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          item.label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ClsColors.textDark,
                          ),
                        ),
                      ),
                      if (item.badge != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (item.badgeColor ?? ClsColors.gold)
                                .withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            item.badge!,
                            style: TextStyle(
                              color: item.badgeColor ?? ClsColors.gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (item.trailing != null) ...[
                        Text(
                          item.trailing!,
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (item.hasSwitch)
                        SizedBox(
                          height: 24,
                          child: Switch(
                            value: true,
                            onChanged: (val) {},
                            activeColor: ClsColors.gold,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        )
                      else
                        Icon(
                          Icons.chevron_right,
                          color: Colors.grey.shade400,
                          size: 22,
                        ),
                    ],
                  ),
                ),
              ),
              if (!isLast)
                Padding(
                  padding: const EdgeInsets.only(left: 70),
                  child: Divider(height: 1, color: Colors.grey.shade100),
                ),
            ],
          );
        }),
      ),
    );
  }

  // ---------- Logout button ----------
  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton.icon(
        onPressed: _logout,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.red.shade300),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          foregroundColor: Colors.red.shade600,
        ),
        icon: const Icon(Icons.logout, size: 20),
        label: const Text(
          'Keluar',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // ---------- App version ----------
  Widget _buildAppVersion() {
    return Center(
      child: Text(
        'Vancroft v1.0.0',
        style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
      ),
    );
  }
}

// ---------- Menu item model ----------
class _ProfileMenuItem {
  final IconData icon;
  final String label;
  final String? badge;
  final Color? badgeColor;
  final String? trailing;
  final bool hasSwitch;
  final VoidCallback? onTap;

  _ProfileMenuItem({
    required this.icon,
    required this.label,
    this.badge,
    this.badgeColor,
    this.trailing,
    this.hasSwitch = false,
    this.onTap,
  });
}
