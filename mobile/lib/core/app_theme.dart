import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// File tema terpusat sesuai spesifikasi terukur antarmuka (UI).
/// Menggunakan nilai warna terukur, nonaktifkan Material 3 surface tint,
/// dan memaksakan tema terang dengan status bar hitam & ikon terang.
class AppTheme {
  // Nilai Warna Terukur (SPEC Terukur Fase 6b)
  static const Color primaryAmber = Color(0xFFFEC107);
  static const Color primaryYellow = primaryAmber; // Alias kompatibilitas
  static const Color backgroundCream = Color(0xFFFEF8E0);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color darkCard = Color(0xFF383838);
  static const Color searchBorderAmber = Color(0xFFFEC107);
  static const Color darkButton = Color(0xFF333333);
  static const Color fabPlusGreen = Color(0xFF85CD01);
  static const Color arrowCircleGrey = Color(0xFF949494);
  static const Color textDark = Color(0xFF212121);
  static const Color textMuted = Color(0xFF757575);
  static const Color noteLineColor = Color(0xFFE8E0BC);

  /// Dekorasi input teks umum aplikasi.
  static InputDecoration inputDecoration({
    required String hintText,
    String? errorText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF9E9E9E), fontSize: 15),
      errorText: errorText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: cardWhite,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: primaryAmber, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: primaryAmber, width: 2.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.8),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 2.2),
      ),
    );
  }

  /// ThemeData terpusat aplikasi (dipaksa tema terang, tanpa surface tint).
  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: backgroundCream,
      colorScheme: const ColorScheme.light(
        primary: primaryAmber,
        surface: backgroundCream,
        surfaceTint: Colors.transparent, // Nonaktifkan Material 3 surface tint
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryAmber,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.black, // Status bar hitam
          statusBarIconBrightness: Brightness.light, // Ikon status bar terang
          statusBarBrightness: Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          color: textDark,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: textDark),
      ),
    );
  }
}
