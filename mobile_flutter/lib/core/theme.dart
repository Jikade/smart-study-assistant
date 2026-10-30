import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
const brand = Color(0xFF0E9F94);
const brandDeep = Color(0xFF0B5F66);
const accent = Color(0xFFFF8A4C);
const ink = Color(0xFF0F2A2E);
const muted = Color(0xFF74898C);
const canvas = Color(0xFFF2F8F7);
const line = Color(0x2E7F9597);
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
Future<void> loadThemeMode() async {
  try { final v = (await SharedPreferences.getInstance()).getString('theme_mode'); themeMode.value = ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system); } catch (_) {}
}
Future<void> setThemeMode(ThemeMode mode) async {
  themeMode.value = mode;
  try { await (await SharedPreferences.getInstance()).setString('theme_mode', mode.name); } catch (_) {}
}
ThemeData studyTheme() => _build(Brightness.light);
ThemeData studyDarkTheme() => _build(Brightness.dark);
ThemeData _build(Brightness b) {
  final dark = b == Brightness.dark;
  final surface = dark ? const Color(0xFF16262A) : Colors.white;
  final bg = dark ? const Color(0xFF0C181B) : canvas;
  final fg = dark ? const Color(0xFFE6F1F0) : ink;
  final scheme = ColorScheme.fromSeed(seedColor: brand, brightness: b, surface: surface).copyWith(primary: brand, secondary: accent, onSurface: fg);
  final accentText = dark ? const Color(0xFF7FDCD2) : brandDeep;
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()}),
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(backgroundColor: bg, foregroundColor: fg, elevation: 0, scrolledUnderElevation: 0, centerTitle: false, titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: fg)),
    textTheme: TextTheme(
      headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: fg, height: 1.2),
      headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: fg),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
      bodyMedium: TextStyle(fontSize: 14, color: fg, height: 1.5),
      bodySmall: TextStyle(fontSize: 12, color: muted, height: 1.4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: surface, contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: border(line), enabledBorder: border(line), focusedBorder: border(brand, 1.8), errorBorder: border(scheme.error), focusedErrorBorder: border(scheme.error, 1.8),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0, 52), backgroundColor: brand, foregroundColor: Colors.white, textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52), foregroundColor: accentText, side: const BorderSide(color: line, width: 1.5), textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: Colors.transparent, elevation: 0, height: 66, indicatorColor: brand.withOpacity(.16), indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontSize: 11, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: s.contains(WidgetState.selected) ? accentText : muted)), iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? accentText : muted))),
    snackBarTheme: SnackBarThemeData(backgroundColor: dark ? const Color(0xFF2A3F44) : ink, contentTextStyle: const TextStyle(color: Colors.white), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    chipTheme: ChipThemeData(backgroundColor: brand.withOpacity(.1), side: BorderSide.none, labelStyle: TextStyle(color: accentText, fontWeight: FontWeight.w600)),
    dividerTheme: const DividerThemeData(color: line, space: 28),
  );
}
