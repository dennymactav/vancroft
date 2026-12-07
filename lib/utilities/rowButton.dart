import 'package:flutter/material.dart';
import 'package:vancroft/utilities/grad.dart';
import 'package:vancroft/utilities/responsvie.dart';

class SubmitButtonRow extends StatelessWidget {
  final VoidCallback onSubmit;
  final Widget rightWidget;
  final String buttonText;

  const SubmitButtonRow({
    super.key,
    required this.onSubmit,
    required this.rightWidget,
    this.buttonText = 'Submit',
  });

  @override
  Widget build(BuildContext context) {
    final med = MediaQuery.of(context).size;
    final responsive = ResponsiveSize(context);
    return SizedBox(
      height: responsive.heightPercentage(8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: onSubmit,
            child: Container(
              width: med.width * 0.35,

              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: AppGradients.blueGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              height: responsive.heightPercentage(8),
              child: Text(
                buttonText,
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
          ),
          rightWidget,
        ],
      ),
    );
  }
}
