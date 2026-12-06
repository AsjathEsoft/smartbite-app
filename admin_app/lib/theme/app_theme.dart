import 'package:flutter/material.dart';

class AdminTheme {
  AdminTheme._();

  static const Color primaryOrange = Color(0xFFFF6B00);
  static const Color adminAccent = Color(0xFF142B4D);
  static const Color navyDark = Color(0xFF0E203B);
  static const Color indigoAccent = Color(0xFF4F46E5);
  static const Color cream = Color(0xFFFFF8F0);
  static const Color softPeach = Color(0xFFFFF1E6);
  static const Color background = Color(0xFFF6F8FB);
  static const Color charcoal = Color(0xFF17212B);
  static const Color secondaryText = Color(0xFF667085);
  static const Color border = Color(0xFFE5E7EB);
  static const Color successGreen = Color(0xFF168A59);
  static const Color softGreen = Color(0xFFE6F7EE);
  static const Color errorRed = Color(0xFFD92D20);

  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: adminAccent,
          primary: adminAccent,
          secondary: primaryOrange,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: background,
        appBarTheme: const AppBarTheme(
          backgroundColor: adminAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: border),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: adminAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: adminAccent,
            side: const BorderSide(color: border),
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: adminAccent, width: 1.5),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: softPeach,
          elevation: 0,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? primaryOrange : secondaryText,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? primaryOrange : adminAccent,
              size: 22,
            );
          }),
        ),
      );
}
