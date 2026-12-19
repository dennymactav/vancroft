import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vancroft/register.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/screens/payment.dart';
import 'package:vancroft/services.dart/chatService.dart';
import 'package:vancroft/services.dart/presenceService.dart';
import 'package:vancroft/services.dart/websocket_service.dart';
import 'package:vancroft/utilities/inputGuard.dart';
import 'package:vancroft/utilities/serverClock.dart';
import '/MainScreen.dart';
//import '/register.dart';
import '/utilities/appClient.dart';
import '/utilities/colors.dart';
import '/utilities/shared_pref.dart';

class LoginScreen extends StatefulWidget {
  Map<dynamic, dynamic>? lawyerData;
  LoginScreen({super.key, this.lawyerData});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _agreedToTerms = true;
  final bool _emailVerified = true;
  final ApiClient _api = ApiClient();
  final _formKey = GlobalKey<FormState>();
  var now;

  /// Timer that ticks every second for real-time expiry countdown
  Timer? _expiryTimer;

  void getCompareed() {
    ServerClock.refreshIfStale(); // background, non-blocking

    final n = ServerClock.now();
    if (!mounted) return;
    setState(() {
      now = DateTime(n.year, n.month, n.day, n.hour, n.minute);
    });
    //  now = DateTime(n.year, n.month, n.day, n.hour, n.minute);
  }

