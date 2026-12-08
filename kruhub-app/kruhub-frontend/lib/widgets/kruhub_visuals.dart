import 'package:flutter/material.dart';

abstract final class KruHubVisuals {
  static const background = Color(0xFF0F0F10);
  static const surface = Color(0xFF1C1C1E);
  static const raisedSurface = Color(0xFF2C2C2E);

  static BoxDecoration cardDecoration({double radius = 20}) => BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.055)),
    boxShadow: const [
      BoxShadow(
        color: Color.fromRGBO(0, 0, 0, 0.18),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ],
  );
}
