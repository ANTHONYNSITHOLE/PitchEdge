import 'package:flutter/material.dart';

class AppColors {
  // Backgrounds
  static const Color background = Color(0xFFF8FAFC); // Very Light Grey/White
  static const Color surface = Colors.white; // Pure White for Cards
  static const Color border = Color(0xFFE2E8F0); // Light grey border for cards

  // Accents (Sky Blue Theme)
  static const Color primary = Color(
    0xFF0284C7,
  ); // Sky Blue (Dark enough to read on white)
  static const Color primaryLight = Color(
    0xFF38BDF8,
  ); // Light Sky Blue (for gradients)
  static const Color warning = Color(0xFFF59E0B); // Gold
  static const Color danger = Color(0xFFEF4444); // Red

  // Text
  static const Color textPrimary = Color(
    0xFF0F172A,
  ); // Dark Slate (almost black)
  static const Color textSecondary = Color(0xFF64748B); // Grey
}
