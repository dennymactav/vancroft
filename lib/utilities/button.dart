import 'package:flutter/material.dart';
import 'package:vancroft/utilities/responsvie.dart';

class Button extends StatelessWidget {
  // final GlobalKey<FormState> formKey;
  final String title;
  final double? widthbutton;
  final double? heightbutton;
  final IconData? icon;
  final double? size;
  final VoidCallback onTap;

  const Button({
    super.key,
    required this.title,
    this.widthbutton,
    this.heightbutton,
    this.icon,
    this.size,

    //   required this.formKey,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveSize(context);

    return GestureDetector(
      onTap: () {
        onTap();
      },

      child: Container(
        decoration: BoxDecoration(
          color: const Color.fromARGB(255, 24, 57, 114),
          borderRadius: BorderRadius.circular(10),
        ),
        height: heightbutton,
        width: widthbutton,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            //  SizedBox(width: icon == null ? responsive.screenWidth * 0.2 : 0),
            Center(
              child: Text(
                title,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: size,
                ),
              ),
            ),
            SizedBox(width: icon != null ? responsive.responsiveWidth(30) : 0),

            icon != null ? Icon(icon, color: Colors.white) : Container(),
          ],
        ),
      ),
    );
  }
}
