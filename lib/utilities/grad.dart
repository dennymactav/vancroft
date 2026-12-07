import 'package:flutter/material.dart';

class AppGradients {
  static const LinearGradient orangesGradient = LinearGradient(
    colors: [Color.fromARGB(255, 250, 149, 81), Color(0xFF143A30)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient blueGradient = LinearGradient(
    colors: [Color.fromARGB(255, 18, 97, 187), Color(0xFF143A30)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient greyGradient = LinearGradient(
    colors: [Colors.grey, Colors.grey],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static LinearGradient redGradient = LinearGradient(
    colors: [
      Colors.red.shade400,
      Colors.red.shade500,
      Colors.red.shade900,
    ], // Shades of red
    begin: Alignment.topLeft, // Starting point of the gradient
    end: Alignment.bottomRight, // Ending point of the gradient
    // You can also add stops to control the distribution of colors
    // stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient yellowGradient = LinearGradient(
    colors: [
      Color.fromARGB(255, 234, 142, 49),
      Color.fromARGB(255, 255, 204, 10),
    ],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const RadialGradient radialBlackGradient = RadialGradient(
    center: Alignment(-0.6, -0.6), // upper-left glow
    radius: 1.2,
    colors: [
      Color(0xFF4A4A4A), // bright spot
      Color(0xFF1E1E1E), // mid dark
      Color(0xFF0A0A0A), // deep black edge
    ],
    stops: [0.0, 0.4, 1.0],
  );
  static const LinearGradient blueGreen = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [
      Color(0xFF00A1FF), // Blue
      Color(0xFF00FF8F), // Green/Cyan
    ],
  );

  static const shadow = [
    BoxShadow(
      color: Color.fromRGBO(99, 99, 99, 0.2),
      blurRadius: 8,
      spreadRadius: 0,
      offset: Offset(0, 2),
    ),
  ];
}
