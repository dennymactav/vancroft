import 'package:flutter/material.dart';

class AppSize {
  final BuildContext context;
  late final MediaQueryData _mediaQuery;

  AppSize(this.context) {
    _mediaQuery = MediaQuery.of(context);
  }

  double get width => _mediaQuery.size.width;
  double get height => _mediaQuery.size.height;

  double wp(double percent) => width * percent / 100;
  double hp(double percent) => height * percent / 100;
  double sp(double scale) => height * scale / 100; // scalable text
}
