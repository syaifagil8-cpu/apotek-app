import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class Warna {
  static const primer = Color(0xFF0F9D8A);
  static const primerTua = Color(0xFF0B7F70);
  static const gradAtas = Color(0xFF13AE97);
  static const gradTengah = Color(0xFF0D8A7A);
  static const gradBawah = Color(0xFF08675E);

  static const latar = Color(0xFFF4F7F6);
  static const mint = Color(0xFFE6F5F3);
  static const garis = Color(0xFFE5E7EB);
  static const teks = Color(0xFF1F2937);
  static const teksSamar = Color(0xFF6B7280);

  static const peringatanLatar = Color(0xFFFFFBEB);
  static const peringatanIsi = Color(0xFFFEF3C7);
  static const peringatanTeks = Color(0xFF92400E);
}

ThemeData temaApotek() {
  final skema = ColorScheme.fromSeed(
    seedColor: Warna.primer,
    brightness: Brightness.light,
  ).copyWith(
    primary: Warna.primer,
    onPrimary: Colors.white,
    primaryContainer: Warna.mint,
    onPrimaryContainer: Warna.primerTua,
    surface: Colors.white,
    onSurface: Warna.teks,
  );

  final dasar = ThemeData(useMaterial3: true, colorScheme: skema);
  final teksTema = GoogleFonts.plusJakartaSansTextTheme(dasar.textTheme)
      .apply(bodyColor: Warna.teks, displayColor: Warna.teks);

  OutlineInputBorder garisInput(Color c, [double lebar = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: lebar),
      );

  final bentukTombol =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final gayaTombol = GoogleFonts.plusJakartaSans(
    fontWeight: FontWeight.w700,
    fontSize: 15,
  );

  return dasar.copyWith(
    scaffoldBackgroundColor: Warna.latar,
    textTheme: teksTema,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Warna.teks,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: teksTema.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 18,
        color: Warna.teks,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: garisInput(Warna.garis),
      enabledBorder: garisInput(Warna.garis),
      focusedBorder: garisInput(Warna.primer, 1.5),
      errorBorder: garisInput(Colors.red.shade400),
      focusedErrorBorder: garisInput(Colors.red.shade400, 1.5),
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: bentukTombol,
        textStyle: gayaTombol,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: bentukTombol,
        side: const BorderSide(color: Warna.garis),
        foregroundColor: Warna.primerTua,
        textStyle: gayaTombol,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Warna.primerTua,
        textStyle: gayaTombol.copyWith(fontSize: 13),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}