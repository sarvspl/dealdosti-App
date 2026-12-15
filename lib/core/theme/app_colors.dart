import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand & Gradients
  static const Color splashOrange = Color(0xFFF67F06);
  static const Color splashCream = Color(0xFFFFF1E3);
  static const Color buttonYellow = Color(0xFFFFCF30);
  static const Color buttonOrange = Color(0xFFFF6B29);
  static const Color buttonBorder = Color(0xFFFDB795);
  static const Color welcomeHeaderBg = Color(0xFFFFE4C8);

  // Neutrals & Surfaces
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkButton = Color(0xFF222222);
  static const Color textPrimary = Color(0xFF1E1E1E);
  static const Color textSecondary = Color(0xFF7A7A7A);
  static const Color textHint = Color(0xFF9E9E9E);
  static const Color inputFill = Color(0xFFF8F9FA);
  static const Color otpFill = Color(0xFFF7F8FC);
  static const Color backButtonGrey = Color(0xFFEEEEEE);
  static const Color dividerGrey = Color(0xFFE5E5E5);
  static const Color outlineBorder = Color(0xFF222222);

  // Links & Status
  static const Color linkOrange = Color(0xFFF67F06);
  static const Color forgotRed = Color(0xFFE53935);
  static const Color errorRed = Color(0xFFD32F2F);
  static const Color successGreen = Color(0xFF2E7D32);

  // Exact CSS: linear-gradient(360deg, #F67F06 13.03%, #FFF1E3 85.41%)
  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [splashOrange, splashCream],
    stops: [0.1303, 0.8541],
  );

  // Exact CSS: linear-gradient(269.84deg, #FFCF30 3.36%, #FF6B29 99.86%)
  static const LinearGradient splashButtonGradient = LinearGradient(
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
    colors: [buttonYellow, buttonOrange],
    stops: [0.0336, 0.9986],
  );
}
