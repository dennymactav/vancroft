import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
// TODO: adjust this import to the file where ClsColors is defined
// (ideally move ClsColors into its own file, e.g. utilities/colors.dart)
import 'package:vancroft/listSkill.dart' show ClsColors;
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/screens/payment.dart';
import 'package:vancroft/utilities/appClient.dart';
import 'package:vancroft/utilities/formatCurrency.dart';
import 'package:vancroft/utilities/shared_pref.dart';

// ---------- Model ----------
class LawyerProfile {
  final String name;
  final String specialization;
  final String? photoUrl;
  final String price;
  final int experienceYears;
  final double rating;
  final bool isOnline;
  final bool isPicked;
  final List<ReviewTag> tags;
  final String university;
  final String practiceAt;
  final String licenseNumber;

  const LawyerProfile({
    required this.name,
    required this.specialization,
    required this.price,
    required this.experienceYears,
    required this.rating,
    required this.university,
    required this.practiceAt,
    required this.licenseNumber,
    this.photoUrl,
    this.isOnline = true,
    this.isPicked = false,
    this.tags = const [],
  });
}

class ReviewTag {
  final String label;
  final int count;
  const ReviewTag(this.label, this.count);
}

// ---------- Screen ----------
class LawyerDetailScreen extends StatefulWidget {
  final Map<dynamic, dynamic>? lawyer;

  LawyerDetailScreen({super.key, this.lawyer});
  @override
  State<LawyerDetailScreen> createState() => _LawyerDetailScreenState();
}

class _LawyerDetailScreenState extends State<LawyerDetailScreen> {
  Map<String, dynamic> user = {};
  late String selectedPracticeArea;
  final ApiClient _api = ApiClient();
  Map<dynamic, dynamic> paymentData = {};
  Map<dynamic, dynamic> concriegeData = {};

  Future<void> initData() async {
    SharePreferences sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();
    print('init data lawyer ${widget.lawyer}');
    final paymentId = widget.lawyer?['payment_id'];
    final lawyerId = widget.lawyer?['lawyer_id'] ?? widget.lawyer?['id'];
    final clientId = prefUser['user']?['id'];
    print('DEBUG lawyer paymentId: $paymentId (${paymentId.runtimeType})');
    if (paymentId != null) {
      try {
        final respayment = await _api.post('/concriege/concriege_data', {
          'lawyer_id': '$lawyerId',
          'client_id': '$clientId',
        });
        //print('respayment ${respayment.data}');
        setState(() {
          concriegeData = Map<dynamic, dynamic>.from(respayment.data);
        });
        //print('response payment_id: ${respayment.data}');

        if (respayment.statusCode == 200 && respayment.data != null) {
          paymentData = respayment.data is Map ? respayment.data : {};
        }
      } on DioException catch (e) {
        print('Error fetching payment by id: ${_api.extractMessage(e)}');
      } catch (e) {
        print('Unknown error fetching payment: $e');
      }
    }

    if (!mounted) return;
    setState(() {
      user = Map<String, dynamic>.from(prefUser);
    });
  }