  Future<void> loginData() async {
    Response<dynamic> response;
    SharePreferences sprefs = SharePreferences();
    final messenger = ScaffoldMessenger.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    try {
      response = await _api.post('/users/login', {
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
      });
      // print('response dari login ${widget.lawyerData!}');
      if (!mounted) return;
      print('Data berhasil dikirim: ${response.data}');

      if (response.statusCode == 200) {
        var encoder = JsonEncoder.withIndent('  ');
        final prettyJson = encoder.convert(response.data);
        sprefs.setPrefs('user', jsonEncode(response.data));
        final user = response.data['user'];
        final String role = user['role'];
        final int? myId = int.tryParse('${user['id']}');
        await sprefs.setPrefs('user', jsonEncode(response.data));
        await PresenceService().connectFromPrefs();

        if (widget.lawyerData != null &&
            widget.lawyerData!.isNotEmpty &&
            widget.lawyerData!['payment_id'] == null &&
            response.data['user']['role'] == 'client') {
          print('redirect null');
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => PaymentScreen(
                price:
                    widget.lawyerData!['price'] ??
                    widget.lawyerData!['lawyer_price'],
                lawyerData: widget.lawyerData,
              ),
            ),
          );
        } else if (widget.lawyerData != null &&
            widget.lawyerData!.isNotEmpty &&
            widget.lawyerData!['payment_id'] != null &&
            response.data['user']['role'] == 'client') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => ConsultationChatScreen(
                lawyer_id: '${widget.lawyerData?['id']}',
                lawyerName:
                    widget.lawyerData?['username'] ??
                    widget.lawyerData?['name']?.toString(),
                data: {
                  ...?widget.lawyerData,
                  'id': widget.lawyerData?['id'],
                  'lawyer_id': widget.lawyerData?['id'],
                  'client_id': response.data['user']['id'],
                  'name':
                      widget.lawyerData?['username'] ??
                      widget.lawyerData?['name']?.toString(),
                },
              ),
            ),
          );
        } else {
          print('user ${response.data['user']}');

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  MainScreen(role: response.data['user']['role']),
            ),
          );
        }
      }
    } on DioException catch (e) {
      // ✅ Prints: "User already exists with this email"

      // Show to user
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _api.extractMessage(e),
            style: TextStyle(color: Colors.amberAccent),
            //backgroundColor: Colors.red,
          ),
        ),
      );
    } catch (e) {
      print('Unknown error: $e'); // ← catches anything that's NOT DioException
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Form(
        key: _formKey,
        child: Stack(
          children: [
            // ── Background gym image (top half) ──────────────────────────
            Positioned.fill(
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Color(0xFF1A1A1A),
                        image: DecorationImage(
                          image: AssetImage('assets/asset_law.jpg'),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        ),
                      ),
                    ),
                  ),
                  // Reserve space for the bottom sheet
                  const SizedBox(height: 620),
                ],
              ),
            ),

            // ── Logo / Brand ──────────────────────────────────────────────
            Positioned(
              top: 60,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Text(
                        'ux',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'VANCROFT',
                    style: TextStyle(
                      fontSize: 22,
                      color: Colors.white,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),

            // ── Bottom Sheet Card ─────────────────────────────────────────
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Drag handle
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 24),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Title
                      const Text(
                        'login',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Sign up now to get started with an account',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // ── Username field ──────────────────────────────────

                      // ── Email field ─────────────────────────────────────
                      _buildLabel('Email'),
                      const SizedBox(height: 6),
                      _buildTextFormField(
                        controller: _emailController,
                        obscureText: false,
                        hint: 'Enter email',
                        keyboardType: TextInputType.emailAddress,
                        inputFormatters: InputGuard.email(),
                        validator: InputGuard.validateEmail,
                        suffixIcon: _emailVerified
                            ? const Icon(
                                Icons.check_circle_rounded,

                                color: AppColors.primaryColor,
                                size: 20,
                              )
                            : null,
                      ),
                      const SizedBox(height: 20),

                      _buildLabel('Password'),
                      const SizedBox(height: 6),
                      _buildTextFormField(
                        controller: _passwordController,
                        hint: 'Enter password',
                        obscureText: true,
                        inputFormatters: InputGuard.password(),
                        validator: InputGuard.validatePassword,
                        suffixIcon: null,
                      ),
                      const SizedBox(height: 20),

                      // ── Terms checkbox ──────────────────────────────────
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _agreedToTerms,
                              activeColor: AppColors.primaryColor,
                              checkColor: Colors.amber,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                              onChanged: (val) =>
                                  setState(() => _agreedToTerms = val ?? false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: RichText(
                              text: const TextSpan(
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.black87,
                                ),
                                children: [
                                  TextSpan(text: 'I agree to the '),
                                  TextSpan(
                                    text: 'Terms & Conditions',
                                    style: TextStyle(
                                      color: Color(0xFF1B4FD8),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  TextSpan(text: ' and '),
                                  TextSpan(
                                    text: 'Privacy Policy',
                                    style: TextStyle(
                                      color: Color(0xFF1B4FD8),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // ── Register button ─────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: () {
                            loginData();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.backColor,
                            foregroundColor: AppColors.textColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Login',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // ── Divider ─────────────────────────────────────────
                      Row(
                        children: [
                          Expanded(child: Divider(color: Colors.grey.shade300)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'Or create account with',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          ),
                          Expanded(child: Divider(color: Colors.grey.shade300)),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // ── Google button ───────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: OutlinedButton(
                          onPressed: () {},
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            foregroundColor: const Color.fromARGB(
                              221,
                              12,
                              8,
                              77,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Google "G" logo
                              _GoogleIcon(),
                              const SizedBox(width: 10),
                              const Text(
                                'Register with Google',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // ── Login link ──────────────────────────────────────
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,

                            MaterialPageRoute(
                              builder: (context) => RegisterScreen(),
                            ),
                          );
                        },
                        child: Center(
                          child: RichText(
                            text: const TextSpan(
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.black54,
                              ),
                              children: [
                                TextSpan(text: 'Already have an account? '),
                                TextSpan(
                                  text: 'Register',
                                  style: TextStyle(
                                    color: Color(0xFF1B4FD8),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        color: Colors.grey,
        fontWeight: FontWeight.w400,
      ),
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    IconData? prefixIcon,
    required bool obscureText,
    List<TextInputFormatter>? inputFormatters, // NEW
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      inputFormatters: inputFormatters, // NEW
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      enableSuggestions: !obscureText,
      autocorrect: false,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: Colors.black,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFF1F4F8), // light grey-blue fill
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey.shade400),
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: Colors.blueGrey.shade300, size: 20)
            : null,
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none, // no border stroke
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF1B4FD8), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.textColor, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.textColor, width: 1.5),
        ),
      ),
    );
  }
}

/// Simple Google "G" logo using a CustomPainter
class _GoogleIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    final double r = size.width / 2;

    final paintBlue = Paint()..color = const Color(0xFF4285F4);
    final paintRed = Paint()..color = const Color(0xFFEA4335);
    final paintYellow = Paint()..color = const Color(0xFFFBBC05);
    final paintGreen = Paint()..color = const Color(0xFF34A853);

    // Draw the full circle in blue first, then cover with arcs
    canvas.drawCircle(Offset(cx, cy), r, paintBlue);

    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r);

    // Red (top-right arc)
    canvas.drawArc(rect, -0.55, 1.6, true, paintRed);
    // Yellow (bottom-left arc)
    canvas.drawArc(rect, 2.2, 1.6, true, paintYellow);
    // Green (bottom-right arc)
    canvas.drawArc(rect, 1.0, 1.25, true, paintGreen);

    // White circle cutout center
    canvas.drawCircle(Offset(cx, cy), r * 0.65, Paint()..color = Colors.white);

    // White horizontal bar for the "G" cutout
    canvas.drawRect(
      Rect.fromLTWH(cx, cy - r * 0.18, r * 0.95, r * 0.36),
      Paint()..color = Colors.white,
    );

    // Re-draw blue on right half of cutout for the "G" shape
    canvas.drawRect(
      Rect.fromLTWH(cx, cy - r * 0.18, r * 0.95, r * 0.36),
      paintBlue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
