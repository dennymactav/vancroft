import 'package:flutter/material.dart';
import 'package:vancroft/utilities/responsvie.dart';

class ButtonOutline extends StatelessWidget {
  // final GlobalKey<FormState> formKey;
  final String title;

  final double? sizeheight;
  final IconData? icon;
  final double? sizeWidth;
  final double? size;
  final VoidCallback onTap;

  const ButtonOutline({
    super.key,
    required this.title,
    this.icon,
    this.sizeheight,
    this.sizeWidth,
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
          // color: Colors.blueAccent,
          borderRadius: BorderRadius.circular(10),
          border: BoxBorder.all(
            color: const Color.fromARGB(255, 18, 70, 112),
            width: 1.5,
          ),
        ),
        height: sizeheight,
        width: sizeWidth,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // SizedBox(width: icon == null ? responsive.screenWidth * 0.2 : 0),
            Center(
              child: Text(
                title,
                style: TextStyle(
                  color: const Color.fromARGB(255, 22, 78, 124),
                  fontWeight: FontWeight.bold,
                  fontSize: size,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(width: icon != null ? responsive.responsiveWidth(30) : 0),
            icon != null ? Icon(icon, color: Colors.white) : Container(),
            // icon != null ? Icon(icon, color: Colors.white) : null,
          ],
        ),
      ),
    );
  }
}