  num _toNum(dynamic v) {
    if (v is num) return v;
    return num.tryParse('$v'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
  }

  num get _price =>
      _toNum(widget.lawyer?['price'] ?? widget.lawyer?['total_cost']);

  /*static const LawyerProfile defaultLawyer = LawyerProfile(
    name: 'Budi Santoso, S.H., M.H.',
    specialization: 'Spesialis Hukum Pidana & Perdata',
    price: 'Rp 150.000 / sesi',
    experienceYears: 8,
    rating: 4.85,
    university: 'Universitas Indonesia (S1, S2)',
    practiceAt: 'Kantor Advokat Vancroft & Rekan, Jakarta',
    licenseNumber: 'PERADI / 18.04521',
    photoUrl: null,
    isOnline: true,
    isPicked: true,
    tags: [
      ReviewTag('Sangat Komunikatif', 124),
      ReviewTag('Solutif & Cepat', 98),
      ReviewTag('Penjelasan Mudah Dipahami', 85),
    ],
  );
*/
  //LawyerProfile get _data => lawyer ?? defaultLawyer;
  @override
  void initState() {
    super.initState();
    initData();
  }

  static const _priceBg = Color(0xFFE9F1FB);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ClsColors.greyBg,
      body: SafeArea(
        child: Stack(
          children: [
            // ----- Card -----
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildPhotoHeader(),
                            const Divider(height: 1, color: Color(0xFFE8E8EE)),
                            _buildNameSection(),
                            _buildPriceBar(),
                            const SizedBox(height: 20),
                            _buildReviewSection(),
                            const SizedBox(height: 8),
                            _buildInfoSection(),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                    _buildChatButton(context),
                  ],
                ),
              ),
            ),

