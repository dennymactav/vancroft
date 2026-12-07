
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
//import 'package:introduction_screen/introduction_screen.dart';
//import '/screens/join.dart';

class Img extends StatelessWidget {
  final String? src;
  const Img({super.key, this.src});

  //Img({src});

  @override
  Widget build(BuildContext context) {
    return Image.asset(src!);
  }
  //return Image.asset(src);
}
