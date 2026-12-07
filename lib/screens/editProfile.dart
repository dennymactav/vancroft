import 'dart:io';
import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:vancroft/profile.dart';
import 'package:vancroft/utilities/shared_pref.dart';
import '/loginScreen.dart';
import '/utilities/appClient.dart';
import '/utilities/colors.dart';
import 'package:dio/dio.dart';
import '/utilities/image_uploader.dart';

ImageUploadUtils imgupload = ImageUploadUtils();

class EditScreen extends StatefulWidget {
  Map? user;
  EditScreen({super.key, this.user});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _usernameController = TextEditingController(text: '');
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController(text: '');
  bool _agreedToTerms = true;
  final bool _emailVerified = true;
  final ApiClient _api = ApiClient();

  File? _image;
  Future<void> _pickImage() async {
    final image = await imgupload.showPickerSheet(context);
    if (image != null) {
      setState(() {
        _image = image;
      });
    }
  }

  void initData() {
    _emailController.text = widget.user!['email'] ?? '';
    _usernameController.text = widget.user!['name'] ?? '';
  }

  @override
  void initState() {
    print('user ${widget.user}');
    initData();
    // TODO: implement initState
    super.initState();
  }

  Future<void> saveData() async {
    final fileParts = <dio.MultipartFile>[];
    String url = '/api/auth/update-profile';
    if (widget.user!['role'] == 'lawyer') {
      url = '/api/auth/update-profile-lawyer';
    }

    if (_image != null) {
      fileParts.add(
        await dio.MultipartFile.fromFile(
          _image!.path,
          filename: _image!.path.split('/').last,
        ),
      );
    }

    final data = <String, dynamic>{
      'username': _usernameController.text,
      'name': _usernameController.text,
      'email': _emailController.text,
      'role': widget.user!['role'],
    };
    if (_passwordController.text.isNotEmpty) {
      data['password'] = _passwordController.text;
    }
    if (fileParts.isNotEmpty) data['documents'] = fileParts;

    try {
      final response = await _api.putForm(url, dio.FormData.fromMap(data));
      print('Response: ${response.statusCode} ${response.data}');
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => ProfileScreen()),
      );
      // Show success feedback here if needed
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_api.extractMessage(e))));
    } catch (e) {
      if (!mounted) return;
      _Warning('Upload failed: $e');
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _Warning(msg) {
    var snackBar = SnackBar(content: Text('$msg'), backgroundColor: Colors.red);

    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ── Background gym image (top half) ──────────────────────────
          Positioned.fill(
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFF1A1A1A),
                      image: DecorationImage(
                        image: NetworkImage(
                          'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800',
                        ),
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                      ),
                    ),
                  ),
                ),
                // Reserve space for the bottom sheet
                const SizedBox(height: 420),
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
                  'candil',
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
                      'Edit an Account',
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
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        margin: EdgeInsets.symmetric(
                          horizontal: MediaQuery.of(context).size.width * 0.35,
                        ),
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                              width: 3,
                            ),
                            color: const Color(0xFF2E2E4E),
                          ),
                          child: ClipOval(
                            child: _image != null
                                ? Image.file(
                                    _image!,
                                    fit: BoxFit.cover,
                                    width: 90,
                                    height: 90,
                                  )
                                : const Icon(
                                    Icons.person,
                                    size: 56,
                                    color: Colors.white54,
                                  ),
                          ),
                        ),
                      ),
                    ),

                    // ── Username field ──────────────────────────────────
                    _buildLabel('Username'),
                    const SizedBox(height: 6),
                    _buildTextFormField(
                      controller: _usernameController,
                      obsecuretext: false,
                      hint: 'Enter username',
                      suffixIcon: null,
                    ),
                    const SizedBox(height: 20),

                    // ── Email field ─────────────────────────────────────
                    _buildLabel('Email'),
                    const SizedBox(height: 6),
                    _buildTextFormField(
                      controller: _emailController,
                      hint: 'Enter email',
                      readonly: true,
                      obsecuretext: false,
                      keyboardType: TextInputType.emailAddress,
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
                      obsecuretext: true,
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
                          saveData();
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
                          'Saved',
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
                          foregroundColor: Colors.black87,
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
                            builder: (context) => LoginScreen(),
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
                                text: 'Login',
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
    bool? readonly,
    required bool obsecuretext,
    IconData? prefixIcon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: hint == 'Enter email' ? true : false,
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