            // ----- Back button (overlaps card edge) -----
            Positioned(
              top: 16,
              left: 4,
              child: _circleButton(
                Icons.arrow_back,
                onTap: () => Navigator.maybePop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Photo header ----------
  Widget _buildPhotoHeader() {
    final url = ApiClient.resolveFileUrl(
      'uploads/profile_lawyer/${widget.lawyer!['userid']}/${widget.lawyer!['avatar']}',
    );

    return SizedBox(
      height: 290,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              color: Colors.white,
              child: (url != null && url.startsWith('http'))
                  ? Image.network(
                      url,
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
                      errorBuilder: (context, error, stackTrace) =>
                          _photoPlaceholder(),
                    )
                  : _photoPlaceholder(),
            ),
          ),
          if (widget.lawyer?['isOnline'] == true ||
              widget.lawyer?['is_online'] == true ||
              widget.lawyer?['is_online'] == 1 ||
              widget.lawyer?['is_online'] == '1' ||
              widget.lawyer?['is_online'] == 'true')
            Positioned(
              bottom: 14,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF22C55E),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Online',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ClsColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _photoPlaceholder() {
    return Container(
      color: ClsColors.greyBg,
      alignment: Alignment.bottomCenter,
      child: widget.lawyer!['avatar'] == null
          ? Icon(Icons.person, size: 220, color: Colors.grey.shade400)
          : Image.network(
              ApiClient.resolveFileUrl(
                'uploads/profile_lawyer/${widget.lawyer!['userid']}/${widget.lawyer!['avatar']}',
              ),
            ),
    );
  }

  // ---------- Name / specialization / chips ----------
  Widget _buildNameSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.lawyer?['username'] ?? "",
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: ClsColors.textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.lawyer?['skill'] ?? "",
            style: TextStyle(fontSize: 14.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.lawyer?['isPicked'] == true)
                _chip(
                  icon: Icons.verified,
                  label: 'Pengacara Pilihan',
                  iconColor: ClsColors.gold,
                  bg: ClsColors.gold.withOpacity(0.12),
                  textColor: const Color(0xFF8A5A00),
                  trailing: Icons.chevron_right,
                ),
              _chip(
                icon: Icons.work,
                label: '${widget.lawyer?['count'] ?? 0} tahun',
                iconColor: Colors.grey.shade700,
                bg: ClsColors.greyBg,
                textColor: ClsColors.textDark,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required IconData icon,
    required String label,
    required Color iconColor,
    required Color bg,
    required Color textColor,
    IconData? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 2),
            Icon(trailing, size: 16, color: textColor),
          ],
        ],
      ),
    );
  }

  // ---------- Price bar ----------
  Widget _buildPriceBar() {
    return Container(
      width: double.infinity,
      color: _priceBg,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Text(
        '${CurrencyFormatter.idr.format(_price)}',
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: ClsColors.textDark,
        ),
      ),
    );
  }

  // ---------- Reviews ----------
  Widget _buildReviewSection() {
    final double rating = (widget.lawyer?['rating'] as num?)?.toDouble() ?? 0.0;
    final List tags = (widget.lawyer?['tags'] as List?) ?? [];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Ulasan Pengacara',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ClsColors.textDark,
                ),
              ),
              InkWell(
                onTap: () {
                  // TODO: open all reviews
                },
                child: const Row(
                  children: [
                    Text(
                      'Lihat Semua',
                      style: TextStyle(
                        color: ClsColors.gold,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.chevron_right, color: ClsColors.gold, size: 20),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                rating.toStringAsFixed(2),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: ClsColors.textDark,
                ),
              ),
              const SizedBox(width: 10),
              _buildStars(rating),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Yang disukai klien',
              style: TextStyle(fontSize: 16, color: ClsColors.textDark),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: tags
                  .map(
                    (t) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: Text(
                        '${t.label} (${t.count})',
                        style: const TextStyle(
                          fontSize: 14,
                          color: ClsColors.textDark,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStars(double rating) {
    return Row(
      children: List.generate(5, (i) {
        IconData icon;
        if (rating >= i + 1) {
          icon = Icons.star;
        } else if (rating > i && rating - i >= 0.5) {
          icon = Icons.star_half;
        } else {
          icon = Icons.star_border;
        }
        return Icon(icon, color: const Color(0xFFFFB800), size: 22);
      }),
    );
  }

  // ---------- Info (education, practice, license) ----------
  Widget _buildInfoSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const Divider(height: 28, color: Color(0xFFE8E8EE)),
          _infoRow(
            icon: Icons.school,
            color: ClsColors.navy,
            title: 'Alumnus',
            value: widget.lawyer!['education'] ?? "",
          ),
          const SizedBox(height: 20),
          _infoRow(
            icon: Icons.business,
            color: Colors.teal,
            title: 'Praktik di',
            value: widget.lawyer!['officeAddress'] ?? "",
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ClsColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.35,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------- Bottom chat button ----------
  Widget _buildChatButton(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: () {
            // print(user);
            print('concriege ${concriegeData['status']}');
            if (user.isEmpty) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => LoginScreen(lawyerData: widget.lawyer!),
                ),
              );
            } else if (concriegeData.isEmpty && user.isNotEmpty ||
                concriegeData['status'] == 'expired' && user.isNotEmpty) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PaymentScreen(
                    price: "Rp.${widget.lawyer!['price']}",
                    lawyerData: widget.lawyer,
                  ),
                ),
              );
            } else if (concriegeData['status'] == 'paid' && user.isNotEmpty) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ChatScreen(
                    lawyerId: '${widget.lawyer?['id']}',
                    isOnline: widget.lawyer?['isOnline'],
                    // isOnline:
                    //     widget.lawyer?['isOnline'] == true ||
                    //     widget.lawyer?['is_online'] == true ||
                    //     widget.lawyer?['is_online'] == 1 ||
                    //     widget.lawyer?['is_online'] == '1' ||
                    //     widget.lawyer?['is_online'] == 'true',
                    lawyerName:
                        widget.lawyer?['username'] ??
                        widget.lawyer?['name']?.toString() ??
                        widget.lawyer?['lawyer_name']?.toString(),
                    data: {
                      ...?widget.lawyer,
                      'id': widget.lawyer?['id'],
                      'lawyer_id': widget.lawyer?['id'],
                      'request_time': concriegeData['requested_time'],
                      'client_id': user?['user']?['id'],
                      'name':
                          widget.lawyer?['username'] ?? widget.lawyer?['name'],
                    },
                  ),
                ),
              );
            }

            // TODO: start chat / consultation
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: ClsColors.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          child: const Text(
            'Lanjutkan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  // ---------- Helpers ----------
  Widget _circleButton(IconData icon, {required VoidCallback onTap}) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(icon, color: ClsColors.navy, size: 24),
        ),
      ),
    );
  }
}
