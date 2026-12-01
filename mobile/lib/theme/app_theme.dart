import 'package:flutter/material.dart';

class AppTheme {
  static const Color seed = Color(0xFF6C5CE7);
  static ThemeData light = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: seed),
  );
  static ThemeData dark = ThemeData(
    useMaterial3: true,
    colorScheme:
        ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
  );
}
