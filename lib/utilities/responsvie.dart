import 'package:flutter/material.dart';

class ResponsiveSize {
  final BuildContext _context;
  late final MediaQueryData _mediaQueryData;
  late final double _screenWidth;
  late final double _screenHeight;

  ResponsiveSize(this._context) {
    _mediaQueryData = MediaQuery.of(_context);
    _screenWidth = _mediaQueryData.size.width;
    _screenHeight = _mediaQueryData.size.height;
  }

  /// Returns the screen width.
  double get screenWidth => _screenWidth;

  /// Returns the screen height.
  double get screenHeight => _screenHeight;

  /// Returns a responsive width based on a percentage of the screen width.
  double widthPercentage(double percentage) {
    return _screenWidth * (percentage / 100);
  }

  /// Returns a responsive height based on a percentage of the screen height.
  double heightPercentage(double percentage) {
    return _screenHeight * (percentage / 100);
  }

  /// Returns a responsive size based on a reference width (e.g., design width).
  /// This scales a given value relative to a base design width.
  double responsiveWidth(double value, {double baseDesignWidth = 360}) {
    return (value / baseDesignWidth) * _screenWidth;
  }

  /// Returns a responsive size based on a reference height (e.g., design height).
  /// This scales a given value relative to a base design height.
  double responsiveHeight(double value, {double baseDesignHeight = 640}) {
    return (value / baseDesignHeight) * _screenHeight;
  }

  /// Returns true if the device is in portrait orientation.
  bool isPortrait() {
    return _mediaQueryData.orientation == Orientation.portrait;
  }

  /// Returns true if the device is in landscape orientation.
  bool isLandscape() {
    return _mediaQueryData.orientation == Orientation.landscape;
  }

  /// Returns true if the device is a small screen (e.g., phone).
  bool isSmallScreen() {
    return _screenWidth < 600; // Example breakpoint
  }

  /// Returns true if the device is a medium screen (e.g., tablet).
  bool isMediumScreen() {
    return _screenWidth >= 600 && _screenWidth < 1200; // Example breakpoint
  }

  /// Returns true if the device is a large screen (e.g., desktop).
  bool isLargeScreen() {
    return _screenWidth >= 1200; // Example breakpoint
  }

  // double responsiveFontSize(int i) {}
}
